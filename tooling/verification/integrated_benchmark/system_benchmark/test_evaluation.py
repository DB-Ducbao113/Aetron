"""Synthetic invariants for system benchmark metrics (not empirical evidence)."""

import copy
import math
import unittest

from evaluation import EVALUATED, NOT_TESTED, UNAVAILABLE, aggregate, evaluate


def session(**changes):
    data = {
        "dataset_id": "synthetic-only", "session_id": "record-1", "recording_id": "take-1",
        "participant_id": "person-a", "device_id": "device-a", "group_id": "trip-a",
        "activity": "walking", "reference_tier": "synthetic-independent",
        "evaluation_domain": "system_benchmark", "designation": "EXPOSED_DEVELOPMENT",
        "channels": {}, "events": [], "truth": {},
    }
    data.update(changes)
    return data


def output(*samples):
    return {"samples": list(samples), "diagnostics": {}, "coverage": {}}


class ScalarMetrics(unittest.TestCase):
    def test_distance_and_steps_use_last_physical_sample_only(self):
        data = session(truth={"distance_m": 100, "steps": 50})
        runtime = output({"timestamp_ms": 0, "distance_m": 5, "step_count": 3},
                         {"timestamp_ms": 2000, "distance_m": 90, "step_count": 45})
        scored = evaluate(data, runtime, "outdoor")
        self.assertEqual(scored["status"], EVALUATED)
        self.assertEqual(scored["metrics"]["distance"]["n"], 1)
        self.assertEqual(scored["metrics"]["distance"]["mae_m"], 10)
        self.assertEqual(scored["metrics"]["distance"]["rmse_m"], 10)
        self.assertEqual(scored["metrics"]["distance"]["bias_m"], -10)
        self.assertEqual(scored["metrics"]["distance"]["mape_pct"], 10)
        self.assertEqual(scored["metrics"]["distance_mape_pct"]["value"], 10)
        self.assertEqual(scored["metrics"]["steps"]["mae_steps"], 5)
        self.assertEqual(scored["metrics"]["steps"]["bias_steps"], -5)
        self.assertEqual(scored["metrics"]["step_count_percentage_error"]["value"], 10)

    def test_zero_reference_kept_in_errors_excluded_from_mape(self):
        data = session(truth={"distance_samples": [
            {"timestamp_ms": 100, "distance_m": 0},
            {"timestamp_ms": 200, "distance_m": 100},
            {"timestamp_ms": 300, "distance_m": 200},
        ]})
        runtime = output({"timestamp_ms": 100, "distance_m": 10},
                         {"timestamp_ms": 200, "distance_m": 80})
        scored = evaluate(data, runtime, "outdoor")["metrics"]["distance"]
        self.assertEqual(scored["reference_n"], 3)
        self.assertEqual(scored["matched_n"], 2)
        self.assertAlmostEqual(scored["coverage"], 2 / 3)
        self.assertEqual(scored["mae_m"], 15)
        self.assertEqual(scored["rmse_m"], math.sqrt(250))
        self.assertEqual(scored["bias_m"], -5)
        self.assertEqual(scored["mape_pct"], 20)
        self.assertEqual(scored["mape_n"], 1)
        self.assertEqual(scored["zero_reference_n"], 1)
        self.assertEqual(scored["alignment"], "exact_timestamp")

    def test_only_zero_reference_has_undefined_mape(self):
        metric = evaluate(session(truth={"distance_m": 0}),
                          output({"timestamp_ms": 0, "distance_m": 0}), "outdoor")["metrics"]["distance"]
        self.assertEqual(metric["status"], EVALUATED)
        self.assertEqual(metric["mae_m"], 0)
        self.assertIsNone(metric["mape_pct"])
        self.assertEqual(metric["mape_n"], 0)

    def test_zero_reference_is_not_exported_as_zero_percentage_error(self):
        score = evaluate(session(truth={"distance_m": 0}),
                         output({"timestamp_ms": 0, "distance_m": 0}), "outdoor")
        self.assertEqual(score["metrics"]["distance_mape_pct"]["status"], NOT_TESTED)
        self.assertIsNone(score["metrics"]["distance_mape_pct"]["value"])

    def test_verified_stationary_false_distance_and_gps_admission_diagnostics(self):
        data = session(truth={"distance_m": 0})
        runtime = output({"timestamp_ms": 0, "distance_m": 0, "active_source": "gps"},
                         {"timestamp_ms": 1000, "distance_m": 4, "active_source": "gps"})
        runtime["distance_m"] = 4
        runtime["duration_ms"] = 1000
        runtime["coverage"] = {"gps_accepted": 2, "gps_rejected": 3,
                               "sample_count": 5, "pause_events": 0}
        scored = evaluate(data, runtime, "outdoor")
        self.assertEqual(scored["metrics"]["stationary_false_distance_m"]["value"], 4)
        self.assertEqual(scored["metrics"]["distance_mape_pct"]["status"], NOT_TESTED)
        self.assertEqual(scored["metrics"]["gps_observation_admission"]["admission_rate"], 0.4)
        self.assertEqual(scored["diagnostics"]["engine_coverage"]["gps_rejected"], 3)
        self.assertEqual(scored["workout_duration_ms"], 1000)

    def test_last_imu_event_cannot_erase_real_workout_terminal_distance(self):
        data = session(truth={"distance_m": 100})
        runtime = output({"timestamp_ms": 100, "distance_m": 40},
                         {"timestamp_ms": 200, "type": "imu", "distance_m": None})
        runtime["distance_m"] = 95
        scored = evaluate(data, runtime, "outdoor")
        self.assertEqual(scored["metrics"]["distance"]["mae_m"], 5)
        self.assertEqual(scored["metrics"]["distance"]["coverage"], 1)

    def test_raw_gps_admission_without_any_reference_is_not_accuracy_evaluation(self):
        runtime = output({"timestamp_ms": 200, "distance_m": 10})
        runtime["coverage"] = {"gps_accepted": 1, "gps_rejected": 1}
        scored = evaluate(session(truth={}), runtime, "outdoor")
        self.assertEqual(scored["status"], NOT_TESTED)
        self.assertEqual(scored["metrics"]["gps_observation_admission"]["admission_rate"], 0.5)

    def test_missing_truth_does_not_use_inference_events_as_reference(self):
        data = session(events=[{"timestamp_ms": 1000, "distance_m": 100, "step_count": 50}])
        metrics = evaluate(data, output({"timestamp_ms": 1000, "distance_m": 100,
                                         "step_count": 50}), "outdoor")["metrics"]
        self.assertEqual(metrics["distance"]["status"], NOT_TESTED)
        self.assertEqual(metrics["steps"]["status"], NOT_TESTED)

    def test_present_reference_missing_runtime_is_unavailable(self):
        metrics = evaluate(session(truth={"distance_m": 100, "steps": 20}),
                           None, "outdoor")["metrics"]
        self.assertEqual(metrics["distance"]["status"], UNAVAILABLE)
        self.assertEqual(metrics["steps"]["status"], UNAVAILABLE)

    def test_nonfinite_and_negative_runtime_are_not_coerced_into_zeros(self):
        scored = evaluate(session(truth={"distance_m": 100, "steps": 50}),
                          output({"timestamp_ms": 100, "distance_m": float("inf"),
                                  "step_count": -1}), "outdoor")
        self.assertEqual(scored["metrics"]["distance"]["status"], UNAVAILABLE)
        self.assertEqual(scored["metrics"]["steps"]["status"], UNAVAILABLE)
        self.assertEqual(scored["diagnostics"]["invalid_distance_n"], 1)

    def test_indoor_cycling_distance_not_claimed_and_step_false_positive_scored(self):
        scored = evaluate(session(activity="cycling", truth={"distance_m": 100, "steps": 0}),
                          output({"timestamp_ms": 1000, "distance_m": 100,
                                  "step_count": 3}), "indoor")
        self.assertEqual(scored["metrics"]["distance"]["status"], NOT_TESTED)
        self.assertEqual(scored["metrics"]["steps"]["mae_steps"], 3)
        self.assertIsNone(scored["metrics"]["steps"]["mape_pct"])


class ClassificationMetrics(unittest.TestCase):
    def test_uncertain_and_missing_predictions_count_against_accuracy(self):
        data = session(truth={"environment_labels": [
            {"timestamp_ms": 100, "environment": "indoor"},
            {"timestamp_ms": 200, "environment": "outdoor"},
            {"timestamp_ms": 300, "environment": "indoor"},
            {"timestamp_ms": 400, "environment": "outdoor"},
        ]})
        runtime = output({"timestamp_ms": 100, "environment": "indoor"},
                         {"timestamp_ms": 200, "environment": "uncertain"},
                         {"timestamp_ms": 300, "environment": "outdoor"})
        score = evaluate(data, runtime, "environment")["metrics"]["environment"]
        self.assertEqual(score["status"], EVALUATED)
        self.assertEqual(score["support"], 4)
        self.assertEqual(score["observed_n"], 3)
        self.assertEqual(score["classified_n"], 2)
        self.assertEqual(score["unknown_n"], 2)
        self.assertEqual(score["accuracy"], 0.25)
        self.assertEqual(score["coverage"], 0.5)
        self.assertEqual(score["confusion"]["indoor"], {"indoor": 1, "outdoor": 1, "uncertain": 0})
        self.assertEqual(score["confusion"]["outdoor"], {"indoor": 0, "outdoor": 0, "uncertain": 2})
        self.assertAlmostEqual(score["per_class"]["indoor"]["f1"], 2 / 3)
        self.assertEqual(score["per_class"]["outdoor"]["f1"], 0)
        self.assertAlmostEqual(score["macro_f1"], 1 / 3)
        self.assertAlmostEqual(evaluate(data, runtime, "environment")["metrics"]["macro_f1"]["value"], 1 / 3)
        self.assertEqual(evaluate(data, runtime, "environment")["confusion_matrix"], score["confusion"])

    def test_no_timed_reference_not_tested(self):
        data = session(truth={"environment_labels": [{"index": 2, "label": "indoor"}]})
        score = evaluate(data, output({"timestamp_ms": 200, "environment": "indoor"}),
                         "environment")["metrics"]["environment"]
        self.assertEqual(score["status"], NOT_TESTED)

    def test_ordinal_only_reference_scored_without_inventing_time(self):
        data = session(truth={"environment_labels": [
            {"sample_index": 0, "label": "indoor"},
            {"sample_index": 1, "label": "outdoor"},
            {"sample_index": 2, "label": "indoor"},
        ], "transitions": [{"sample_index": 1, "transition": "indoor_to_outdoor"}]})
        engine = output({"timestamp_ms": None, "sample_index": 0, "environment": "indoor"},
                        {"timestamp_ms": None, "sample_index": 1, "environment": "outdoor"})
        metric = evaluate(data, engine, "environment")["metrics"]["environment"]
        self.assertEqual(metric["status"], EVALUATED)
        self.assertEqual(metric["support"], 3)
        self.assertEqual(metric["accuracy"], 2 / 3)
        self.assertEqual(metric["coverage"], 2 / 3)
        self.assertEqual(metric["alignment"], "explicit_sample_index_no_physical_time")
        switching = evaluate(data, engine, "switching")
        self.assertEqual(switching["metrics"]["indoor_to_outdoor_latency_s"]["status"], NOT_TESTED)

    def test_reference_present_no_engine_classification_is_unavailable(self):
        data = session(truth={"environment_labels": [
            {"timestamp_ms": 200, "environment": "outdoor"}]})
        score = evaluate(data, output(), "environment")["metrics"]["environment"]
        self.assertEqual(score["status"], UNAVAILABLE)
        self.assertEqual(score["support"], 1)
        self.assertEqual(score["accuracy"], 0)
        self.assertEqual(score["confusion"]["outdoor"]["uncertain"], 1)

    def test_conflicting_reference_timestamps_excluded_not_double_scored(self):
        data = session(truth={"environment_labels": [
            {"timestamp_ms": 100, "environment": "indoor"},
            {"timestamp_ms": 100, "environment": "outdoor"},
            {"timestamp_ms": 200, "environment": "outdoor"},
            {"timestamp_ms": 200, "environment": "outdoor"},
        ]})
        metric = evaluate(data, output({"timestamp_ms": 200, "environment": "outdoor"}),
                          "environment")["metrics"]["environment"]
        self.assertEqual(metric["support"], 1)
        self.assertEqual(metric["accuracy"], 1)
        self.assertEqual(metric["conflicting_reference_timestamps_n"], 1)


class SwitchingAndDiagnostics(unittest.TestCase):
    def test_transition_latency_uses_only_observed_timestamps(self):
        data = session(truth={"transitions": [
            {"timestamp_ms": 1000, "to_source": "pdr"},
            {"timestamp_ms": 2000, "to_source": "gnss"},
        ]})
        runtime = output({"timestamp_ms": 600, "active_source": "gnss"},
                         {"timestamp_ms": 1250, "active_source": "pdr"},
                         {"timestamp_ms": 2300, "active_source": "gnss"})
        score = evaluate(data, runtime, "switching")["metrics"]["switching"]
        self.assertEqual(score["status"], EVALUATED)
        self.assertEqual(score["latencies_s"], [0.25, 0.3])
        self.assertEqual(score["matched_n"], 2)
        self.assertAlmostEqual(score["mean_latency_s"], 0.275)
        self.assertAlmostEqual(score["p95_latency_s"], 0.2975)

    def test_untimed_and_inferred_transitions_are_not_given_latency(self):
        data = session(truth={"transitions": [
            {"sample_index": 100, "to_source": "pdr"},
            {"timestamp_ms": 1000, "to_source": "pdr", "timestamp_basis": "sample_index"},
        ]})
        score = evaluate(data, output({"timestamp_ms": 1100, "active_source": "pdr"}),
                         "switching")["metrics"]["switching"]
        self.assertEqual(score["status"], NOT_TESTED)
        self.assertNotIn("mean_latency_s", score)

    def test_premature_switch_is_not_mislabeled_zero_latency(self):
        data = session(truth={"transitions": [{"timestamp_ms": 1000, "to_source": "pdr"}]})
        runtime = output({"timestamp_ms": 800, "active_source": "pdr"},
                         {"timestamp_ms": 1100, "active_source": "pdr"})
        score = evaluate(data, runtime, "switching")["metrics"]["switching"]
        self.assertEqual(score["premature_n"], 1)
        self.assertEqual(score["matched_n"], 0)
        self.assertIsNone(score["mean_latency_s"])

    def test_transition_cannot_match_output_after_next_transition(self):
        data = session(truth={"transitions": [
            {"timestamp_ms": 1000, "to_source": "pdr"},
            {"timestamp_ms": 2000, "to_source": "gnss"},
        ]})
        runtime = output({"timestamp_ms": 500, "active_source": "gnss"},
                         {"timestamp_ms": 2500, "active_source": "pdr"})
        score = evaluate(data, runtime, "switching")["metrics"]["switching"]
        self.assertEqual(score["missed_n"], 1)
        self.assertEqual(score["premature_n"], 1)
        self.assertEqual(score["matched_n"], 0)

    def test_gps_gnss_alias_does_not_create_a_false_missed_switch(self):
        data = session(truth={"transitions": [{"timestamp_ms": 1000, "to_source": "gps"}]})
        runtime = output({"timestamp_ms": 500, "active_source": "steps"},
                         {"timestamp_ms": 1050, "active_source": "GNSS"})
        score = evaluate(data, runtime, "switching")["metrics"]["switching"]
        self.assertEqual(score["latencies_s"], [0.05])

    def test_first_source_appearance_is_not_proof_of_a_switch(self):
        data = session(truth={"transitions": [{"timestamp_ms": 1000, "to_source": "pdr"}]})
        score = evaluate(data, output({"timestamp_ms": 1200, "active_source": "pdr"}),
                         "switching")["metrics"]["switching"]
        self.assertEqual(score["status"], EVALUATED)
        self.assertEqual(score["matched_n"], 0)
        self.assertEqual(score["unobservable_n"], 1)
        self.assertEqual(score["missed_n"], 1)
        self.assertIsNone(score["mean_latency_s"])

    def test_directional_environment_latency_and_report_metrics(self):
        data = session(truth={"distance_m": 180, "transitions": [
            {"timestamp_ms": 1000, "from_environment": "indoor", "to_environment": "outdoor"},
            {"timestamp_ms": 2000, "transition": "outdoor_to_indoor"},
        ]})
        runtime = output(
            {"timestamp_ms": 500, "environment": "indoor", "distance_m": 0},
            {"timestamp_ms": 1250, "environment": "outdoor", "distance_m": 100},
            {"timestamp_ms": 2300, "environment": "indoor", "distance_m": 170},
        )
        result = evaluate(data, runtime, "switching")
        self.assertEqual(result["status"], EVALUATED)
        self.assertEqual(result["metrics"]["switching"]["status"], NOT_TESTED)
        self.assertEqual(result["metrics"]["environment_transitions"]["matched_n"], 2)
        self.assertEqual(result["metrics"]["indoor_to_outdoor_latency_s"]["value"], 0.25)
        self.assertEqual(result["metrics"]["outdoor_to_indoor_latency_s"]["value"], 0.3)
        self.assertEqual(result["metrics"]["mixed_route_distance_error_m"]["value"], 10)

    def test_directional_transition_with_only_index_is_not_measured(self):
        data = session(truth={"transitions": [
            {"sample_index": 30, "transition": "indoor_to_outdoor"},
        ]})
        metric = evaluate(data, output({"timestamp_ms": 1000, "environment": "outdoor"}),
                          "switching")["metrics"]["indoor_to_outdoor_latency_s"]
        self.assertEqual(metric["status"], NOT_TESTED)

    def test_duplicate_and_explicitly_invalid_source_diagnostics(self):
        data = session(channels={"gnss": {"available": False}, "steps": {"available": True}})
        runtime = output({"timestamp_ms": 100, "distance_m": 0, "active_source": "gnss"},
                         {"timestamp_ms": 100, "distance_m": 5, "active_source": "gnss",
                          "accepted": True, "rejected": True},
                         {"timestamp_ms": 90, "distance_m": 4, "active_source": "pdr"})
        diagnostic = evaluate(data, runtime, "switching")["diagnostics"]
        self.assertEqual(diagnostic["duplicate_timestamp_n"], 1)
        self.assertEqual(diagnostic["same_timestamp_distance_gain_n"], 1)
        self.assertEqual(diagnostic["same_timestamp_distance_gain_m"], 5)
        self.assertIsNone(diagnostic["suspected_duplicate_distance_m"])
        self.assertIsNone(diagnostic["confirmed_duplicate_distance_m"])
        self.assertEqual(diagnostic["distance_decrease_n"], 1)
        self.assertEqual(diagnostic["backward_timestamp_n"], 1)
        self.assertEqual(diagnostic["explicitly_unavailable_source_n"], 2)
        self.assertEqual(diagnostic["accepted_and_rejected_n"], 1)

    def test_co_timed_snapshot_and_gps_interval_are_not_duplicate_distance(self):
        runtime = output(
            {"timestamp_ms": 1000, "distance_m": 0, "event_type": "steps", "active_source": "gps"},
            {"timestamp_ms": 1000, "distance_m": 2, "event_type": "gps", "active_source": "gps",
             "credit_start_ms": 0, "credit_end_ms": 1000, "credit_id": "gps:0:1000"})
        diag = evaluate(session(), runtime, "switching")["diagnostics"]
        self.assertEqual(diag["same_timestamp_distance_gain_m"], 2)
        self.assertIsNone(diag["suspected_duplicate_distance_m"])
        self.assertEqual(diag["confirmed_duplicate_distance_m"], 0)

    def test_initial_positive_total_has_unverified_custody(self):
        runtime = output(
            {"timestamp_ms": 1000, "distance_m": 10, "active_source": "gps"},
            {"timestamp_ms": 2000, "distance_m": 11, "active_source": "gps",
             "credit_start_ms": 1000, "credit_end_ms": 2000, "credit_id": "gps:1000:2000"})
        diag = evaluate(session(), runtime, "switching")["diagnostics"]
        self.assertEqual(diag["unverified_distance_gain_n"], 1)
        self.assertIsNone(diag["confirmed_duplicate_distance_m"])

    def test_unspecified_channel_does_not_imply_source_is_invalid(self):
        diag = evaluate(session(channels={}), output({"timestamp_ms": 0,
                          "active_source": "gnss"}), "switching")["diagnostics"]
        self.assertEqual(diag["explicitly_unavailable_source_n"], 0)

    def test_evaluation_does_not_mutate_input_and_rejects_bad_module(self):
        data = session(truth={"distance_m": 10})
        runtime = output({"timestamp_ms": 2, "distance_m": 8})
        original = copy.deepcopy((data, runtime))
        self.assertEqual(evaluate(data, runtime, "outdoor"),
                         evaluate(data, runtime, "outdoor"))
        self.assertEqual((data, runtime), original)
        with self.assertRaises(ValueError):
            evaluate(data, runtime, "unspecified")


class Aggregation(unittest.TestCase):
    def test_recording_weighting_and_missing_statuses_remain_visible(self):
        a = evaluate(session(truth={"distance_m": 100}),
                     output({"timestamp_ms": 100, "distance_m": 90}), "outdoor")
        b = evaluate(session(session_id="record-2", recording_id="take-2", group_id="trip-b",
                             truth={"distance_m": 200}),
                     output({"timestamp_ms": 100, "distance_m": 220}), "outdoor")
        c = evaluate(session(session_id="record-3", recording_id="take-3", group_id="trip-b",
                             truth={"distance_m": 100}), None, "outdoor")
        result = aggregate([a, b, c])
        outdoor = result["modules"]["outdoor"]
        self.assertEqual(outdoor["recording_n"], 3)
        self.assertEqual(outdoor["group_n"], 2)
        self.assertEqual(outdoor["metrics"]["distance"]["status_counts"],
                         {EVALUATED: 2, UNAVAILABLE: 1})
        self.assertEqual(outdoor["metrics"]["distance"]["reference_n"], 3)
        self.assertEqual(outdoor["metrics"]["distance"]["matched_n"], 2)
        self.assertAlmostEqual(outdoor["metrics"]["distance"]["reference_coverage"], 2 / 3)
        self.assertEqual(outdoor["metrics"]["distance"]["mean_recording_mae_m"], 15)
        self.assertEqual(outdoor["metrics"]["distance"]["mean_recording_bias_m"], 5)
        self.assertEqual(len(result["per_recording"]), 3)
        self.assertEqual(result["inference"], "DESCRIPTIVE_ONLY; grouped uncertainty not estimated")

    def test_aggregate_environment_keeps_missing_session_in_denominator(self):
        reference = {"environment_labels": [{"timestamp_ms": 20, "environment": "indoor"}]}
        a = evaluate(session(truth=reference),
                     output({"timestamp_ms": 20, "environment": "indoor"}), "environment")
        b = evaluate(session(session_id="b", truth=reference), None, "environment")
        score = aggregate([a, b])["modules"]["environment"]["metrics"]["environment"]
        self.assertEqual(score["reference_n"], 2)
        self.assertEqual(score["support"], 2)
        self.assertEqual(score["status_counts"], {EVALUATED: 1, UNAVAILABLE: 1})
        self.assertEqual(score["accuracy"], 0.5)
        self.assertEqual(score["coverage"], 0.5)


if __name__ == "__main__":
    unittest.main()
