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


ROOT = Path(__file__).resolve().parents[1]
PLATFORMS = {"arm64": "Mac-AppleSilicon", "x86_64": "Mac-Intel"}
KIT_LICENSES = {
    "LICENSE": "Licenses/NextFramePlayer-MIT-LICENSE.txt",
    "Vendor/MediaPlayback/LICENSE": "Licenses/NextFramePlayer-MediaPlayback-LICENSE.txt",
    "Sources/NextFramePlayerKit/Resources/Tabler/LICENSE.txt":
        "NextFramePlayer_NextFramePlayerKit.bundle/Contents/Resources/Tabler/LICENSE.txt",
}


def git(repository, *arguments):
    return subprocess.check_output(["git", "-C", str(repository), *arguments])


def revision(repository, ref):
    return git(repository, "rev-parse", "--verify", "--end-of-options", ref + "^{commit}").decode().strip()


def require(condition, message):
    if not condition:
        raise ValueError(message)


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


def verify_build_info(package, source, version, arch, kit_commit):
    info = json.loads((package / "build-info.json").read_text())
    expected = {"version": version, "architecture": arch, "minimum_macos": "13.0",
                "source_commit": source, "source_dirty": False, "signing": "ad-hoc", "notarized": False}
    for key, value in expected.items():
        actual = info.get(key)
        require(type(actual) is type(value) and actual == value, f"{arch}: unexpected build-info {key}: {actual!r}")
    kit = info.get("nextframeplayer", {})
    require(kit.get("source_commit") == kit_commit, f"{arch}: Kit commit does not match the lock")
    # Git archives record null because no working tree exists. A Git checkout must be clean.
    require("source_dirty" in kit and (kit["source_dirty"] is False or kit["source_dirty"] is None),
            f"{arch}: Kit source is dirty or provenance is missing")
    print(f"Build provenance verified: {arch}, {source}, Kit {kit_commit}", flush=True)


def verify_mounted_app(mount, package, expected_plist, arch, licenses, layout_python):
    app = mount / (expected_plist["CFBundleDisplayName"] + ".app")
    contents = app / "Contents"
    subprocess.run([str(layout_python), str(ROOT / "scripts/verify_dmg_layout.py"), str(mount), app.name], check=True)
    subprocess.run(["codesign", "--verify", "--deep", "--strict", str(app)], check=True)
    signature = subprocess.check_output(["codesign", "-dv", "--verbose=4", str(app)], stderr=subprocess.STDOUT, text=True)
    require("Signature=adhoc" in signature.splitlines(), f"{arch}: expected ad-hoc signature")
    subprocess.run([sys.executable, str(ROOT / "scripts/verify_native_binary.py"), "--arch", arch,
                    "--symbols", str(package / (app.name + ".dSYM")), str(contents / "MacOS" / expected_plist["CFBundleExecutable"])], check=True)
    require(plistlib.loads((contents / "Info.plist").read_bytes()) == expected_plist,
            f"{arch}: mounted Info.plist differs from source")
    for relative, expected in licenses.items():
        require((contents / "Resources" / relative).read_bytes() == expected, f"{arch}: license mismatch: {relative}")
    print(f"Mounted metadata, signature, architecture, symbols and three Kit licenses verified: {arch}", flush=True)


def verify_image(dmg, package, expected_plist, arch, licenses, layout_python):
    subprocess.run(["hdiutil", "verify", str(dmg)], check=True)
    mount = Path(tempfile.mkdtemp(prefix="ShotMap-release-check-"))
    attached = False
    try:
        subprocess.run(["hdiutil", "attach", "-readonly", "-noverify", "-nobrowse", "-noautoopen",
                        "-mountpoint", str(mount), str(dmg)], check=True, stdout=subprocess.DEVNULL)
        attached = True
        verify_mounted_app(mount, package, expected_plist, arch, licenses, layout_python)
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
    args = parser.parse_args()
    try:
        source = revision(ROOT, args.source)
        expected_plist = plistlib.loads(git(ROOT, "show", f"{source}:Packaging/Info.plist"))
        version = expected_plist["CFBundleShortVersionString"]
        lock = json.loads(git(ROOT, "show", f"{source}:NextFramePlayerKit.lock.json"))
        kit_commit = frozen_kit(lock, args.kit_repository)
        licenses = {dest: git(args.kit_repository, "show", f"{kit_commit}:{path}") for path, dest in KIT_LICENSES.items()}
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
            verify_build_info(package, source, version, arch, kit_commit)
            verify_checksum(dmg)
            packages.append((arch, package, dmg))
        for arch, package, dmg in packages:
            verify_image(dmg, package, expected_plist, arch, licenses, layout_python)
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"Release artifact verification failed: {error}\n")
    print("Both native release artifacts passed offline verification.")


if __name__ == "__main__":
    main()
