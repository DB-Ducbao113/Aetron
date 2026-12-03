import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from application_paired import compare_applications
from architecture_factorial_application import (
    CURRENT_APPLICATION, MANIFEST, PROTOCOL, digest, primary_results, selected_profiles, verified_replay,
)


def scored(uid, group, error):
    return {"id": uid, "group": group, "cohort": "Caramaschi", "distance_error": error,
            "position": {}, "speed": {}, "reconstructed": {}, "classified": None}


class ApplicationPairedTest(unittest.TestCase):
    def test_paired_uncertainty_uses_equal_participant_weights(self):
        control = [scored(str(i), "repeat", 1) for i in range(8)]
        selected = [scored(str(i), "repeat", 11) for i in range(8)]
        for i in range(8, 12):
            control.append(scored(str(i), str(i), 1))
            selected.append(scored(str(i), str(i), 0))
        comparison = compare_applications("walking", control, selected)
        tier = comparison["tiers"]["Caramaschi"]
        self.assertEqual(tier["common_distance_workouts"], 12)
        distance = tier["effects"]["distance_absolute"]
        self.assertEqual(distance["groups"], 5)
        self.assertEqual(distance["effect"], 1.2)
        self.assertIsNotNone(distance["bootstrap_95"])
        self.assertEqual(comparison, compare_applications("walking", control[::-1], selected[::-1]))

    def test_cycling_pairs_only_common_epochs_and_withholds_one_ride_interval(self):
        control = [{**scored("native", "ride", 1), "position": {1: 4, 2: 100}}]
        selected = [{**scored("native", "ride", 1), "position": {1: 1, 3: 100}}]
        tier = compare_applications("cycling", control, selected)["tiers"]["Caramaschi"]
        self.assertEqual(tier["common_reference_epochs"]["position"], 1)
        self.assertEqual(tier["effects"]["position_mse"], {"effect": -3, "groups": 1, "bootstrap_95": None})
        with self.assertRaisesRegex(ValueError, "identical primary workout"):
            compare_applications("cycling", control, [])

    def test_selection_rejects_pending_or_rank_inconsistent_rows(self):
        scope = {"walking": {"control": "old", "configurations": ["old", "new"]}}
        result = {"blockers": [], "pending_cells": [], "execution_failures": [], "dependency_signals": {},
                  "expansion_signals": [], "physical_results": 2, "exact_reused_results": 0,
                  "development_selection": {"id": "new"}, "ranking": [{"configuration_id": "new"}]}
        selection = {"protocol": PROTOCOL, "registration_sha256": digest(MANIFEST), "modes": {"walking": result}}
        self.assertEqual(selected_profiles(scope, selection), {"walking": "new"})
        result["pending_cells"] = ["old"]
        with self.assertRaisesRegex(ValueError, "No eligible integrated selection"):
            selected_profiles(scope, selection)
        result.update(pending_cells=[], ranking=[{"configuration_id": "old"}])
        with self.assertRaisesRegex(ValueError, "No eligible integrated selection"):
            selected_profiles(scope, selection)

    def test_pinned_receipt_and_workout_custody(self):
        with TemporaryDirectory() as directory:
            app = Path(directory)
            manifest = {"input_sha256": "frozen"}
            (app / "input_manifest.json").write_text(json.dumps(manifest))
            result = app / "post-results.jsonl"
            result.write_text('{"id":"walking/one"}\n')
            receipt = {"runtime_sha": CURRENT_APPLICATION, "application_defaults": True,
                       "observation_only_probes": True, "debug_location": False,
                       "debug_mock_playback": False, "input_sha256": "frozen", "host_result_sha256": digest(result)}
            (app / "post-receipt.json").write_text(json.dumps(receipt))
            published = {"input_manifest": manifest, "receipt": receipt}
            verified_replay(app, CURRENT_APPLICATION, published, archived=True)
            self.assertEqual(list(primary_results(result, {"walking": {"one": {}}})), [("walking", {"id": "one"})])
            result.write_text('{"id":"walking/one"}\n{"id":"walking/one"}\n')
            with self.assertRaisesRegex(ValueError, "Duplicate"):
                list(primary_results(result, {"walking": {"one": {}}}))
            with self.assertRaisesRegex(ValueError, "intended runtime or result"):
                verified_replay(app, CURRENT_APPLICATION, published, archived=True)


if __name__ == "__main__":
    unittest.main()
