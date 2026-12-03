import unittest

from architecture_factorial import COUNTS, MANIFEST, freeze
from architecture_factorial_score import analyze_mode
from exhaustive_primary import load
from exhaustive_score import COVERAGE, LOSSES


class ArchitectureFactorialTest(unittest.TestCase):
    def test_reproduces_registered_matrix_with_only_complete_contrasts(self):
        plan = freeze()
        self.assertEqual(plan, load(MANIFEST))
        for mode, scope in plan["modes"].items():
            ids = set(scope["configurations"])
            self.assertEqual(len(ids), COUNTS[mode])
            self.assertIn(scope["control"], ids)
            for contrast in scope["interactions"]:
                self.assertEqual(len(set(contrast["cells"])), 4)
                self.assertTrue(ids.issuperset(contrast["cells"]))

    def test_pending_work_prevents_promotion_then_ranks_integrated_candidates(self):
        mode = "cycling"
        scope = {"control": "control", "configurations": ["control", "candidate"],
                 "sessions_per_configuration": 28, "interactions": []}

        def result(uid, loss):
            metrics = {name: loss for name in LOSSES[mode]}
            metrics.update({name: 1 for name in COVERAGE[mode]})
            return {"cell": {"id": uid, "iod": "live_hmm", "preprocess": "p01"},
                    "status": "COMPLETE", "metrics": {"phase": metrics}, "failures": {},
                    "unobserved_witnesses": [], "witnesses": {"iod_model:aetron-deepiod-c-mobile-live-v1.0": 1}}

        scores = {"control": result("control", 2)}
        pending = analyze_mode(mode, scope, scores, set(), lambda _: {})
        self.assertEqual(pending["ranking"], [])
        self.assertEqual(pending["pending_cells"], ["candidate"])
        scores["candidate"] = result("candidate", 1)
        complete = analyze_mode(mode, scope, scores, set(), lambda _: {})
        self.assertEqual(complete["blockers"], [])
        self.assertEqual(complete["development_selection"]["id"], "candidate")


if __name__ == "__main__":
    unittest.main()
