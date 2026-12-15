import {
  assertEquals,
  assertThrows,
} from "https://deno.land/std@0.224.0/assert/mod.ts";
import { computeCanonicalMetrics } from "./index.ts";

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
