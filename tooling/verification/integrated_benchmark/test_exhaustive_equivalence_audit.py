from hashlib import sha256
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from exhaustive_equivalence_audit import cohort_facts, equivalence_groups, pair_evidence, row_evidence, row_fingerprints


class ExhaustiveEquivalenceAuditTest(unittest.TestCase):
    def test_candidate_group_preserves_other_axes_and_required_detector(self):
        rows = [
            {"id": "a", "detector": "native", "cadence": "source", "lane": "gps"},
            {"id": "b", "detector": "native", "cadence": "window", "lane": "gps"},
            {"id": "c", "detector": "native", "cadence": "window", "lane": "environment"},
            {"id": "d", "detector": "oak", "cadence": "window", "lane": "gps"},
        ]
        self.assertEqual(equivalence_groups(rows, {"cadence"}, {"detector": "native"}), [["a", "b"], ["c"]])

    def test_pair_cannot_hide_witness_or_trajectory_difference(self):
        row = {"id": "workout", "configuration_id": "a", "host_record_save_us": 200,
               "client": {"storage": "isar_readback"}, "worker": {"distance_m": 1.7},
               "reconstructed_path": [[1.2, 2.3]], "factorial_calls": {"quality_stock": 9}}
        same = dict(row, configuration_id="b", host_record_save_us=300)
        self.assertEqual(row_fingerprints(row), row_fingerprints(same))
        changed = dict(same, reconstructed_path=[[1.2, 2.4]], factorial_calls={"quality_adaptive": 9})
        result = pair_evidence([("a", "b")], {
            "a": {"workout": row_evidence(row)}, "b": {"workout": row_evidence(changed)},
        })
        self.assertEqual(result[0]["differing_fields"], {"factorial_calls": 1, "reconstructed_path": 1})
        self.assertEqual(result[0]["workouts_without_terminal_outputs"], 0)

    def test_identical_failed_outputs_are_not_terminal_parity(self):
        failed = row_evidence({"id": "workout", "client": None, "worker": None})
        entry = {"workout": failed}
        result = pair_evidence([("a", "b")], {"a": entry, "b": entry})
        self.assertEqual(result[0]["workouts_without_terminal_outputs"], 1)
        self.assertFalse(result[0]["differing_fields"])

    def test_a_profile_height_or_step_capture_survives_input_audit(self):
        row = {"id": "workout", "events": [[0, "steps", 23]], "height_cm": 175}
        with TemporaryDirectory() as directory:
            path = Path(directory) / "input.jsonl"
            raw = (json.dumps(row) + "\n").encode()
            path.write_bytes(raw)
            manifest = {"input_sha256": sha256(raw).hexdigest(), "ids_sha256": sha256(b"workout").hexdigest()}
            facts, ids = cohort_facts(path, manifest, 1)
            self.assertEqual(ids, {"workout"})
            self.assertEqual(facts, {"workouts_with_profile_height": 1, "workouts_with_step_samples": 1})
            path.write_bytes(raw + raw)
            with self.assertRaisesRegex(ValueError, "differs from the freeze"):
                cohort_facts(path, manifest, 1)
