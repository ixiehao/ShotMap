#!/usr/bin/env python3
"""Regression checks for release verification orchestration and failure paths."""

import hashlib
import fcntl
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import verify_release_artifacts as artifacts
import verify_release_gate as gate


class ArtifactTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory(prefix="ShotMap release fixture ")
        self.addCleanup(directory.cleanup)
        self.package = Path(directory.name)
        self.source = "a" * 40
        self.kit = "b" * 40
        self.info = {"version": "1.2.3", "architecture": "arm64", "minimum_macos": "13.0",
                     "source_commit": self.source, "source_dirty": False, "signing": "ad-hoc", "notarized": False,
                     "nextframeplayer": {"source_commit": self.kit, "source_dirty": False}}

    def check_info(self):
        (self.package / "build-info.json").write_text(json.dumps(self.info))
        artifacts.verify_build_info(self.package, self.source, "1.2.3", "arm64", self.kit)

    def test_clean_checkout_and_archive_provenance(self):
        self.check_info()
        self.info["nextframeplayer"]["source_dirty"] = None
        self.check_info()

    def test_notarized_provenance_requires_matching_submission_and_identity(self):
        identity = "Developer ID Application: Example (ABCDEFGHIJ)"
        self.info.update(signing="Developer ID Application", signing_identity=identity,
                         notarized=True, notarization_submission_id="submission")
        (self.package / "build-info.json").write_text(json.dumps(self.info))
        receipt = self.package / (self.package.name + ".dmg.notarization.json")
        receipt.write_text(json.dumps({"status": "Accepted", "id": "submission"}))
        artifacts.verify_build_info(self.package, self.source, "1.2.3", "arm64", self.kit, identity)
        receipt.write_text(json.dumps({"status": "Accepted", "id": "different"}))
        with self.assertRaisesRegex(ValueError, "receipt"):
            artifacts.verify_build_info(self.package, self.source, "1.2.3", "arm64", self.kit, identity)
        with self.assertRaises(ValueError):
            self.check_info()

    def test_mismatched_or_dirty_provenance(self):
        for field, value in (("source_commit", "c" * 40), ("source_dirty", True), ("source_dirty", 0),
                             ("architecture", "x86_64"), ("version", "1.2.2")):
            with self.subTest(field=field, value=value):
                original = self.info[field]
                self.info[field] = value
                with self.assertRaises(ValueError):
                    self.check_info()
                self.info[field] = original
        self.info["nextframeplayer"]["source_dirty"] = True
        with self.assertRaises(ValueError):
            self.check_info()
        self.info["nextframeplayer"] = {"source_commit": "c" * 40, "source_dirty": False}
        with self.assertRaises(ValueError):
            self.check_info()

    def test_renamed_provenance_and_lock_selection(self):
        self.info["clipglancekit"] = self.info.pop("nextframeplayer")
        (self.package / "build-info.json").write_text(json.dumps(self.info))
        artifacts.verify_build_info(self.package, self.source, "1.2.3", "arm64", self.kit, module="ClipGlanceKit")
        self.info["nextframeplayer"] = self.info["clipglancekit"]
        (self.package / "build-info.json").write_text(json.dumps(self.info))
        with self.assertRaisesRegex(ValueError, "unexpected other Kit provenance"):
            artifacts.verify_build_info(self.package, self.source, "1.2.3", "arm64", self.kit, module="ClipGlanceKit")
        self.assertEqual(artifacts.select_lock(["ClipGlanceKit.lock.json"]), "ClipGlanceKit.lock.json")
        self.assertEqual(artifacts.select_lock(["NextFramePlayerKit.lock.json"]), "NextFramePlayerKit.lock.json")
        with self.assertRaisesRegex(ValueError, "exactly one"):
            artifacts.select_lock(["ClipGlanceKit.lock.json", "NextFramePlayerKit.lock.json"])

    def test_checksum_requires_expected_name_and_actual_bytes(self):
        dmg = self.package / "ShotMap-1.2.3-Mac-AppleSilicon.dmg"
        dmg.write_bytes(b"fixture")
        checksum = dmg.with_name(dmg.name + ".sha256")
        digest = hashlib.sha256(b"fixture").hexdigest()
        checksum.write_text(f"{digest}  {dmg.name}\n")
        artifacts.verify_checksum(dmg)
        for invalid in (f"{digest}  other.dmg\n", f"{'0' * 64}  {dmg.name}\n", f"{digest}  {dmg.name}\nextra\n"):
            with self.subTest(checksum=invalid):
                checksum.write_text(invalid)
                with self.assertRaises(ValueError):
                    artifacts.verify_checksum(dmg)

    def test_wrong_kit_tag_fails(self):
        lock = {"kitVersion": "1.2.3", "kitTag": "Kit-v1.2.3", "kitCommit": self.kit}
        with patch.object(artifacts, "revision", return_value="c" * 40):
            with self.assertRaisesRegex(ValueError, "tag differs"):
                artifacts.frozen_kit(lock, self.package)

    def test_mount_is_detached_if_app_verification_fails(self):
        mount = self.package / "mount"
        mount.mkdir()
        with patch.object(artifacts.tempfile, "mkdtemp", return_value=str(mount)), \
                patch.object(artifacts.subprocess, "run") as execute, \
                patch.object(artifacts, "verify_mounted_app", side_effect=ValueError("license mismatch")):
            with self.assertRaisesRegex(ValueError, "license mismatch"):
                artifacts.verify_image(Path("fixture.dmg"), self.package, {}, "arm64", {}, Path("python"))
            self.assertEqual(execute.call_args_list[-1].args[0], ["hdiutil", "detach", str(mount), "-quiet"])
        self.assertFalse(mount.exists())


class GateTests(unittest.TestCase):
    def test_both_architectures_use_strict_builds_and_binary_checks(self):
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            scratch = work / "cache"
            (work / "NextFramePlayer_NextFramePlayerKit.bundle").mkdir()
            with patch.object(gate, "run") as run, patch.object(gate.subprocess, "check_output", return_value=str(work)):
                gate.verify_configuration("kit", work, scratch, {"SHOTMAP_NEXTFRAMEPLAYER_PATH": "/fixture/Kit"})
            commands = [call.args[0] for call in run.call_args_list]
            self.assertEqual(len(commands), 5)
            self.assertEqual(commands[0][:2], ["swift", "test"])
            for arch, build, verify in zip(("arm64", "x86_64"), commands[1::2], commands[2::2]):
                self.assertIn(arch, build)
                self.assertIn(str(scratch / f"kit-{arch}"), build)
                self.assertIn("-strict-concurrency=complete", build)
                self.assertIn("-warnings-as-errors", build)
                self.assertIn(arch, verify)
                self.assertTrue(verify[1].endswith("verify_native_binary.py"))

    def test_renamed_gate_requires_only_the_selected_bundle(self):
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            scratch = work / "cache"
            (work / "ClipGlance_ClipGlanceKit.bundle").mkdir()
            env = {"SHOTMAP_CLIPGLANCE_PATH": "/fixture/new-kit"}
            with patch.object(gate, "run"), patch.object(gate.subprocess, "check_output", return_value=str(work)):
                gate.verify_configuration("kit", work, scratch, env)
                (work / "NextFramePlayer_NextFramePlayerKit.bundle").mkdir()
                with self.assertRaisesRegex(ValueError, "Unexpected Kit resource bundle"):
                    gate.verify_configuration("kit", work, scratch, env)

    def test_test_failure_prevents_builds(self):
        with patch.object(gate, "run", side_effect=subprocess.CalledProcessError(1, "swift test")) as run:
            with self.assertRaises(subprocess.CalledProcessError):
                gate.verify_configuration("legacy", Path("/fixture"), Path("/fixture"), {})
            self.assertEqual(run.call_count, 1)

    def test_shared_scratch_root_refuses_concurrent_gate(self):
        with tempfile.TemporaryDirectory() as directory:
            scratch = Path(directory) / "cache"
            scratch.mkdir()
            with (scratch / "release-gate.lock").open("a") as guard:
                fcntl.flock(guard, fcntl.LOCK_EX | fcntl.LOCK_NB)
                arguments = ["verify_release_gate.py", "--kit-repository", directory,
                             "--work-parent", directory, "--scratch-root", str(scratch)]
                with patch.object(sys, "argv", arguments), patch.object(gate, "frozen_kit", return_value="b" * 40), \
                        patch.object(gate, "verify_gate") as verify:
                    with self.assertRaises(SystemExit) as failure:
                        gate.main()
                    self.assertEqual(failure.exception.code, 1)
                    verify.assert_not_called()


if __name__ == "__main__":
    unittest.main()
