"""Stage optional player resources and record installer build provenance."""

import json
import os
import platform
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path


def output(*args, cwd=None):
    return subprocess.check_output(args, cwd=cwd, text=True, env=dict(os.environ, GIT_OPTIONAL_LOCKS="0")).strip()


def player_dependency():
    path = os.environ.get("SHOTMAP_NEXTFRAMEPLAYER_PATH")
    if not path:
        return None
    dependency_root = Path(path).resolve()
    revision = os.environ.get("SHOTMAP_NEXTFRAMEPLAYER_SOURCE_COMMIT")
    try:
        top = subprocess.check_output(
            ["git", "-C", str(dependency_root), "rev-parse", "--show-toplevel"],
            text=True, stderr=subprocess.DEVNULL,
        ).strip()
    except subprocess.CalledProcessError:
        top = None
    if top and Path(top).resolve() == dependency_root:
        actual = output("git", "-C", str(dependency_root), "rev-parse", "HEAD")
        if revision and revision != actual:
            raise ValueError("NextFramePlayer source commit differs from its checkout")
        revision = actual
        dirty = bool(output("git", "-C", str(dependency_root), "status", "--porcelain"))
    else:
        if not revision or not re.fullmatch(r"[0-9a-f]{40}|[0-9a-f]{64}", revision):
            raise ValueError("Set SHOTMAP_NEXTFRAMEPLAYER_SOURCE_COMMIT for a source archive")
        dirty = None
    return {"source_commit": revision, "source_dirty": dirty}


def stage_nextframeplayer(binary_dir, resources_dir):
    path = os.environ.get("SHOTMAP_NEXTFRAMEPLAYER_PATH")
    if not path:
        return
    root = Path(path)
    bundle = Path(binary_dir) / "NextFramePlayer_NextFramePlayerKit.bundle"
    license_file = root / "LICENSE"
    # Kit-v0.2.1 predates the repository's root license file. An archive of
    # that frozen commit needs the corresponding license supplied separately.
    if not license_file.is_file():
        supplied_license = os.environ.get("SHOTMAP_NEXTFRAMEPLAYER_LICENSE_PATH")
        if not supplied_license:
            raise ValueError("NextFramePlayer LICENSE missing; set SHOTMAP_NEXTFRAMEPLAYER_LICENSE_PATH to its official MIT license for a source archive")
        license_file = Path(supplied_license)
    vendor_license = root / "Vendor/MediaPlayback/LICENSE"
    tabler_license = bundle / "Contents/Resources/Tabler/LICENSE.txt"
    for required in (license_file, vendor_license, tabler_license):
        if not required.is_file() or not required.stat().st_size:
            raise ValueError(f"Missing or empty NextFramePlayer license: {required}")
    resources_dir = Path(resources_dir)
    licenses = resources_dir / "Licenses"
    licenses.mkdir(parents=True, exist_ok=True)
    for source, destination in (
        (bundle, resources_dir / bundle.name),
        (license_file, licenses / "NextFramePlayer-MIT-LICENSE.txt"),
        (vendor_license, licenses / "NextFramePlayer-MediaPlayback-LICENSE.txt"),
    ):
        subprocess.run(["ditto", str(source), str(destination)], check=True)


def write_build_info(destination, architecture, version):
    source_dir = os.environ.get("SOURCE_DIR") or None
    try:
        source_commit = output("git", "rev-parse", "HEAD", cwd=source_dir)
        source_dirty = bool(output("git", "status", "--porcelain", cwd=source_dir))
    except subprocess.CalledProcessError:
        source_commit = os.environ.get("SOURCE_COMMIT")
        source_dirty = None
        if not source_commit:
            raise ValueError("Frozen source build requires SOURCE_DIR or SOURCE_COMMIT")
    identity = os.environ.get("DEVELOPER_ID_APPLICATION") or None
    info = {
        "version": version, "architecture": architecture, "minimum_macos": "13.0",
        "source_commit": source_commit,
        "source_dirty": source_dirty,
        "built_at": datetime.now(timezone.utc).isoformat(),
        "host_architecture": platform.machine(), "host_macos": platform.mac_ver()[0],
        "xcode": output("xcodebuild", "-version"), "swift": output("swift", "--version"),
        "signing": "Developer ID Application" if identity else "ad-hoc",
        "notarized": False,
    }
    if identity:
        info["signing_identity"] = identity
    if os.environ.get("FROZEN_SOURCE_ARCHIVE_SHA256"):
        info["frozen_source_archive_sha256"] = os.environ["FROZEN_SOURCE_ARCHIVE_SHA256"]
    dependency = player_dependency()
    if dependency is not None:
        info["nextframeplayer"] = dependency
    with open(destination, "w", encoding="utf-8") as file:
        json.dump(info, file, indent=2)
        file.write("\n")


if __name__ == "__main__":
    command, *arguments = sys.argv[1:]
    if command == "stage-nextframeplayer":
        stage_nextframeplayer(*arguments)
    elif command == "build-info":
        write_build_info(*arguments)
    else:
        raise SystemExit(f"Unknown packaging command: {command}")
