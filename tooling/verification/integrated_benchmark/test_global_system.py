import csv
import json
from pathlib import Path
import unittest

from global_matrix import audit_mode, choose, correction_kind
from global_score import grouped_effect, rank, session

RESEARCH = Path(__file__).resolve().parents[3] / "docs" / "research"


class GlobalSystemTest(unittest.TestCase):
    def test_registry_and_coverage_match_frozen_legal_space(self):
        with (RESEARCH / "global_system_candidates.tsv").open() as stream:
            candidates = list(csv.DictReader(stream, delimiter="\t"))
        frozen = json.loads((RESEARCH / "global_system_compatibility_matrix.json").read_text())["modes"]
        for mode, expected in frozen.items():
            with self.subTest(mode=mode):
                levels, counts = audit_mode(candidates, mode)
                excluded = sum(level["count"] for level in counts["incompatible_by_first_exclusion"].values())
                self.assertEqual(counts["technically_compatible"] + excluded, counts["theoretical"])
                self.assertEqual(counts["technically_compatible"], expected["technically_compatible"])
                rows, coverage = choose(levels, mode)
                self.assertEqual(coverage, expected["screen_pair_coverage"])
                self.assertEqual(rows, [
                    {k: row[k] for k in levels} for row in expected["registered_screen_cells"]
                ])
                self.assertTrue(all(r["correction"] in correction_kind(r["estimator"]) for r in rows))

    def test_unsupported_persisted_zero_is_not_running_or_native_accuracy(self):
        replay = {"id": "nuisance", "client": {"steps": 0}}
        ref = {"dataset": "ShakeUnlock", "steps": 0, "distance_m": 0, "group": "nuisance"}
        self.assertIsNone(session(replay, ref, {"mode": "running"})["step_abs"])
        self.assertIsNone(session(replay, ref, {"mode": "walking", "detector": "native"})["step_abs"])
        self.assertEqual(session(replay, ref, {"mode": "walking", "detector": "oak"})["step_abs"], 0)

    def test_losing_reconstruction_coverage_is_not_a_gain(self):
        candidates = {
            "control": {"phase": {"reconstructed_rmse_m": 7, "reconstructed_missing": 0}},
            "disabled": {"phase": {"reconstructed_rmse_m": None, "reconstructed_missing": 1}},
            "failed": {"phase": {"reconstructed_rmse_m": 0, "reconstructed_missing": 0}},
        }
        compared = rank("control", candidates, {"control": False, "disabled": False, "failed": True})
        self.assertEqual(compared["frontier"], ["control"])
        self.assertIsNone(compared["shortlisted_noncontrol"])

    def test_paired_interaction_uses_shared_groups(self):
        row = {"cohort": "wheel", "group": "person", "step_abs": None, "unknown_fraction": None,
               "position": {}, "speed": {}, "reconstructed": {}}
        by_cell = {key: {"same-session": {**row, "distance_error": value}}
                   for key, value in zip(("a", "b", "c", "d"), (2, 3, 5, 10))}
        support = {"wheel": {key: {"same-session": set()} for key in ("position", "speed", "reconstructed")}}
        result = grouped_effect(list(by_cell), [1, -1, -1, 1], by_cell, support)
        self.assertEqual(result["wheel"]["distance_abs"], {"effect": 4, "groups": 1, "bootstrap_95": None})
