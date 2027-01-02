#!/usr/bin/env python3
"""Packaging failure boundaries; no real builds, disks or existing apps touched."""
import os
import json
from pathlib import Path
import plistlib
import subprocess
import shutil
import time
import tempfile
import unittest
from unittest.mock import patch

from verify_native_binary import verify
from package_artifacts import stage_player_kit, write_build_info, player_dependency

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "scripts/package_dmg.sh"
with (ROOT / "Packaging/Info.plist").open("rb") as file:
    INFO = plistlib.load(file)
    VERSION = INFO["CFBundleShortVersionString"]
    PRODUCT = INFO["CFBundleDisplayName"].replace(" ", "")


class PackagingTests(unittest.TestCase):
    def setUp(self):
        self.fixture = tempfile.TemporaryDirectory(prefix="ShotMap packaging fixture ")
        self.addCleanup(self.fixture.cleanup)
        self.project = Path(self.fixture.name)
        (self.project / "scripts").mkdir()
        (self.project / "Packaging").mkdir()
        self.script = self.project / "scripts/package_dmg.sh"
        shutil.copyfile(SCRIPT, self.script)
        shutil.copyfile(ROOT / "Packaging/Info.plist", self.project / "Packaging/Info.plist")

    def run_packager(self, directory, *args, env=None):
        return subprocess.run(["/bin/bash", str(self.script), "--output-dir", str(directory), *args],
                              capture_output=True, text=True, env=env, timeout=15)

    def test_invalid_architecture_fails_before_creating_artifacts(self):
        with tempfile.TemporaryDirectory() as root:
            destination = Path(root) / "output"
            result = self.run_packager(destination, "--arch", "amd64")
            self.assertEqual(result.returncode, 2)
            self.assertFalse(destination.exists())

    def test_all_preflight_rejects_existing_intel_before_building_arm(self):
        with tempfile.TemporaryDirectory(prefix="ShotMap packaging test ") as root:
            existing = Path(root) / f"{PRODUCT}-{VERSION}-Mac-Intel"
            existing.mkdir()
            sentinel = existing / "keep.txt"
            sentinel.write_text("keep")
            result = self.run_packager(root, "--preflight-only")
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(sentinel.read_text(), "keep")
            self.assertEqual(list(Path(root).iterdir()), [existing])

    def test_dangling_destination_and_output_symlinks_are_not_followed(self):
        with tempfile.TemporaryDirectory() as root:
            existing = Path(root) / f"{PRODUCT}-{VERSION}-Mac-AppleSilicon"
            existing.symlink_to(Path(root) / "missing")
            self.assertNotEqual(self.run_packager(root, "--arch", "arm64", "--preflight-only").returncode, 0)
            self.assertTrue(existing.is_symlink())
            link = Path(root) / "output-link"
            link.symlink_to(Path(root) / "missing-output")
            self.assertNotEqual(self.run_packager(link, "--preflight-only").returncode, 0)
            self.assertFalse((Path(root) / "missing-output").exists())

    def test_failed_stage_creation_never_starts_a_build(self):
        with tempfile.TemporaryDirectory() as root:
            root = Path(root)
            tools = root / "tools"
            tools.mkdir()
            for name, body in {
                "mktemp": "exit 73\n",
                "swift": 'printf continued > "$QA_CONTINUED"\nexit 74\n',
            }.items():
                command = tools / name
                command.write_text("#!/bin/sh\n" + body)
                command.chmod(0o755)
            marker = root / "continued"
            env = dict(os.environ, PATH=f"{tools}:{os.environ['PATH']}", QA_CONTINUED=str(marker))
            result = self.run_packager(root / "output", "--arch", "arm64", env=env)
            self.assertEqual(result.returncode, 73, result.stderr)
            self.assertFalse(marker.exists(), "No path derived from an empty stage may be used")

    def test_failed_binary_location_does_not_copy_from_a_root_path(self):
        with tempfile.TemporaryDirectory() as root:
            root = Path(root)
            tools = root / "tools"
            tools.mkdir()
            for name, body in {
                "swift": 'case "$*" in *--show-bin-path*) exit 74 ;; *) exit 0 ;; esac\n',
                "ditto": 'printf copied > "$QA_CONTINUED"\nexit 76\n',
            }.items():
                command = tools / name
                command.write_text("#!/bin/sh\n" + body)
                command.chmod(0o755)
            marker = root / "continued"
            env = dict(os.environ, PATH=f"{tools}:{os.environ['PATH']}", QA_CONTINUED=str(marker))
            result = self.run_packager(root / "output", "--arch", "arm64", env=env)
            self.assertEqual(result.returncode, 74, result.stderr)
            self.assertFalse(marker.exists(), "A failed bin-path lookup must not attempt /ShotMap")
            self.assertEqual(list((root / "output").iterdir()), [])

    def test_concurrent_architectures_do_not_share_a_mutating_tool_environment(self):
        with tempfile.TemporaryDirectory() as root:
            root = Path(root)
            tools = root / "tools"
            tools.mkdir()
            swift = tools / "swift"
            swift.write_text('''#!/bin/sh
printf '%s\n' "$$" >> "$QA_STARTED"
while [ ! -e "$QA_RELEASE" ]; do /bin/sleep 0.01; done
exit 73
''')
            swift.chmod(0o755)
            marker, release = root / "started", root / "release"
            env = dict(os.environ, PATH=f"{tools}:{os.environ['PATH']}",
                       QA_STARTED=str(marker), QA_RELEASE=str(release))
            first = subprocess.Popen(["/bin/bash", str(self.script), "--output-dir", str(root / "output"),
                                      "--arch", "arm64"], stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                     text=True, env=env)
            try:
                deadline = time.monotonic() + 5
                while not marker.exists() and time.monotonic() < deadline:
                    time.sleep(0.01)
                self.assertTrue(marker.exists(), "First build must hold the packaging lock")
                second = self.run_packager(root / "output", "--arch", "x86_64", env=env)
                self.assertEqual(second.returncode, 75, second.stderr)
                self.assertEqual(len(marker.read_text().splitlines()), 1)
            finally:
                release.touch()
                _, errors = first.communicate(timeout=10)
            self.assertEqual(first.returncode, 73, errors)
            self.assertFalse((self.project / ".build/package-dmg.lock").exists())
            self.assertEqual(list((root / "output").iterdir()), [])

    def test_termination_releases_only_the_owned_lock_and_stage(self):
        with tempfile.TemporaryDirectory() as root:
            root = Path(root)
            tools = root / "tools"
            tools.mkdir()
            swift = tools / "swift"
            swift.write_text('''#!/bin/sh
printf ready > "$QA_STARTED"
while [ ! -e "$QA_RELEASE" ]; do /bin/sleep 0.01; done
exit 0
''')
            swift.chmod(0o755)
            marker, release = root / "started", root / "release"
            env = dict(os.environ, PATH=f"{tools}:{os.environ['PATH']}",
                       QA_STARTED=str(marker), QA_RELEASE=str(release))
            process = subprocess.Popen(["/bin/bash", str(self.script), "--output-dir", str(root / "output"),
                                        "--arch", "arm64"], stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                       text=True, env=env)
            try:
                deadline = time.monotonic() + 5
                while not marker.exists() and time.monotonic() < deadline:
                    time.sleep(0.01)
                self.assertTrue(marker.exists())
                process.terminate()
            finally:
                release.touch()
                _, errors = process.communicate(timeout=10)
            self.assertEqual(process.returncode, 143, errors)
            self.assertFalse((self.project / ".build/package-dmg.lock").exists())
            self.assertEqual(list((root / "output").iterdir()), [])

    def test_missing_version_fails_before_output_or_lock_creation(self):
        info = self.project / "Packaging/Info.plist"
        metadata = plistlib.loads(info.read_bytes())
        del metadata["CFBundleShortVersionString"]
        info.write_bytes(plistlib.dumps(metadata))
        with tempfile.TemporaryDirectory() as root:
            destination = Path(root) / "output"
            result = self.run_packager(destination, "--preflight-only")
            self.assertNotEqual(result.returncode, 0)
            self.assertFalse(destination.exists())
            self.assertFalse((self.project / ".build").exists())

    def test_raised_launchservices_target_is_rejected_before_build(self):
        info = self.project / "Packaging/Info.plist"
        metadata = plistlib.loads(info.read_bytes())
        metadata["LSMinimumSystemVersion"] = "27.0"
        info.write_bytes(plistlib.dumps(metadata))
        with tempfile.TemporaryDirectory() as root:
            destination = Path(root) / "output"
            result = self.run_packager(destination, "--preflight-only")
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Packaging/Info.plist", result.stderr)
            self.assertFalse(destination.exists())
            self.assertFalse((self.project / ".build").exists())

    def test_existing_lock_is_not_removed_by_another_invocation(self):
        lock = self.project / ".build/package-dmg.lock"
        lock.mkdir(parents=True)
        (lock / "pid").write_text("12345\n")
        with tempfile.TemporaryDirectory() as root:
            result = self.run_packager(root, "--arch", "arm64")
            self.assertEqual(result.returncode, 75)
            self.assertEqual((lock / "pid").read_text(), "12345\n")

    def test_failed_build_cleans_only_its_owned_stage(self):
        with tempfile.TemporaryDirectory() as root:
            root = Path(root)
            tools = root / "tools"
            tools.mkdir()
            swift = tools / "swift"
            swift.write_text("#!/bin/sh\nexit 73\n")
            swift.chmod(0o755)
            destination = root / "output"
            destination.mkdir()
            sentinel = destination / "existing-old.dmg"
            sentinel.write_text("keep")
            env = dict(os.environ, PATH=f"{tools}:{os.environ['PATH']}")
            result = self.run_packager(destination, "--arch", "arm64", env=env)
            self.assertEqual(result.returncode, 73, result.stderr)
            self.assertEqual(list(destination.iterdir()), [sentinel])
            self.assertEqual(sentinel.read_text(), "keep")


class SharedPlayerPackagingTests(unittest.TestCase):
    def setUp(self):
        fixture = tempfile.TemporaryDirectory(prefix="ShotMap Kit packaging ")
        self.addCleanup(fixture.cleanup)
        self.directory = Path(fixture.name)
        self.player = self.directory / "NextFramePlayer"
        self.binary_dir = self.directory / "binary"
        self.resources = self.directory / "app/Contents/Resources"
        self.bundle = self.binary_dir / "NextFramePlayer_NextFramePlayerKit.bundle"
        self.tabler = self.bundle / "Contents/Resources/Tabler/LICENSE.txt"
        self.vendor = self.player / "Vendor/MediaPlayback/LICENSE"
        self.license = self.player / "LICENSE"
        for file, content in ((self.tabler, "Tabler license"), (self.vendor, "Vendor license"),
                              (self.license, "NextFramePlayer license")):
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_text(content)
        env = {
            "SHOTMAP_NEXTFRAMEPLAYER_PATH": str(self.player),
            "SHOTMAP_NEXTFRAMEPLAYER_SOURCE_COMMIT": "9" * 40,
        }
        self.environment = patch.dict(os.environ, env, clear=True)
        self.environment.start()
        self.addCleanup(self.environment.stop)
        # Keep macOS tools available even with a deliberately isolated environment.
        os.environ["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin"

    def test_kit_stages_bundle_and_all_license_texts(self):
        stage_player_kit(self.binary_dir, self.resources)
        self.assertEqual((self.resources / self.bundle.name / "Contents/Resources/Tabler/LICENSE.txt").read_bytes(),
                         self.tabler.read_bytes())
        self.assertEqual((self.resources / "Licenses/NextFramePlayer-MIT-LICENSE.txt").read_bytes(),
                         self.license.read_bytes())
        self.assertEqual((self.resources / "Licenses/NextFramePlayer-MediaPlayback-LICENSE.txt").read_bytes(),
                         self.vendor.read_bytes())

    def test_renamed_kit_uses_only_its_selected_bundle_and_canonical_names(self):
        os.environ["SHOTMAP_CLIPGLANCE_PATH"] = str(self.player)
        os.environ["SHOTMAP_CLIPGLANCE_SOURCE_COMMIT"] = "8" * 40
        new_bundle = self.binary_dir / "ClipGlance_ClipGlanceKit.bundle"
        with self.assertRaisesRegex(ValueError, "ClipGlance_ClipGlanceKit.bundle"):
            stage_player_kit(self.binary_dir, self.resources)
        self.assertFalse(self.resources.exists())
        tabler = new_bundle / "Contents/Resources/Tabler/LICENSE.txt"
        tabler.parent.mkdir(parents=True)
        tabler.write_text("New Tabler license")
        stage_player_kit(self.binary_dir, self.resources)
        self.assertEqual((self.resources / new_bundle.name / "Contents/Resources/Tabler/LICENSE.txt").read_bytes(), tabler.read_bytes())
        self.assertFalse((self.resources / self.bundle.name).exists())
        self.assertEqual((self.resources / "Licenses/ClipGlance-MIT-LICENSE.txt").read_bytes(), self.license.read_bytes())
        self.assertEqual((self.resources / "Licenses/ClipGlance-MediaPlayback-LICENSE.txt").read_bytes(), self.vendor.read_bytes())
        destination = self.directory / "build-info.json"
        with patch("package_artifacts.output", return_value="host"):
            write_build_info(destination, "arm64", VERSION)
        info = json.loads(destination.read_text())
        self.assertEqual(info["clipglancekit"]["source_commit"], "8" * 40)
        self.assertNotIn("nextframeplayer", info)

    def test_frozen_archive_requires_and_copies_supplied_project_license(self):
        self.license.unlink()
        with self.assertRaisesRegex(ValueError, "SHOTMAP_NEXTFRAMEPLAYER_LICENSE_PATH"):
            stage_player_kit(self.binary_dir, self.resources)
        self.assertFalse(self.resources.exists())
        supplied = self.directory / "authorized-MIT.txt"
        supplied.write_text("Corresponding project license")
        os.environ["SHOTMAP_NEXTFRAMEPLAYER_LICENSE_PATH"] = str(supplied)
        stage_player_kit(self.binary_dir, self.resources)
        self.assertEqual((self.resources / "Licenses/NextFramePlayer-MIT-LICENSE.txt").read_bytes(), supplied.read_bytes())

    def test_missing_kit_resource_license_rejects_partial_bundle(self):
        self.tabler.unlink()
        with self.assertRaisesRegex(ValueError, "Tabler/LICENSE.txt"):
            stage_player_kit(self.binary_dir, self.resources)
        self.assertFalse(self.resources.exists())

    def test_default_does_not_stage_kit_or_record_dependency(self):
        os.environ.pop("SHOTMAP_NEXTFRAMEPLAYER_PATH")
        stage_player_kit(self.binary_dir, self.resources)
        self.assertFalse(self.resources.exists())
        destination = self.directory / "build-info.json"
        with patch("package_artifacts.output", return_value="host"):
            write_build_info(destination, "arm64", VERSION)
        self.assertNotIn("nextframeplayer", json.loads(destination.read_text()))

    def test_archive_build_info_records_exact_source_commit(self):
        destination = self.directory / "build-info.json"
        with patch("package_artifacts.output", return_value="host"):
            write_build_info(destination, "arm64", VERSION)
        self.assertEqual(json.loads(destination.read_text())["nextframeplayer"],
                         {"source_commit": "9" * 40, "source_dirty": None})
        os.environ.pop("SHOTMAP_NEXTFRAMEPLAYER_SOURCE_COMMIT")
        with self.assertRaisesRegex(ValueError, "SHOTMAP_NEXTFRAMEPLAYER_SOURCE_COMMIT"):
            player_dependency()

    def test_checkout_build_info_records_actual_revision_and_dirty_state(self):
        revision = "a" * 40
        os.environ.pop("SHOTMAP_NEXTFRAMEPLAYER_SOURCE_COMMIT")
        with patch("package_artifacts.subprocess.check_output", return_value=str(self.player.resolve())), \
             patch("package_artifacts.output", side_effect=[revision, " M Sources/player.swift"]):
            self.assertEqual(player_dependency(), {"source_commit": revision, "source_dirty": True})
        os.environ["SHOTMAP_NEXTFRAMEPLAYER_SOURCE_COMMIT"] = "b" * 40
        with patch("package_artifacts.subprocess.check_output", return_value=str(self.player.resolve())), \
             patch("package_artifacts.output", return_value=revision):
            with self.assertRaisesRegex(ValueError, "differs from its checkout"):
                player_dependency()


class BinaryVerificationTests(unittest.TestCase):
    def tool_output(self, *command):
        if "lipo" in command:
            return "arm64"
        if "otool" in command:
            return "cmd LC_BUILD_VERSION\nminos 13.0\nsdk 27.1"
        return "UUID: 1234-ABCD (arm64) artifact"

    def test_correct_native_binary_and_symbols(self):
        with patch("verify_native_binary.output", side_effect=self.tool_output):
            verify("binary", "arm64", "symbols")

    def test_universal_binary_cannot_be_mislabeled_native(self):
        with patch("verify_native_binary.output", return_value="arm64 x86_64"):
            with self.assertRaisesRegex(ValueError, "Expected"):
                verify("binary", "arm64")

    def test_unintentionally_raised_deployment_target_is_rejected(self):
        def output(*command):
            return "arm64" if "lipo" in command else "cmd LC_BUILD_VERSION\nminos 27.0"
        with patch("verify_native_binary.output", side_effect=output):
            with self.assertRaisesRegex(ValueError, "macOS 13.0"):
                verify("binary", "arm64")

    def test_mismatched_symbols_are_rejected(self):
        def output(*command):
            if command[-1] == "symbols":
                return "UUID: 5678-ABCD (arm64) symbols"
            return self.tool_output(*command)
        with patch("verify_native_binary.output", side_effect=output):
            with self.assertRaisesRegex(ValueError, "dSYM"):
                verify("binary", "arm64", "symbols")


if __name__ == "__main__":
    unittest.main()
