import json
from pathlib import Path
import tempfile
import unittest

from attach_field_canonical import attach_canonical
from p8_evidence import digest, read_json, write_new


class AttachFieldCanonicalTest(unittest.TestCase):
    def test_changed_server_metrics_stay_separate_from_original(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            export = root / "export"
            export.mkdir()
            original = export / "client.json"
            raw = export / "raw.json"
            row = root / "server-row.json"
            receipt = root / "backend.json"
            worker = root / "index.ts"
            worker.write_text("// disposable worker fixture\n")
            origin = "http://127.0.0.1:54321"
            claim = {
                "version": 1, "session_id": "fixture-id", "activity_type": "cycling",
                "mode": "outdoor", "distance_km": 0.090562254879,
            }
            write_new(original, {
                "origin": "field_client_before_sync", "supabase_origin": origin,
                "workout_id": "fixture-id", "user_id": "fixture-owner",
                "client_research_result_json": claim,
            })
            write_new(raw, {
                "origin": "field_isar_raw_observations", "supabase_origin": origin,
                "workout_id": "fixture-id", "user_id": "fixture-owner",
                "client_sha256": digest(original),
            })
            write_new(receipt, {
                "environment": "disposable_local", "supabase_origin": origin,
                "worker_source_sha256": digest(worker), "migration_version": "202612020001",
            })
            canonical = {
                "id": "fixture-id", "user_id": "fixture-owner", "activity_type": "cycling",
                "mode": "outdoor", "processing_status": "client_finalized",
                "metrics_version": 2, "distance_km": .075,
                "client_research_result_json": claim,
            }
            def attempt(**change):
                row.write_text(json.dumps({**canonical, **change}))
                attach_canonical(export, row, receipt, worker)

            client_before = original.read_bytes()
            raw_before = raw.read_bytes()
            with self.assertRaises(ValueError):
                attempt(user_id="unrelated")
            with self.assertRaises(ValueError):
                attempt(metrics_version=1)
            with self.assertRaises(ValueError):
                attempt(client_research_result_json={**claim, "distance_km": .075})
            receipt.write_text(json.dumps({**read_json(receipt), "supabase_origin": "https://example.supabase.co"}))
            with self.assertRaises(ValueError):
                attempt()
            receipt.write_text(json.dumps({**read_json(receipt), "supabase_origin": origin}))
            self.assertFalse((export / "canonical.json").exists())
            attempt()
            self.assertEqual(original.read_bytes(), client_before)
            self.assertEqual(raw.read_bytes(), raw_before)
            self.assertEqual(read_json(export / "canonical.json")["canonical_result"]["distance_km"], .075)
            with self.assertRaises(FileExistsError):
                attempt(distance_km=.080)


if __name__ == "__main__":
    unittest.main()
