#!/usr/bin/env python3
"""Run the existing release gates for Legacy and the frozen local Kit revision."""

import argparse
import fcntl
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

from verify_release_artifacts import ROOT, LOCK_NAMES, frozen_kit, git, module_at_revision, select_lock
from package_artifacts import kit_bundle_name, selected_player


def run(command, env, log):
    print(f"Running {log.stem} (log: {log})", flush=True)
    with log.open("xb") as output:
        subprocess.run(command, cwd=ROOT, env=env, stdout=output, stderr=subprocess.STDOUT, check=True)
    print(f"PASS {log.stem}", flush=True)


def verify_configuration(name, work, scratch, env):
    # Each configuration and architecture has its own SwiftPM scratch path.
    swift_options = ["--disable-sandbox", "--manifest-cache", "local"]
    run(["swift", "test", *swift_options, "--scratch-path", str(scratch / f"{name}-tests")],
        env, work / f"{name}-tests.log")
    for arch in ("arm64", "x86_64"):
        build = ["swift", "build", *swift_options, "-c", "release", "--arch", arch,
                 "--scratch-path", str(scratch / f"{name}-{arch}")]
        run([*build, "-Xswiftc", "-strict-concurrency=complete", "-Xswiftc", "-warnings-as-errors"],
            env, work / f"{name}-{arch}-build.log")
        binary_dir = Path(subprocess.check_output([*build, "--show-bin-path"], cwd=ROOT, env=env, text=True).strip())
        run([sys.executable, str(ROOT / "scripts/verify_native_binary.py"), "--arch", arch, str(binary_dir / "ShotMap")],
            env, work / f"{name}-{arch}-binary.log")
        actual = {kit_bundle_name(module) for module in ("ClipGlanceKit", "NextFramePlayerKit")
                  if (binary_dir / kit_bundle_name(module)).is_dir()}
        path, module, _ = selected_player(env)
        expected = {kit_bundle_name(module)} if path else set()
        if actual != expected:
            raise ValueError(f"Unexpected Kit resource bundle in {name} {arch} build: {actual}")


def verify_gate(repository, lock, kit_commit, work, scratch):
    # Export tracked files from the exact revision, independent of the Kit repository's working tree.
    module = module_at_revision(repository, kit_commit)
    kit = work / ("ClipGlance" if module == "ClipGlanceKit" else "NextFramePlayer")
    kit.mkdir()
    archive = work / "kit.tar"
    subprocess.run(["git", "-C", str(repository.resolve()), "archive", "--format=tar",
                    f"--output={archive}", kit_commit], check=True)
    subprocess.run(["tar", "-xf", str(archive), "-C", str(kit)], check=True)
    archive.unlink()
    (work / "provenance.json").write_text(json.dumps({"host_commit": git(ROOT, "rev-parse", "HEAD").decode().strip(),
        "host_dirty": bool(git(ROOT, "status", "--porcelain")), "kit_lock": lock, "scratch_root": str(scratch)}, indent=2) + "\n")
    module_cache = str(scratch / "module-cache")
    env = dict(os.environ, MACOSX_DEPLOYMENT_TARGET="13.0", PYTHONDONTWRITEBYTECODE="1",
               CLANG_MODULE_CACHE_PATH=module_cache, SWIFTPM_MODULECACHE_OVERRIDE=module_cache)
    for prefix in ("SHOTMAP_CLIPGLANCE", "SHOTMAP_NEXTFRAMEPLAYER"):
        for suffix in ("PATH", "SOURCE_COMMIT", "LICENSE_PATH"):
            env.pop(f"{prefix}_{suffix}", None)
    run([sys.executable, str(ROOT / "scripts/verify_public_project.py")], env, work / "public-project.log")
    run([sys.executable, str(ROOT / "scripts/test_native_packaging.py")], env, work / "packaging-tests.log")
    run([sys.executable, str(ROOT / "scripts/test_verify_release.py")], env, work / "release-tool-tests.log")
    run(["swift", "--version"], env, work / "swift-version.log")
    if env.get("SHOTMAP_STRESS_MEDIA_DIR"):
        env["SHOTMAP_STRESS_OUTPUT_DIR"] = str(work / "stress-legacy")
        Path(env["SHOTMAP_STRESS_OUTPUT_DIR"]).mkdir()
    verify_configuration("legacy", work, scratch, env)
    prefix = "SHOTMAP_CLIPGLANCE" if module == "ClipGlanceKit" else "SHOTMAP_NEXTFRAMEPLAYER"
    kit_env = dict(env, **{f"{prefix}_PATH": str(kit), f"{prefix}_SOURCE_COMMIT": kit_commit})
    if env.get("SHOTMAP_STRESS_MEDIA_DIR"):
        kit_env["SHOTMAP_STRESS_OUTPUT_DIR"] = str(work / "stress-kit")
        Path(kit_env["SHOTMAP_STRESS_OUTPUT_DIR"]).mkdir()
    verify_configuration("kit", work, scratch, kit_env)


def main():
    parser = argparse.ArgumentParser(description=__doc__, epilog="Uses an archive of the local locked Kit tag. Published-tag verification and final DMG/installation checks remain separate release steps.")
    parser.add_argument("--kit-repository", required=True, type=Path, help="Local NextFramePlayer repository with the locked tag")
    parser.add_argument("--work-parent", type=Path, default=ROOT / ".build", help="Parent of a new unique work directory for builds and logs")
    parser.add_argument("--scratch-root", type=Path, help="Reuse the SwiftPM scratch root from a previous gate; all checks run and logs are new")
    args = parser.parse_args()
    try:
        lock = json.loads((ROOT / select_lock([name for name in LOCK_NAMES if (ROOT / name).exists()])).read_text())
        kit_commit = frozen_kit(lock, args.kit_repository)
        args.work_parent.mkdir(parents=True, exist_ok=True)
        work = Path(tempfile.mkdtemp(prefix="release-gate-", dir=args.work_parent.resolve()))
        scratch = args.scratch_root.resolve() if args.scratch_root else work
        scratch.mkdir(parents=True, exist_ok=True)
        print(f"Release verification workspace: {work}\nSwiftPM scratch root: {scratch}", flush=True)
        with (scratch / "release-gate.lock").open("a") as guard:
            try:
                fcntl.flock(guard, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError as error:
                raise ValueError(f"Another release gate is using {scratch}") from error
            verify_gate(args.kit_repository, lock, kit_commit, work, scratch)
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"Release gate failed: {error}\n")
    print(f"Legacy and frozen Kit automated release gates passed. Logs: {work}")


if __name__ == "__main__":
    main()
