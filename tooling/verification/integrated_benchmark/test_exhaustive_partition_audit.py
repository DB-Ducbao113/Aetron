from collections import defaultdict
import gzip
from hashlib import sha256
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from exhaustive_partition_audit import audit_mode, count_activation
from exhaustive_primary import EXPERIMENT_RUNTIME, digest


class ExhaustivePartitionAuditTest(unittest.TestCase):
    def test_activation_keeps_runtime_evidence_under_the_registered_level(self):
        activation = defaultdict(dict)
        cell = {"cadence": "source", "length": "renaudin", "reconstruction": "disabled",
                "iod": "live_hmm", "lane": "gnss_only"}
        count_activation(activation, cell, {"count_window_called": 80, "source_cadence_selected": 0,
                                           "step_length_fallback": 5, "arbitration_capability_checked": 7},
                         {"gps": 8}, {"pending": 8})
        self.assertEqual(activation["cadence"]["source"]["witnessed_cells"], {"count_window_called": 1})
        self.assertEqual(activation["length"]["renaudin"]["witnessed_cells"], {"step_length_fallback": 1})
        self.assertEqual(activation["reconstruction"]["disabled"]["workouts_by_saved_route_status"], {"pending": 8})
        self.assertEqual(activation["iod"]["live_hmm"]["configurations_without_counter"], 1)
        self.assertEqual(activation["lane"]["gnss_only"]["workouts_by_record_source"], {"gps": 8})

    def test_verified_transport_cannot_hide_an_incorrect_replay(self):
        uid = "ex-c-00000"
        cell = {
            "id": uid, "mode": "cycling", "estimator": "cartesian_cv",
            "correction": "adaptive_p02", "preprocess": "legacy", "quality": "stock",
            "motion": "gps_stationary", "reconstruction": "disabled",
        }
        calls = dict.fromkeys(("state_cartesian_update", "p02_adaptive", "legacy_offered",
                              "quality_stock", "motion_current_fix"), 1)
        row = {"id": "workout", "configuration_id": uid, "factorial_calls": calls}
        freeze = {"input_sha256": "input", "adapter_sha256": "adapter"}

        with TemporaryDirectory() as directory:
            root = Path(directory)
            archive = root / "receipts" / "cycling" / "batch.jsonl.gz"
            archive.parent.mkdir(parents=True)

            def write(rows):
                lines = [(json.dumps(item) + "\n").encode() for item in rows]
                raw = b"".join(lines)
                archive.write_bytes(gzip.compress(raw))
                receipt = {
                    **freeze, "batch": [cell], "runtime_sha": EXPERIMENT_RUNTIME,
                    "debug_location": False, "debug_mock_playback": False,
                    "instrumented_sources": {"fixture.dart": "a" * 64},
                    "compressed_output_sha256": digest(archive),
                    "compressed_bytes": archive.stat().st_size,
                    "host_result_sha256": sha256(raw).hexdigest(),
                    "bytes_uncompressed": len(raw), "sample_bytes": max(map(len, lines)),
                }
                archive.parent.joinpath("batch.json").write_text(json.dumps(receipt))

            def audit():
                return audit_mode(root, "cycling", {uid: cell}, {"workout": {}}, {}, freeze, {})

            write([row])
            completed, _, sessions, _, witnessed, missing, _, crossing, _ = audit()
            self.assertEqual(set(completed), {uid})
            self.assertEqual(sessions, 1)
            self.assertEqual(witnessed, calls)
            self.assertFalse(missing)
            self.assertFalse(crossing)

            write([row, row])
            with self.assertRaisesRegex(ValueError, "duplicate workout"):
                audit()

            write([{**row, "factorial_calls": {**calls, "state_heading_joseph_update": 1}}])
            with self.assertRaisesRegex(ValueError, "conflicting estimator witness"):
                audit()

            write([row])
            archive.write_bytes(archive.read_bytes() + b"extra")
            with self.assertRaisesRegex(ValueError, "compressed result bytes differ"):
                audit()
