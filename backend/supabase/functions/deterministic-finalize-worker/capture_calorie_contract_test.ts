// Synthetic archive emitted by the Dart finalizer; the original is retained in task QA.
import { computeCanonicalMetrics } from "./index.ts";
import { validateAdaptiveCanonical } from "./adaptive_canonical_contract.ts";
import { AdaptiveCanonicalInvalid } from "./adaptive_canonical_invalid.ts";

const archive: any = {
  "version": 1,
  "session_id": "8f019fd8-b4ca-49fe-a018-66e9ac03c7fa",
  "activity_type": "walking",
  "mode": "outdoor",
  "distance_km": 0.003,
  "duration_sec": 4,
  "moving_time_sec": 2,
  "steps": 0,
  "avg_speed_kmh": 2.6470588235294117,
  "calories_kcal": 0.0,
  "lap_splits": [],
  "filtered_route": [],
  "reconstructed_route": [],
  "reconstruction_status": "pending",
  "coverage": {
    "coverage_version": 1,
    "elapsed_active_ms": 4080,
    "manual_paused_ms": 0,
    "supported_moving_ms": 2940,
    "confirmed_stationary_ms": 0,
    "unknown_active_ms": 1140,
    "coverage_completeness": "partial",
    "moving_availability": "partial",
    "moving_support_sources": [
      "gps_accepted_edge_ticks",
    ],
    "stationary_evidence_basis": "none",
    "clock_basis": {
      "elapsed_clock": "monotonic_stopwatch",
      "capture_clock_mapping": "compatible_utc_wall",
      "wall_clock_reversal_observed": false,
    },
    "distance_time_alignment": "unaligned_partial_or_aggregate",
    "metric_availability": {
      "distance": "partial_estimate",
      "avg_speed": "partial_estimate",
      "avg_pace": "partial_estimate",
      "moving_speed": "unavailable",
      "moving_pace": "unavailable",
      "cadence": "unavailable",
      "calories": "partial_estimate",
      "max_speed": "available",
    },
    "weight_kg_used": 74.0,
    "weight_provenance": "user_profile",
    "energy_basis": "gross_compendium_2024_1kcal_per_kg_h",
    "met_code_used": "17152",
    "met_value_used": 2.8,
  },
  "audit": {
    "achievement_eligibility": {
      "version": 1,
      "status": "pending",
      "authority": "client",
    },
    "scientific_result_version": 1,
    "coverage": {
      "coverage_version": 1,
      "elapsed_active_ms": 4080,
      "manual_paused_ms": 0,
      "supported_moving_ms": 2940,
      "confirmed_stationary_ms": 0,
      "unknown_active_ms": 1140,
      "coverage_completeness": "partial",
      "moving_availability": "partial",
      "moving_support_sources": [
        "gps_accepted_edge_ticks",
      ],
      "stationary_evidence_basis": "none",
      "clock_basis": {
        "elapsed_clock": "monotonic_stopwatch",
        "capture_clock_mapping": "compatible_utc_wall",
        "wall_clock_reversal_observed": false,
      },
      "distance_time_alignment": "unaligned_partial_or_aggregate",
      "metric_availability": {
        "distance": "partial_estimate",
        "avg_speed": "partial_estimate",
        "avg_pace": "partial_estimate",
        "moving_speed": "unavailable",
        "moving_pace": "unavailable",
        "cadence": "unavailable",
        "calories": "partial_estimate",
        "max_speed": "available",
      },
      "weight_kg_used": 74.0,
      "weight_provenance": "user_profile",
      "energy_basis": "gross_compendium_2024_1kcal_per_kg_h",
      "met_code_used": "17152",
      "met_value_used": 2.8,
    },
    "unallocated_lap_distance_km": 0.003,
    "unallocated_lap_duration_sec": 4,
    "lap_split_conservation_status": "exact_with_unallocated_remainder",
    "gps_algorithm": "ekf_4state",
    "measurement_verification": "validated",
    "workout_validity_status": "verified",
    "physical_activity_verified": false,
    "max_validated_speed_kmh": 3.6,
    "calorie_supported_gps_distance_m": 2.0,
    "calorie_supported_gps_moving_ms": 2000,
    "calorie_scope": "supported_gps_edges_only",
    "calorie_evidence": {
      "version": 1,
      "basis": "accepted_capture_edges_corroborated_by_positive_timer_events",
      "selection": "chronological_whole_edge_under_supported_moving_budget",
      "capture_duration_us": 2000000,
      "selected_edge_count": 2,
    },
    "dbscan_enabled": false,
    "filter_branch": "unreported",
    "source_revision": "unreported",
    "source_fingerprint": "unreported",
    "distance_selection_policy": "adaptive_exclusive_intervals_v1",
    "step_distance_m": 0.0,
    "adaptive_tracking": {
      "version": 1,
      "session_id": "8f019fd8-b4ca-49fe-a018-66e9ac03c7fa",
      "activity_type": "walking",
      "elapsed_active_ms": 4080,
      "moving_time_sec": 2,
      "manual_paused_ms": 0,
      "end_us": 4080000,
      "measured_ms": 3000,
      "distance_m": 3.0,
      "distance_km": 0.003,
      "distance_availability": "partial_estimate",
      "validation_version": 1,
      "measurement_verification": "validated",
      "rejected_intervals": 0,
      "unsupported_intervals": 0,
      "supported_ms": 3000,
      "max_validated_speed_ms": 1.0,
      "avg_speed_kmh": 2.6470588235294117,
      "avg_pace_min_per_km": 22.666666666666668,
      "steps": 0,
      "calories_kcal": 0,
      "calories_available": true,
      "environment": "uncertain",
      "eligibility_gps_edges": {
        "version": 1,
        "complete": true,
        "edges": [
          {
            "start_us": 250000,
            "end_us": 1250000,
            "epoch": 1,
            "meters": 1.0,
            "supported": true,
          },
          {
            "start_us": 1250000,
            "end_us": 2250000,
            "epoch": 1,
            "meters": 1.0,
            "supported": true,
          },
          {
            "start_us": 2250000,
            "end_us": 3250000,
            "epoch": 1,
            "meters": 1.0,
            "supported": true,
          },
        ],
      },
      "epochs": [
        {
          "source": "unavailable",
          "start_us": 0,
          "end_us": 0,
          "paused": false,
        },
        {
          "source": "gps",
          "start_us": 0,
          "end_us": 4080000,
          "paused": false,
        },
      ],
      "intervals": [
        {
          "source": "gps",
          "epoch": 1,
          "start_us": 250000,
          "end_us": 3250000,
          "meters": 3.0,
          "received_at_us": 3250000,
        },
      ],
    },
    "gps_live_distance_m": 3.0,
    "oxford_detected_step_count": 0,
    "forest_oak_detected_step_count": 0,
    "xu_detected_step_count": 0,
    "step_count_policy": "sensor_count_only",
    "raw_gps_observation_count": 0,
    "raw_gps_fix_count": 0,
    "live_distance_km": 0.003,
    "saved_distance_km": 0.003,
    "saved_minus_live_distance_km": 0.0,
    "filtered_route_distance_km": 0.0,
    "filtered_minus_saved_distance_km": -0.003,
    "raw_valid_distance_km": 0.003,
    "preprocessing_enabled": false,
    "preprocessing_distance_policy_enabled": true,
    "reconstruction_enabled": false,
  },
};

const scope = "accepted_capture_edges_under_tick_budget_v1";
function fixture(): any {
  const claim = structuredClone(archive);
  claim.audit.calorie_scope = scope;
  return {
    id: claim.session_id,
    user_id: "u",
    activity_type: "walking",
    mode: "outdoor",
    started_at: "2026-01-01T00:00:00Z",
    ended_at: "2026-01-01T00:00:04.080Z",
    duration_sec: claim.duration_sec,
    moving_time_sec: claim.moving_time_sec,
    distance_km: claim.distance_km,
    avg_speed_kmh: claim.avg_speed_kmh,
    calories_kcal: claim.calories_kcal,
    steps: claim.steps,
    client_research_result_json: claim,
  };
}
const run = (workout: any) =>
  computeCanonicalMetrics({
    workout,
    rawGpsPoints: [],
    rawStepIntervals: [],
    userProfile: null,
  });
function check(v: boolean, message: string): void {
  if (!v) throw new Error(message);
}
Deno.test("actual Dart archive with new discriminator survives canonical and audit", () => {
  const w = fixture();
  const pure = validateAdaptiveCanonical(w)!;
  const result = run(w);
  check(
    result.distanceKm === w.distance_km && result.steps === w.steps &&
      pure.steps === w.steps,
    "neighbor metrics changed",
  );
  check(
    result.caloriesKcal === w.calories_kcal &&
      (result.routeMatchMetricsJson.coverage as any).metric_availability
          .calories === "partial_estimate",
    "energy changed",
  );
  check(
    JSON.stringify(result.routeMatchMetricsJson.calorie_evidence) ===
      JSON.stringify(w.client_research_result_json.audit.calorie_evidence),
    "audit lost",
  );
});
Deno.test("binary roundoff at canonical distance remains accepted", () => {
  const w = fixture();
  w.client_research_result_json.audit.calorie_supported_gps_distance_m = 3 +
    1e-14;
  check(run(w).distanceKm === w.distance_km, "roundoff rejected");
});
Deno.test("legacy partial with neither marker nor evidence remains valid", () => {
  const w = fixture();
  const a = w.client_research_result_json.audit;
  a.calorie_scope = "supported_gps_edges_only";
  delete a.calorie_evidence;
  check(run(w).distanceKm === w.distance_km, "legacy rejected");
});
const corruptions: Array<[string, (a: any) => void]> = [
  ["missing evidence", (a) => {
    delete a.calorie_evidence;
  }],
  ["null evidence", (a) => {
    a.calorie_evidence = null;
  }],
  ["missing marker", (a) => {
    delete a.calorie_scope;
  }],
  ["old marker with evidence", (a) => {
    a.calorie_scope = "supported_gps_edges_only";
  }],
  ["wrong version", (a) => {
    a.calorie_evidence.version = 2;
  }],
  ["wrong basis", (a) => {
    a.calorie_evidence.basis = "other";
  }],
  ["wrong selection", (a) => {
    a.calorie_evidence.selection = "other";
  }],
  ["negative duration", (a) => {
    a.calorie_evidence.capture_duration_us = -1;
  }],
  ["zero duration", (a) => {
    a.calorie_evidence.capture_duration_us = 0;
  }],
  ["NaN duration", (a) => {
    a.calorie_evidence.capture_duration_us = NaN;
  }],
  ["unsafe duration", (a) => {
    a.calorie_evidence.capture_duration_us = Number.MAX_SAFE_INTEGER + 1;
  }],
  ["submillisecond duration", (a) => {
    a.calorie_evidence.capture_duration_us = 999;
  }],
  ["floor mismatch", (a) => {
    a.calorie_evidence.capture_duration_us = 1999999;
  }],
  ["budget exceeded despite floor", (a) => {
    a.coverage.supported_moving_ms = 2000;
    a.coverage.unknown_active_ms = 2080;
    a.calorie_evidence.capture_duration_us = 2000001;
  }],
  ["negative count", (a) => {
    a.calorie_evidence.selected_edge_count = -1;
  }],
  ["zero count", (a) => {
    a.calorie_evidence.selected_edge_count = 0;
  }],
  ["fractional count", (a) => {
    a.calorie_evidence.selected_edge_count = 1.5;
  }],
  ["NaN count", (a) => {
    a.calorie_evidence.selected_edge_count = NaN;
  }],
  ["zero moving", (a) => {
    a.calorie_supported_gps_moving_ms = 0;
  }],
  ["fractional moving", (a) => {
    a.calorie_supported_gps_moving_ms = 2000.5;
  }],
  ["zero distance", (a) => {
    a.calorie_supported_gps_distance_m = 0;
  }],
  ["negative distance", (a) => {
    a.calorie_supported_gps_distance_m = -1;
  }],
  ["NaN distance", (a) => {
    a.calorie_supported_gps_distance_m = NaN;
  }],
  ["distance exceeds canonical", (a) => {
    a.calorie_supported_gps_distance_m = 3.01;
  }],
  ["distance exceeds binary roundoff", (a) => {
    a.calorie_supported_gps_distance_m = 3 + 1e-12;
  }],
  ["wrong availability", (a) => {
    a.coverage.metric_availability.calories = "available";
  }],
  ["wrong energy basis", (a) => {
    a.coverage.energy_basis = "unavailable";
  }],
  ["zero weight", (a) => {
    a.coverage.weight_kg_used = 0;
  }],
  ["NaN weight", (a) => {
    a.coverage.weight_kg_used = NaN;
  }],
  ["weight provenance", (a) => {
    a.coverage.weight_provenance = "default_fallback";
  }],
  ["wall reversal", (a) => {
    a.coverage.clock_basis.wall_clock_reversal_observed = true;
  }],
  ["wrong clock", (a) => {
    a.coverage.clock_basis.capture_clock_mapping = "wall_reversal_observed";
  }],
  ["wrong source", (a) => {
    a.coverage.moving_support_sources = ["oak_steps"];
  }],
  ["missing coverage", (a) => {
    delete a.coverage;
  }],
  ["step distance mixed", (a) => {
    a.step_distance_m = 1;
  }],
];
for (const [name, mutate] of corruptions) {
  Deno.test(`invalid disclosure: ${name}`, () => {
    const w = fixture();
    mutate(w.client_research_result_json.audit);
    for (const fn of [() => validateAdaptiveCanonical(w), () => run(w)]) {
      let rejected = false;
      try {
        fn();
      } catch (e) {
        rejected = e instanceof AdaptiveCanonicalInvalid;
      }
      check(
        rejected,
        `${name}: expected AdaptiveCanonicalInvalid; result was accepted or wrong error`,
      );
    }
  });
}
