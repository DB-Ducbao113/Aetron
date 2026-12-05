"""B8 evidence guards reject invalid runtime/linkage and late zero erasure."""
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
from copy import deepcopy

from agent_b_joint_score import arm, archive_summary, compare, warmup_change


class EvidenceGuardTests(unittest.TestCase):
    def test_same_runtime_cannot_be_a_paired_result(self):
        with self.assertRaisesRegex(AssertionError, "Distinct"):
            compare(Path("unused"), Path("unused"), "a" * 40, "a" * 40)

    def test_wrong_runtime_rejected_before_loading_inputs(self):
        with TemporaryDirectory() as folder:
            path = Path(folder)
            (path / "post-receipt.json").write_text(json.dumps({"runtime_sha": "a" * 40}))
            with self.assertRaisesRegex(AssertionError, "Runtime pin"):
                arm(path, "b" * 40)

    def test_live_or_nonobservational_replay_rejected(self):
        base = {"runtime_sha": "a" * 40, "debug_location": False,
                "debug_mock_playback": False, "observation_only_probes": True}
        with TemporaryDirectory() as folder:
            path = Path(folder)
            for key in ("debug_location", "debug_mock_playback", "observation_only_probes"):
                receipt = {**base, key: not base[key]}
                (path / "post-receipt.json").write_text(json.dumps(receipt))
                with self.assertRaises(AssertionError):
                    arm(path, "a" * 40)

    def test_warmup_exception_cannot_erase_later_measured_zero(self):
        old = [[1000000, 0], [2000000, 0], [3000000, 90], [4000000, 0]]
        correct = [[1000000, None], [2000000, None], *old[2:]]
        self.assertTrue(warmup_change(old, correct))
        self.assertFalse(warmup_change(old, old))
        self.assertFalse(warmup_change(old, [*correct[:3], [4000000, None]]))
        self.assertFalse(warmup_change(old, [[1000001, None], *correct[1:]]))

    def test_missing_nullable_field_is_an_unexpected_change(self):
        pre = {f"walking/OxfordWPD/{i:02d}": {
            "id": f"walking/OxfordWPD/{i:02d}",
            "client": {"steps": 0, "distance_m": 0},
            "worker": {"equal_at_mm": True}, "step_distance_m": 0,
            "cadence_epochs": [[1000000, 0], [2000000, 0]],
            "nullable": None,
        } for i in range(1, 13)}
        post = deepcopy(pre)
        for row in post.values():
            row["cadence_epochs"] = [[1000000, None], [2000000, None]]
        del post["walking/OxfordWPD/01"]["nullable"]
        raw = {key: {"gps_live_m": 0, "raw_sha256": "same"} for key in pre}
        with patch("agent_b_joint_score.arm", side_effect=[(pre, raw, {}), (post, raw, {})]):
            result = compare(Path("unused"), Path("unused"), "a" * 40, "b" * 40)
        guard = result["guards"]["G-c_boundary_and_custody"]
        self.assertEqual(guard["status"], "FAIL")
        self.assertEqual(guard["unexpected"], [{"id": "walking/OxfordWPD/01", "field": "nullable"}])

    def test_archive_duplicate_and_broken_result_linkage_rejected(self):
        metadata = {"id": "case", "client": {"steps": 1}}
        raw = {"workout": {"client_research_result_json": {"audit": {"gps_live_distance_m": 2}}},
               "rawGpsPoints": [], "rawStepIntervals": []}
        archive = {**metadata, "worker_input": raw}
        records = {"case": {**metadata, "worker": {}}}
        with TemporaryDirectory() as folder:
            path = Path(folder) / "archive.jsonl"
            path.write_text(json.dumps(archive) + "\n")
            self.assertEqual(archive_summary(path, records)["case"]["gps_live_m"], 2)
            with self.assertRaisesRegex(AssertionError, "linkage"):
                archive_summary(path, {"case": {**records["case"], "client": {"steps": 2}}})
            path.write_text((json.dumps(archive) + "\n") * 2)
            with self.assertRaisesRegex(ValueError, "Duplicate Isar"):
                archive_summary(path, records)


if __name__ == "__main__":
    unittest.main()
