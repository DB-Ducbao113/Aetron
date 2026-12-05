"""Black-box contract for the Python instrumentation -> actual Deno worker."""

import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest

from final_replay import ApplicationReplay


class PostgresGpsTransportTest(unittest.TestCase):
    def test_worker_receives_distinct_keys_without_rewriting_client_or_archive(self):
        root = Path(__file__).resolve().parents[3]
        workout = dict(id="fixture", user_id="owner", activity_type="cycling",
                       mode="outdoor", started_at="2026-12-05T00:00:00Z",
                       ended_at="2026-12-05T00:05:00Z", duration_sec=300,
                       moving_time_sec=300, distance_km=1, steps=0, calories_kcal=0)
        claim = dict(version=1, session_id="fixture", activity_type="cycling",
                     mode="outdoor", distance_km=1, duration_sec=300,
                     moving_time_sec=300, steps=0, calories_kcal=0,
                     audit=dict(scientific_result_version=1,
                                distance_selection_policy="recorded_gps_distance",
                                raw_gps_fix_count=2, live_distance_km=1))
        point = dict(timestamp=workout["started_at"], latitude=45, longitude=0,
                     altitude=None, speed=None, accuracy=8, heading=None,
                     device_source="test")
        row = dict(id="fixture", client=dict(distance_m=1000), worker_input=dict(
            workout={**workout, "client_research_result_json": claim},
            rawGpsPoints=[point, dict(point), {**point, "timestamp": workout["ended_at"]}],
            rawStepIntervals=[], userProfile=None))
        template = (Path(__file__).parent / "worker.ts.in").read_text().replace(
            "../backend/", str(root / "backend") + "/")
        with TemporaryDirectory() as scratch:
            source = Path(scratch) / "archive.jsonl"
            original = json.dumps(row) + "\n"
            source.write_text(original)

            def run(code):
                runner = Path(scratch) / "worker.ts"
                runner.write_text(code)
                output = subprocess.check_output([
                    "deno", "run", f"--allow-read={source}", "--allow-env",
                    str(runner), str(source)], text=True)
                self.assertEqual(source.read_text(), original)
                return json.loads(output)

            control = run(template)
            projected = run(ApplicationReplay("fixture").worker_source(template))
            self.assertFalse(control["worker"]["reconciliation"]["selected"])
            self.assertTrue(projected["worker"]["reconciliation"]["selected"])
            self.assertTrue(projected["worker"]["equal_at_mm"])
            self.assertEqual(projected["client"], control["client"])
            row["worker_input"]["rawGpsPoints"][1] = {
                **point, "has_future_recovery_at_receipt": True}
            original = json.dumps(row) + "\n"
            source.write_text(original)
            conflict = run(ApplicationReplay("fixture").worker_source(template))
            self.assertIn("different payloads", conflict["worker_failure"])


if __name__ == "__main__":
    unittest.main()
