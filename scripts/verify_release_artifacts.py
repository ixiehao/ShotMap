#!/usr/bin/env python3
"""Read-only verification of both Kit-enabled native DMGs against a source revision."""

import argparse
import hashlib
import json
import os
import plistlib
import re
import subprocess
import sys
import tempfile
from pathlib import Path

from package_artifacts import kit_bundle_name, kit_prefix


ROOT = Path(__file__).resolve().parents[1]
PLATFORMS = {"arm64": "Mac-AppleSilicon", "x86_64": "Mac-Intel"}
LOCK_NAMES = ("ClipGlanceKit.lock.json", "NextFramePlayerKit.lock.json")


def kit_licenses(module):
    prefix = kit_prefix(module)
    return {"LICENSE": f"Licenses/{prefix}-MIT-LICENSE.txt",
            "Vendor/MediaPlayback/LICENSE": f"Licenses/{prefix}-MediaPlayback-LICENSE.txt",
            f"Sources/{module}/Resources/Tabler/LICENSE.txt":
                f"{kit_bundle_name(module)}/Contents/Resources/Tabler/LICENSE.txt"}



def git(repository, *arguments):
    return subprocess.check_output(["git", "-C", str(repository), *arguments])


def revision(repository, ref):
    return git(repository, "rev-parse", "--verify", "--end-of-options", ref + "^{commit}").decode().strip()


def require(condition, message):
    if not condition:
        raise ValueError(message)



def select_lock(names):
    candidates = [name for name in LOCK_NAMES if name in names]
    require(len(candidates) == 1, "Expected exactly one canonical or historical Kit lock")
    return candidates[0]


def module_at_revision(repository, commit):
    names = git(repository, "ls-tree", "--name-only", f"{commit}:Sources").decode().splitlines()
    modules = [module for module in ("ClipGlanceKit", "NextFramePlayerKit") if module in names]
    require(len(modules) == 1, "Locked source must contain exactly one Kit module")
    return modules[0]

def frozen_kit(lock, repository):
    commit, tag = lock["kitCommit"], lock["kitTag"]
    require(re.fullmatch(r"[0-9a-f]{40}", commit), "Expected a full Kit commit in the lock")
    require(tag == f"Kit-v{lock['kitVersion']}", "Kit tag and version disagree")
    require(revision(repository, f"refs/tags/{tag}") == commit, "Local Kit tag differs from the lock")
    return commit


def verify_checksum(dmg):
    checksum = dmg.with_name(dmg.name + ".sha256").read_text().splitlines()
    require(len(checksum) == 1, f"Expected exactly one checksum for {dmg.name}")
    match = re.fullmatch(r"([0-9a-fA-F]{64}) [ *](.+)", checksum[0])
    require(match and match[2] == dmg.name, f"Checksum filename does not match {dmg.name}")
    digest = hashlib.sha256()
    with dmg.open("rb") as file:
        for block in iter(lambda: file.read(1024 * 1024), b""):
            digest.update(block)
    require(digest.hexdigest() == match[1].lower(), f"SHA-256 mismatch for {dmg.name}")
    print(f"SHA-256 verified: {dmg.name} {digest.hexdigest()}", flush=True)


def verify_build_info(package, source, version, arch, kit_commit, developer_id=None, module="NextFramePlayerKit"):
    info = json.loads((package / "build-info.json").read_text())
    expected = {"version": version, "architecture": arch, "minimum_macos": "13.0",
                "source_commit": source, "source_dirty": False,
                "signing": "Developer ID Application" if developer_id else "ad-hoc",
                "notarized": bool(developer_id)}
    if developer_id:
        expected["signing_identity"] = developer_id
    for key, value in expected.items():
        actual = info.get(key)
        require(type(actual) is type(value) and actual == value, f"{arch}: unexpected build-info {key}: {actual!r}")
    if developer_id:
        name = package.name + ".dmg.notarization.json"
        receipt = json.loads((package / name).read_text())
        require(receipt.get("status") == "Accepted" and receipt.get("id") == info.get("notarization_submission_id"),
                f"{arch}: accepted notarization receipt is missing or differs from build-info")
    key = "clipglancekit" if module == "ClipGlanceKit" else "nextframeplayer"
    require(not ({"clipglancekit", "nextframeplayer"} - {key}) & info.keys(), f"{arch}: unexpected other Kit provenance")
    kit = info.get(key, {})
    require(kit.get("source_commit") == kit_commit, f"{arch}: Kit commit does not match the lock")
    # Git archives record null because no working tree exists. A Git checkout must be clean.
    require("source_dirty" in kit and (kit["source_dirty"] is False or kit["source_dirty"] is None),
            f"{arch}: Kit source is dirty or provenance is missing")
    print(f"Build provenance verified: {arch}, {source}, Kit {kit_commit}", flush=True)


def verify_signature(path, developer_id=None, hardened_runtime=False):
    signature = subprocess.check_output(["codesign", "-dv", "--verbose=4", str(path)], stderr=subprocess.STDOUT, text=True)
    lines = signature.splitlines()
    if developer_id:
        team = re.fullmatch(r"Developer ID Application: .+ \(([A-Z0-9]{10})\)", developer_id)
        require(team is not None, "Use the exact Developer ID Application identity including its Team ID")
        require(f"TeamIdentifier={team[1]}" in lines, f"{path.name}: signing team differs")
        require(f"Authority={developer_id}" in lines, f"{path.name}: signing authority differs")
        if hardened_runtime:
            require(re.search(r"flags=0x[0-9a-fA-F]+\([^)]*\bruntime\b[^)]*\)", signature),
                    f"{path.name}: Hardened Runtime is missing")
    else:
        require("Signature=adhoc" in lines, f"{path.name}: expected ad-hoc signature")


def verify_mounted_app(mount, package, expected_plist, arch, licenses, layout_python, developer_id=None):
    app = mount / (expected_plist["CFBundleDisplayName"] + ".app")
    contents = app / "Contents"
    subprocess.run([str(layout_python), str(ROOT / "scripts/verify_dmg_layout.py"), str(mount), app.name], check=True)
    subprocess.run(["codesign", "--verify", "--deep", "--strict", str(app)], check=True)
    verify_signature(app, developer_id, hardened_runtime=True)
    if developer_id:
        subprocess.run(["spctl", "--assess", "--type", "execute", "-vv", str(app)], check=True)
    subprocess.run([sys.executable, str(ROOT / "scripts/verify_native_binary.py"), "--arch", arch,
                    "--symbols", str(package / (app.name + ".dSYM")), str(contents / "MacOS" / expected_plist["CFBundleExecutable"])], check=True)
    require(plistlib.loads((contents / "Info.plist").read_bytes()) == expected_plist,
            f"{arch}: mounted Info.plist differs from source")
    for relative, expected in licenses.items():
        require((contents / "Resources" / relative).read_bytes() == expected, f"{arch}: license mismatch: {relative}")
    actual_bundles = {name for name in (kit_bundle_name("ClipGlanceKit"), kit_bundle_name("NextFramePlayerKit"))
                      if (contents / "Resources" / name).is_dir()}
    expected_bundles = {Path(relative).parts[0] for relative in licenses if relative.endswith("/Tabler/LICENSE.txt")}
    require(actual_bundles == expected_bundles, f"{arch}: unexpected Kit resource bundle")
    print(f"Mounted metadata, signature, architecture, symbols and three Kit licenses verified: {arch}", flush=True)


def verify_image(dmg, package, expected_plist, arch, licenses, layout_python, developer_id=None):
    subprocess.run(["hdiutil", "verify", str(dmg)], check=True)
    if developer_id:
        subprocess.run(["codesign", "--verify", "--strict", str(dmg)], check=True)
        verify_signature(dmg, developer_id)
        subprocess.run(["xcrun", "stapler", "validate", str(dmg)], check=True)
        subprocess.run(["spctl", "--assess", "--type", "open", "--context", "context:primary-signature", "-vv", str(dmg)], check=True)
    mount = Path(tempfile.mkdtemp(prefix="ShotMap-release-check-"))
    attached = False
    try:
        subprocess.run(["hdiutil", "attach", "-readonly", "-noverify", "-nobrowse", "-noautoopen",
                        "-mountpoint", str(mount), str(dmg)], check=True, stdout=subprocess.DEVNULL)
        attached = True
        verify_mounted_app(mount, package, expected_plist, arch, licenses, layout_python, developer_id)
    finally:
        if attached or os.path.ismount(mount):
            subprocess.run(["hdiutil", "detach", str(mount), "-quiet"], check=True)
        mount.rmdir()


def main():
    parser = argparse.ArgumentParser(description=__doc__, epilog="Uses the local Kit tag; published tag, installation, playback and public downloads require their existing checks.")
    parser.add_argument("--source", required=True, help="ShotMap source commit or local release tag used to build the DMGs")
    parser.add_argument("--kit-repository", required=True, type=Path, help="Local NextFramePlayer Git repository containing the locked tag")
    parser.add_argument("--artifacts", required=True, type=Path, help="Directory containing both native package directories")
    parser.add_argument("--layout-python", type=Path, default=ROOT / ".build/dmg-tools/bin/python3", help="Python with the packaging layout dependencies installed")
    parser.add_argument("--developer-id", help="Exact Developer ID Application identity for a notarized release; omit for ad-hoc test packages")
    args = parser.parse_args()
    try:
        source = revision(ROOT, args.source)
        expected_plist = plistlib.loads(git(ROOT, "show", f"{source}:Packaging/Info.plist"))
        version = expected_plist["CFBundleShortVersionString"]
        lock_name = select_lock(git(ROOT, "ls-tree", "--name-only", source).decode().splitlines())
        lock = json.loads(git(ROOT, "show", f"{source}:{lock_name}"))
        kit_commit = frozen_kit(lock, args.kit_repository)
        module = module_at_revision(args.kit_repository, kit_commit)
        licenses = {dest: git(args.kit_repository, "show", f"{kit_commit}:{path}") for path, dest in kit_licenses(module).items()}
        require(all(licenses.values()), "A locked Kit license is empty")
        # Preserve the virtualenv interpreter symlink so Python loads its installed dependencies.
        layout_python = args.layout_python.absolute()
        subprocess.run([str(layout_python), "-c", "import ds_store, mac_alias"], check=True)
        # Check both packages' local provenance before mounting either image.
        packages = []
        for arch, platform in PLATFORMS.items():
            name = f"{expected_plist['CFBundleDisplayName'].replace(' ', '')}-{version}-{platform}"
            package = args.artifacts.resolve() / name
            dmg = package / (name + ".dmg")
            verify_build_info(package, source, version, arch, kit_commit, args.developer_id, module)
            verify_checksum(dmg)
            packages.append((arch, package, dmg))
        for arch, package, dmg in packages:
            verify_image(dmg, package, expected_plist, arch, licenses, layout_python, args.developer_id)
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"Release artifact verification failed: {error}\n")
    print("Both native release artifacts passed offline verification.")


if __name__ == "__main__":
    main()
