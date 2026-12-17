import {
  assertEquals,
  assertThrows,
} from "https://deno.land/std@0.224.0/assert/mod.ts";
import { computeCanonicalMetrics } from "./index.ts";
import { validateAdaptiveCanonical } from "./adaptive_canonical_contract.ts";
import { AdaptiveCanonicalInvalid } from "./adaptive_canonical_invalid.ts";

// Exact sanitized device telemetry; the database custody envelope was omitted.
const iphoneTelemetry = {
  "activity_type": "walking",
  "mode": "indoor",
  "duration_sec": 51,
  "moving_time_sec": 0,
  "distance_km": 0,
  "steps": 14,
  "calories_kcal": 0,
  "raw_counts": {
    "gps": 18,
    "steps": 10,
  },
  "adaptive_tracking": {
    "activity_type": "walking",
    "avg_pace_min_per_km": null,
    "avg_speed_kmh": 0,
    "calories_available": false,
    "calories_kcal": 0,
    "distance_availability": "partial_estimate",
    "distance_km": 0,
    "distance_m": 0,
    "elapsed_active_ms": 51446,
    "eligibility_gps_edges": {
      "complete": true,
      "edges": [],
      "version": 1,
    },
    "end_us": 51446174,
    "environment": "indoor",
    "epochs": [
      {
        "end_us": 911,
        "paused": false,
        "source": "unavailable",
        "start_us": 0,
      },
      {
        "end_us": 2002049,
        "paused": false,
        "source": "gps",
        "start_us": 911,
      },
      {
        "end_us": 5367179,
        "paused": false,
        "source": "unavailable",
        "start_us": 2002049,
      },
      {
        "end_us": 8274287,
        "paused": false,
        "source": "motion",
        "start_us": 5367179,
      },
      {
        "end_us": 13698861,
        "paused": false,
        "source": "gps",
        "start_us": 8274287,
      },
      {
        "end_us": 20285369,
        "paused": false,
        "source": "motion",
        "start_us": 13698861,
      },
      {
        "end_us": 25698563,
        "paused": false,
        "source": "gps",
        "start_us": 20285369,
      },
      {
        "end_us": 26291364,
        "paused": false,
        "source": "motion",
        "start_us": 25698563,
      },
      {
        "end_us": 31701155,
        "paused": false,
        "source": "gps",
        "start_us": 26291364,
      },
      {
        "end_us": 43763122,
        "paused": false,
        "source": "motion",
        "start_us": 31701155,
      },
      {
        "end_us": 48820999,
        "paused": false,
        "source": "gps",
        "start_us": 43763122,
      },
      {
        "end_us": 51445898,
        "paused": false,
        "source": "motion",
        "start_us": 48820999,
      },
      {
        "end_us": 51446174,
        "paused": false,
        "source": "unavailable",
        "start_us": 51445898,
      },
    ],
    "intervals": [
      {
        "end_us": 7908972,
        "epoch": 3,
        "meters": 0,
        "received_at_us": 7914888,
        "source": "motion",
        "start_us": 5352972,
      },
    ],
    "manual_paused_ms": 0,
    "max_validated_speed_ms": null,
    "measured_ms": 2556,
    "measurement_verification": "partial",
    "moving_time_sec": 0,
    "rejected_intervals": 4,
    "session_id": "9e6d1fb0-7ca9-42cc-83f2-3904ccc7b2f5",
    "steps": 14,
    "supported_ms": 2556,
    "unsupported_intervals": 0,
    "validation_version": 1,
    "version": 1,
  },
  "motion_validation": {
    "accepted_steps": 14,
    "compass_orientation": "unavailable",
    "magnetic_magnitude_variation_ut2": 7.26902846167446,
    "motion_policy": "production_759781f9",
    "native_activity_recognition": "unavailable",
    "pending_intervals": 0,
    "rejected_steps": 78,
    "step_reason_totals": {
      "accepted": {
        "acceleration_rhythm": 14,
      },
      "rejected": {
        "implausible_interval_speed": 78,
      },
      "uncertain": {},
    },
    "supported_cadence_spm": 32.59983700081499,
    "uncertain_steps": 0,
  },
  "coverage": {
    "clock_basis": {
      "capture_clock_mapping": "wall_reversal_observed",
      "elapsed_clock": "monotonic_stopwatch",
      "wall_clock_reversal_observed": true,
    },
    "confirmed_stationary_ms": 0,
    "coverage_completeness": "unavailable",
    "coverage_version": 1,
    "distance_time_alignment": "not_applicable",
    "elapsed_active_ms": 51446,
    "energy_basis": "unavailable",
    "manual_paused_ms": 0,
    "met_code_used": null,
    "met_value_used": null,
    "metric_availability": {
      "avg_pace": "unavailable",
      "avg_speed": "partial_estimate",
      "cadence": "partial_estimate",
      "calories": "unavailable",
      "distance": "partial_estimate",
      "max_speed": "unavailable",
      "moving_pace": "unavailable",
      "moving_speed": "unavailable",
    },
    "moving_availability": "unavailable",
    "moving_support_sources": [
      "none",
    ],
    "stationary_evidence_basis": "none",
    "supported_moving_ms": 0,
    "unknown_active_ms": 51446,
    "weight_kg_used": 74,
    "weight_provenance": "user_profile",
  },
  "measurement_verification": "partial",
  "distance_selection_policy": "adaptive_exclusive_intervals_v1",
};

function iphoneWorkout() {
  const telemetry = structuredClone(iphoneTelemetry);
  const snapshot = telemetry.adaptive_tracking;
  const scalars = {
    distance_km: telemetry.distance_km,
    duration_sec: telemetry.duration_sec,
    moving_time_sec: telemetry.moving_time_sec,
    steps: telemetry.steps,
    calories_kcal: telemetry.calories_kcal,
    avg_speed_kmh: snapshot.avg_speed_kmh,
  };
  // Missing outer fields only: synthetic UTC origin with the captured duration,
  // identity from the snapshot, and required zero-distance audit totals.
  return {
    ...scalars,
    id: snapshot.session_id,
    user_id: "synthetic-owner",
    activity_type: telemetry.activity_type,
    mode: telemetry.mode,
    started_at: "2026-12-14T00:00:00.000000Z",
    ended_at: "2026-12-14T00:00:51.446174Z",
    client_research_result_json: {
      ...scalars,
      version: 1,
      session_id: snapshot.session_id,
      activity_type: telemetry.activity_type,
      mode: telemetry.mode,
      audit: {
        scientific_result_version: 1,
        distance_selection_policy: telemetry.distance_selection_policy,
        adaptive_tracking: snapshot,
        motion_validation: telemetry.motion_validation,
        coverage: telemetry.coverage,
        measurement_verification: telemetry.measurement_verification,
        gps_live_distance_m: 0,
        step_distance_m: 0,
        physical_activity_verified: false,
        max_validated_speed_kmh: null,
      },
    },
  };
}

function anchorIphoneEpoch(snapshot: typeof iphoneTelemetry.adaptive_tracking) {
  const interval = snapshot.intervals[0];
  snapshot.epochs[interval.epoch - 1].end_us = interval.start_us;
  snapshot.epochs[interval.epoch].start_us = interval.start_us;
}

Deno.test("9e6d1fb0 original telemetry rejects the 14207us epoch escape", () => {
  const workout = iphoneWorkout();
  const snapshot = workout.client_research_result_json.audit.adaptive_tracking;
  assertEquals(
    snapshot.epochs[3].start_us - snapshot.intervals[0].start_us,
    14207,
  );
  const error = assertThrows(
    () => validateAdaptiveCanonical(workout),
    AdaptiveCanonicalInvalid,
    "ADAPTIVE_CANONICAL_INVALID",
  );
  assertEquals(error.code, "ADAPTIVE_CANONICAL_INVALID");
});

Deno.test("9e6d1fb0 zero metres and zero moving time pass after client epoch anchoring", async () => {
  const workout = iphoneWorkout();
  const snapshot = workout.client_research_result_json.audit.adaptive_tracking;
  const generated = Deno.env.get("AETRON_INDOOR_CANONICAL_FIXTURE_INPUT");
  if (generated) {
    // Optional actual Dart ledger output proves the client/server boundary.
    Object.assign(snapshot, JSON.parse(await Deno.readTextFile(generated)));
  } else {
    anchorIphoneEpoch(snapshot);
  }
  const expected = structuredClone(iphoneTelemetry.adaptive_tracking);
  anchorIphoneEpoch(expected);
  assertEquals(snapshot, expected);
  const canonical = validateAdaptiveCanonical(workout);
  assertEquals(canonical?.distanceKm, 0);
  assertEquals(canonical?.steps, 14);
  assertEquals(canonical?.movingTimeSec, 0);
  assertEquals(canonical?.caloriesKcal, 0);
  assertEquals(canonical?.measurementVerification, "partial");
  assertEquals(snapshot.measured_ms, 2556);
  assertEquals(snapshot.supported_ms, 2556);
  assertEquals(snapshot.distance_availability, "partial_estimate");
  assertEquals(snapshot.max_validated_speed_ms, null);
  assertEquals(
    workout.client_research_result_json.audit.coverage.clock_basis
      .wall_clock_reversal_observed,
    true,
  );
  const metrics = computeCanonicalMetrics({
    workout,
    rawGpsPoints: [],
    rawStepIntervals: [],
    userProfile: null,
  });
  assertEquals(metrics.distanceKm, 0);
  assertEquals(metrics.steps, 14);
  assertEquals(metrics.movingTimeSec, 0);
  assertEquals(metrics.caloriesKcal, 0);
});

Deno.test("epoch anchoring requires matching support totals without changing archived telemetry", () => {
  const workout = iphoneWorkout();
  const snapshot = workout.client_research_result_json.audit.adaptive_tracking;
  snapshot.intervals[0].start_us = snapshot.epochs[3].start_us;
  // Clamping only the timestamp leaves stale measured and supported totals.
  assertThrows(
    () => validateAdaptiveCanonical(workout),
    AdaptiveCanonicalInvalid,
    "ADAPTIVE_CANONICAL_INVALID",
  );
  snapshot.measured_ms = 2541;
  assertThrows(
    () => validateAdaptiveCanonical(workout),
    AdaptiveCanonicalInvalid,
    "ADAPTIVE_CANONICAL_INVALID",
  );
  snapshot.supported_ms = 2541;
  assertEquals(validateAdaptiveCanonical(workout)?.steps, 14);
  assertEquals(
    iphoneTelemetry.adaptive_tracking.intervals[0].start_us,
    5352972,
  );
  assertEquals(iphoneTelemetry.adaptive_tracking.measured_ms, 2556);
});

const boundaryTampering: Array<
  [string, (s: typeof iphoneTelemetry.adaptive_tracking) => void]
> = [
  ["one microsecond before epoch", (s) => s.intervals[0].start_us--],
  ["capture beyond epoch end", (s) => {
    s.intervals[0].end_us = s.epochs[3].end_us + 1;
    s.intervals[0].received_at_us = s.intervals[0].end_us;
  }],
  ["overlapping capture", (s) => s.intervals.push({ ...s.intervals[0] })],
  ["out-of-order epochs", (s) => {
    [s.epochs[2], s.epochs[3]] = [s.epochs[3], s.epochs[2]];
  }],
  ["negative distance", (s) => s.intervals[0].meters = -1],
  ["forged distance total", (s) => s.distance_m = 1],
  ["positive metres without matching totals", (s) => s.intervals[0].meters = 1],
  ["capture after receipt", (s) => {
    s.intervals[0].received_at_us = s.intervals[0].end_us - 1;
  }],
  ["wrong epoch owner", (s) => s.intervals[0].epoch = 2],
  ["zero duration", (s) => s.intervals[0].end_us = s.intervals[0].start_us],
];
for (const [name, mutate] of boundaryTampering) {
  Deno.test(`corrected iPhone telemetry still rejects ${name}`, () => {
    const workout = iphoneWorkout();
    const snapshot =
      workout.client_research_result_json.audit.adaptive_tracking;
    anchorIphoneEpoch(snapshot);
    mutate(snapshot);
    assertThrows(
      () => validateAdaptiveCanonical(workout),
      AdaptiveCanonicalInvalid,
      "ADAPTIVE_CANONICAL_INVALID",
    );
  });
}

Deno.test("legacy records without adaptive custody keep the null fallback contract", () => {
  assertEquals(validateAdaptiveCanonical({}), null);
  assertEquals(
    validateAdaptiveCanonical({
      client_research_result_json: {
        audit: { coverage: iphoneTelemetry.coverage },
      },
    }),
    null,
  );
});

const fixtures = [
  ...JSON.parse(
    await Deno.readTextFile(
      new URL(
        "../../../../test/fixtures/adaptive_canonical_dart.json",
        import.meta.url,
      ),
    ),
  ),
  ...JSON.parse(
    await Deno.readTextFile(
      new URL(
        "../../../../test/fixtures/adaptive_record_dart.json",
        import.meta.url,
      ),
    ),
  ),
  ...JSON.parse(
    await Deno.readTextFile(
      new URL(
        "../../../../test/fixtures/quality_aware_record_dart.json",
        import.meta.url,
      ),
    ),
  ),
];
const run = (fixture: typeof fixtures[number], weight = 200) =>
  computeCanonicalMetrics({
    workout: fixture.workout,
    rawGpsPoints: [],
    rawStepIntervals: [],
    userProfile: { weight_kg: weight, gender: "male" },
  });
Deno.test("Running development fallback from actual Record preserves metres and rejects provenance tampering", () => {
  const source = "android_rbds_height_cadence_running_development_estimate";
  const fixture = fixtures.find((f: any) =>
    Object.hasOwn(
      f.workout.client_research_result_json.audit.step_distance_sources_m ?? {},
      source,
    )
  );
  if (!fixture) {
    throw new Error("Missing actual Record Running default fallback fixture");
  }
  assertEquals(run(fixture).distanceKm, fixture.expected_snapshot.distance_km);
  for (
    const invalidName of [
      "android_pratama_population_estimate",
      "ios_personally_calibrated_running_estimate",
      "invented_running_coefficient",
    ]
  ) {
    const changed = structuredClone(fixture);
    const audit = changed.workout.client_research_result_json.audit;
    audit.step_distance_sources_m = { [invalidName]: audit.step_distance_m };
    audit.step_distance_source = invalidName;
    assertThrows(() => run(changed), Error, "ADAPTIVE_CANONICAL_INVALID");
  }
  const changed = structuredClone(fixture);
  changed.workout.client_research_result_json.audit
    .step_distance_sources_m[source] += 1;
  assertThrows(() => run(changed), Error, "ADAPTIVE_CANONICAL_INVALID");
});
for (const fixture of fixtures) {
  Deno.test(`actual Dart canonical archive: ${fixture.workout.activity_type}`, () => {
    const metrics = run(fixture);
    const expected = fixture.expected_snapshot;
    assertEquals(metrics.distanceKm, expected.distance_km);
    assertEquals(metrics.avgSpeedKmh, expected.avg_speed_kmh ?? 0);
    assertEquals(metrics.steps, expected.steps);
    assertEquals(
      metrics.durationSec,
      Math.floor(expected.elapsed_active_ms / 1000),
    );
    assertEquals(metrics.caloriesKcal, expected.calories_kcal);
    assertEquals(run(fixture, 20).caloriesKcal, metrics.caloriesKcal);
    assertEquals(metrics.routeMatchMetricsJson.adaptive_tracking, expected);
    assertEquals(
      metrics.routeMatchMetricsJson.workout_validity_status,
      "unverified",
    );
  });
}
Deno.test("partial distance cannot retain complete distance/rate availability", () => {
  const changed = structuredClone(fixtures[0]);
  const snapshot =
    changed.workout.client_research_result_json.audit.adaptive_tracking;
  snapshot.intervals[0].end_us /= 2;
  snapshot.measured_ms /= 2;
  snapshot.distance_availability = "partial_estimate";
  assertThrows(() => run(changed), Error, "ADAPTIVE_CANONICAL_INVALID");
});
Deno.test("paused and moving metadata must match the frozen snapshot", () => {
  for (const key of ["manual_paused_ms", "supported_moving_ms"]) {
    const changed = structuredClone(fixtures[0]);
    changed.workout.client_research_result_json.audit.coverage[key] += 1000;
    changed.workout.client_research_result_json.coverage[key] += 1000;
    assertThrows(() => run(changed), Error, "ADAPTIVE_CANONICAL_INVALID");
  }
});
const changes: Array<[string, (f: any) => void]> = [
  [
    "foreign session",
    (f) =>
      f.workout.client_research_result_json.audit.adaptive_tracking.session_id =
        "foreign",
  ],
  [
    "wrong activity",
    (f) =>
      f.workout.client_research_result_json.audit.adaptive_tracking
        .activity_type = "cycling",
  ],
  [
    "unsupported version",
    (f) =>
      f.workout.client_research_result_json.audit.adaptive_tracking.version = 2,
  ],
  [
    "negative distance",
    (f) =>
      f.workout.client_research_result_json.audit.adaptive_tracking.intervals[0]
        .meters = -1,
  ],
  [
    "nonfinite distance",
    (f) =>
      f.workout.client_research_result_json.audit.adaptive_tracking.intervals[0]
        .meters = Infinity,
  ],
  [
    "overlap",
    (f) =>
      f.workout.client_research_result_json.audit.adaptive_tracking.intervals
        .push({
          ...f.workout.client_research_result_json.audit.adaptive_tracking
            .intervals[0],
        }),
  ],
  [
    "epoch mismatch",
    (f) =>
      f.workout.client_research_result_json.audit.adaptive_tracking.intervals[0]
        .epoch = 100,
  ],
  [
    "pause crossing",
    (f) =>
      f.workout.client_research_result_json.audit.adaptive_tracking.epochs[1]
        .paused = true,
  ],
  [
    "future capture",
    (f) =>
      f.workout.client_research_result_json.audit.adaptive_tracking.intervals[0]
        .end_us = 999999999,
  ],
  ["scalar mismatch", (f) => f.workout.distance_km = 99],
  ["step mismatch", (f) => f.workout.steps = 123],
  [
    "rate mismatch",
    (f) => f.workout.client_research_result_json.avg_speed_kmh = 123,
  ],
  ["calorie mismatch", (f) => f.workout.calories_kcal = 123],
  [
    "coverage overclaim",
    (f) =>
      f.workout.client_research_result_json.audit.adaptive_tracking
        .measured_ms = 999999999,
  ],
  [
    "unsafe clock",
    (f) =>
      f.workout.client_research_result_json.audit.adaptive_tracking.end_us =
        Number.MAX_SAFE_INTEGER + 1,
  ],
];
for (const [name, mutate] of changes) {
  Deno.test(`adaptive archive rejects ${name} without recalculation fallback`, () => {
    const changed = structuredClone(fixtures[0]);
    mutate(changed);
    assertThrows(() => run(changed), Error, "ADAPTIVE_CANONICAL_INVALID");
  });
}
Deno.test("Cycling cannot claim a motion-owned interval", () => {
  const changed = structuredClone(fixtures[2]);
  changed.workout.client_research_result_json.audit.adaptive_tracking.epochs[1]
    .source = "motion";
  changed.workout.client_research_result_json.audit.adaptive_tracking
    .intervals[0].source = "motion";
  assertThrows(() => run(changed), Error, "ADAPTIVE_CANONICAL_INVALID");
});

Deno.test("Android population distance keeps its own source and rejects false source totals", () => {
  const fixture = fixtures.find((f: Record<string, unknown>) => {
    const workout = f.workout as Record<string, unknown>;
    const claim = workout.client_research_result_json as Record<
      string,
      unknown
    >;
    const audit = claim.audit as Record<string, unknown>;
    return audit.step_distance_source === "android_pratama_population_estimate";
  });
  if (!fixture) throw new Error("Missing generated Android Record fixture");
  const result = run(fixture);
  assertEquals(result.distanceKm, fixture.expected_snapshot.distance_km);
  const corrupt = structuredClone(fixture);
  const claim = corrupt.workout.client_research_result_json;
  claim.audit.step_distance_sources_m.android_pratama_population_estimate += 1;
  assertThrows(() => run(corrupt), Error, "ADAPTIVE_CANONICAL_INVALID");
  for (const version of [1, 3, null]) {
    const bypass = structuredClone(corrupt);
    bypass.workout.client_research_result_json.audit
      .distance_authority_version = version;
    assertThrows(() => run(bypass), Error, "ADAPTIVE_CANONICAL_INVALID");
  }
  const wrongGait = structuredClone(fixture);
  const audit = wrongGait.workout.client_research_result_json.audit;
  audit.step_distance_sources_m = {
    android_personally_calibrated_running_estimate: audit.step_distance_m,
  };
  audit.step_distance_source = "android_personally_calibrated_running_estimate";
  assertThrows(() => run(wrongGait), Error, "ADAPTIVE_CANONICAL_INVALID");
});

Deno.test("validated measurement quality survives custody checks without claiming physical authenticity", () => {
  const fixture = structuredClone(fixtures[0]);
  const audit = fixture.workout.client_research_result_json.audit;
  const snapshot = audit.adaptive_tracking;
  Object.assign(snapshot, {
    validation_version: 1,
    supported_ms: snapshot.measured_ms,
    rejected_intervals: 0,
    unsupported_intervals: 0,
    max_validated_speed_ms: 2,
    measurement_verification: "validated",
  });
  Object.assign(audit, {
    measurement_verification: "validated",
    physical_activity_verified: false,
    max_validated_speed_kmh: 7.2,
  });
  const metrics = run(fixture);
  assertEquals(
    metrics.routeMatchMetricsJson.workout_validity_status,
    "verified",
  );
  assertEquals(metrics.routeMatchMetricsJson.physical_activity_verified, false);
  assertEquals(metrics.routeMatchMetricsJson.max_validated_speed_kmh, 7.2);
  snapshot.rejected_intervals = 1;
  snapshot.measurement_verification = "partial";
  audit.measurement_verification = "partial";
  assertEquals(
    run(fixture).routeMatchMetricsJson.workout_validity_status,
    "partial",
  );
  snapshot.supported_ms = 0;
  snapshot.max_validated_speed_ms = null;
  audit.max_validated_speed_kmh = null;
  snapshot.measurement_verification = "unverified";
  audit.measurement_verification = "unverified";
  assertEquals(
    run(fixture).routeMatchMetricsJson.workout_validity_status,
    "unverified",
  );
});
Deno.test("measurement claims reject impossible maxima and contradictory support", () => {
  const fixture = structuredClone(fixtures[0]);
  const audit = fixture.workout.client_research_result_json.audit;
  Object.assign(audit.adaptive_tracking, {
    validation_version: 1,
    supported_ms: 999999999,
    rejected_intervals: 0,
    unsupported_intervals: 0,
    max_validated_speed_ms: 100,
    measurement_verification: "validated",
  });
  assertThrows(() => run(fixture), Error, "ADAPTIVE_CANONICAL_INVALID");
});

Deno.test("guided walking sources are exclusive to Running and conserve mixed metres", () => {
  const runSource = "android_rbds_height_cadence_running_development_estimate";
  const find = (source: string) =>
    fixtures.find((f: typeof fixtures[number]) =>
      f.workout.client_research_result_json.audit.step_distance_source === source
    );
  for (const platform of ["android", "ios"]) {
    const key = `${platform}_guided_walk_pratama_population_estimate`;
    const sample = structuredClone(find(runSource));
    const audit = sample.workout.client_research_result_json.audit;
    const total = audit.step_distance_m;
    audit.step_distance_source = "android_pratama_population_estimate";
    audit.step_distance_sources_m = { android_pratama_population_estimate: total };
    assertThrows(() => run(sample), Error, "ADAPTIVE_CANONICAL_INVALID");
    audit.step_distance_source = key;
    audit.step_distance_sources_m = { [key]: total };
    assertEquals(run(sample).distanceKm, sample.expected_snapshot.distance_km);
    audit.step_distance_source = "mixed_motion_estimates";
    audit.step_distance_sources_m = {
      [key]: total / 2,
      [runSource]: total / 2,
    };
    assertEquals(run(sample).distanceKm, sample.expected_snapshot.distance_km);
    audit.step_distance_sources_m[key] += 1;
    assertThrows(() => run(sample), Error, "ADAPTIVE_CANONICAL_INVALID");

    const wrongSport = structuredClone(
      find("android_pratama_population_estimate"),
    );
    const invalid = wrongSport.workout.client_research_result_json.audit;
    invalid.step_distance_sources_m = { [key]: invalid.step_distance_m };
    invalid.step_distance_source = key;
    assertThrows(() => run(wrongSport), Error, "ADAPTIVE_CANONICAL_INVALID");
  }
});

Deno.test("zero step metres cannot carry a guided claim or malformed source map", () => {
  for (const sport of ["walking", "running", "cycling"]) {
    const fixture = fixtures.find((f: typeof fixtures[number]) =>
      f.workout.activity_type.toLowerCase() === sport &&
      f.workout.client_research_result_json.audit.step_distance_m === 0
    );
    const sample = structuredClone(fixture);
    assertEquals(run(sample).distanceKm, sample.expected_snapshot.distance_km);
    const audit = sample.workout.client_research_result_json.audit;
    const guided = "ios_guided_walk_pratama_population_estimate";
    audit.distance_authority_version = 2;
    audit.step_distance_source = guided;
    assertThrows(() => run(sample), Error, "ADAPTIVE_CANONICAL_INVALID");
    for (const bad of [0, 10, -1, NaN, Infinity]) {
      audit.step_distance_sources_m = { [guided]: bad };
      assertThrows(() => run(sample), Error, "ADAPTIVE_CANONICAL_INVALID");
    }
    delete audit.step_distance_source;
    audit.step_distance_sources_m = { unknown: -1 };
    assertThrows(() => run(sample), Error, "ADAPTIVE_CANONICAL_INVALID");
  }
});
