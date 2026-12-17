import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { computeCanonicalMetrics, evaluateWorkoutCredit } from "./index.ts";

const start = Date.parse("2026-12-07T10:00:00Z");
const at = (seconds: number) => new Date(start + seconds * 1000).toISOString();
const gpsPoint = (second: number, metres: number) => ({
  id: second + 1,
  timestamp: at(second),
  latitude: metres / 6378137 * 180 / Math.PI,
  longitude: 0,
  altitude: null,
  speed: null,
  heading: null,
  accuracy: 5,
  device_source: "geolocator_position_stream",
  received_at: at(second),
  is_mocked: false,
});

// Exact adaptive measurement contract, with an independent raw path. All
// coordinates are synthetic. The worker's actual canonical and eligibility
// functions are exercised, not a mock of the policy.
function fixture(
  recordedMovingSec = 5000,
  rawMovingSec = 5000,
  stationarySec = 0,
  activity = "walking",
  mode = "outdoor",
  energy: "available" | "partial_estimate" | "unavailable" = "unavailable",
  speedMps = 2,
) {
  const duration = recordedMovingSec + stationarySec;
  const distanceM = recordedMovingSec * speedMps;
  const rawGpsPoints = Array.from(
    { length: rawMovingSec + 1 },
    (_, i) => gpsPoint(i, i * speedMps),
  );
  if (rawMovingSec === recordedMovingSec) {
    for (let i = 1; i <= stationarySec; i++) {
      rawGpsPoints.push(gpsPoint(rawMovingSec + i, rawMovingSec * speedMps));
    }
  }
  if (mode === "indoor") rawGpsPoints.splice(0);
  const stepCount = activity === "cycling"
    ? 0
    : rawMovingSec * (activity === "running" ? 3 : 2);
  const rawStepIntervals = activity === "cycling" ? [] : [{
    interval_start: at(0),
    interval_end: at(rawMovingSec),
    steps_count: stepCount,
    device_source: "androidStepCounter",
  }];
  const id = "11111111-1111-4111-8111-111111111111";
  const scalars = {
    distance_km: distanceM / 1000,
    duration_sec: duration,
    moving_time_sec: recordedMovingSec,
    avg_speed_kmh: distanceM * 3.6 / duration,
    steps: stepCount,
    calories_kcal: energy === "unavailable" ? 0 : 12,
  };
  const coverage = {
    coverage_version: 1,
    elapsed_active_ms: duration * 1000,
    manual_paused_ms: 0,
    supported_moving_ms: recordedMovingSec * 1000,
    confirmed_stationary_ms: stationarySec * 1000,
    unknown_active_ms: 0,
    coverage_completeness: "complete_positive",
    moving_availability: "complete",
    moving_support_sources: [
      mode === "indoor"
        ? "oak_estimated_positive_intervals"
        : "gps_accepted_edge_ticks",
    ],
    stationary_evidence_basis: stationarySec
      ? "gps_stationary_sensor_policy"
      : "none",
    clock_basis: {
      elapsed_clock: "monotonic_stopwatch",
      capture_clock_mapping: "compatible_utc_wall",
      wall_clock_reversal_observed: false,
    },
    distance_time_alignment: mode === "indoor"
      ? "aligned_supported_step_intervals"
      : "aligned_gps_edges",
    metric_availability: {
      distance: "available",
      avg_speed: "available",
      avg_pace: "available",
      moving_speed: "available",
      moving_pace: "available",
      cadence: "available",
      calories: energy,
      max_speed: "unavailable",
    },
    weight_kg_used: energy === "unavailable" ? null : 60,
    weight_provenance: energy === "unavailable"
      ? "unavailable"
      : "user_profile",
    energy_basis: energy === "unavailable"
      ? "unavailable"
      : "gross_compendium_2024_1kcal_per_kg_h",
    met_code_used: null,
    met_value_used: null,
  };
  const snapshot = {
    version: 1,
    session_id: id,
    activity_type: activity,
    ...scalars,
    elapsed_active_ms: duration * 1000,
    manual_paused_ms: 0,
    end_us: duration * 1000000,
    measured_ms: duration * 1000,
    distance_m: distanceM,
    distance_availability: "available",
    avg_pace_min_per_km: duration / (60 * scalars.distance_km),
    calories_available: energy !== "unavailable",
    environment: mode,
    epochs: [{
      source: mode === "indoor" ? "motion" : "gps",
      start_us: 0,
      end_us: duration * 1000000,
      paused: false,
    }],
    intervals: [{
      source: mode === "indoor" ? "motion" : "gps",
      epoch: 0,
      start_us: 0,
      end_us: duration * 1000000,
      meters: distanceM,
      received_at_us: duration * 1000000,
    }],
    eligibility_gps_edges: {
      version: 1,
      complete: true,
      edges: Array.from({ length: recordedMovingSec }, (_, i) => ({
        start_us: i * 1000000,
        end_us: (i + 1) * 1000000,
        epoch: 0,
        meters: speedMps,
        supported: true,
      })),
    },
  };
  const audit = {
    scientific_result_version: 1,
    distance_selection_policy: "adaptive_exclusive_intervals_v1",
    gps_live_distance_m: mode === "indoor" ? 0 : distanceM,
    step_distance_m: mode === "indoor" ? distanceM : 0,
    ...(mode === "indoor"
      ? {
        distance_authority_version: 1,
        step_distance_source: "ios_core_motion_device_estimate",
      }
      : {}),
    raw_gps_fix_count: rawGpsPoints.length,
    adaptive_tracking: snapshot,
    coverage,
  };
  const workout = {
    id,
    user_id: "synthetic-owner",
    activity_type: activity,
    mode,
    started_at: at(0),
    ended_at: at(duration),
    ...scalars,
    client_research_result_json: {
      version: 1,
      session_id: id,
      activity_type: activity,
      mode,
      ...scalars,
      coverage,
      audit,
      filtered_route: [],
      lap_splits: [],
    },
  };
  const run = () => {
    const metrics = computeCanonicalMetrics({
      workout,
      rawGpsPoints,
      rawStepIntervals,
      userProfile: null,
    });
    const decision = evaluateWorkoutCredit(
      workout,
      rawGpsPoints,
      rawStepIntervals,
      metrics,
    );
    assertEquals(metrics.distanceKm, scalars.distance_km);
    assertEquals(metrics.durationSec, scalars.duration_sec);
    assertEquals(metrics.steps, scalars.steps);
    return decision;
  };
  return {
    run,
    workout,
    snapshot,
    coverage,
    audit,
    rawGpsPoints,
    rawStepIntervals,
  };
}

Deno.test("actual worker preserves 10 km but grants zero for only 2 km aligned", () => {
  const f = fixture(5000, 1000);
  const decision = f.run();
  assertEquals(decision.status, "unverified");
  assertEquals(decision.reasons, ["recorded_gps_edges_not_fully_aligned"]);
  // The underlying haversine sum is float8, not a rounded diagnostic.
  assertEquals(
    Math.round(Number(decision.evidence.unsupported_recorded_distance_m)),
    8000,
  );
  assertEquals(
    (decision.evidence.credit_contract as Record<string, unknown>).distance_km,
    null,
  );
});

Deno.test("actual worker accepts full 10 km alignment, not calorie estimation", () => {
  const decision = fixture().run();
  assertEquals(decision.status, "valid");
  assertEquals(decision.evidence.credit_contract, {
    version: 1,
    distance: true,
    duration: true,
    steps: true,
    calories: false,
    workout: true,
    personal_records: true,
    distance_km: 10,
    duration_sec: 5000,
    steps_count: 10000,
    calories_kcal: null,
  });
});

Deno.test("long stationary time does not dilute or multiply aligned moving distance", () => {
  const decision = fixture(1000, 1000, 1800).run();
  assertEquals(decision.status, "valid");
  const contract = decision.evidence.credit_contract as Record<string, unknown>;
  assertEquals(contract.distance_km, 2);
  assertEquals(contract.duration, false);
  assertEquals(contract.personal_records, false);
  assertEquals(
    decision.evidence.independently_observed_stationary_us,
    1800000000,
  );
  assertEquals(decision.evidence.independently_unclassified_wall_us, 0);
});

Deno.test("equal totals at unrelated intervals are not alignment", () => {
  const f = fixture(1000, 1000, 1800);
  for (const edge of f.snapshot.eligibility_gps_edges.edges) {
    edge.start_us += 1800000000;
    edge.end_us += 1800000000;
  }
  assertEquals(f.run().status, "unverified");
});

Deno.test("unknown time never earns duration; independently matched distance remains eligible", () => {
  const f = fixture(1000, 1000, 1800);
  Object.assign(f.coverage, {
    confirmed_stationary_ms: 0,
    unknown_active_ms: 1800000,
    coverage_completeness: "partial",
    moving_availability: "partial",
    stationary_evidence_basis: "none",
  });
  const decision = f.run();
  assertEquals(decision.status, "valid");
  const credit = decision.evidence.credit_contract as Record<string, unknown>;
  assertEquals(credit.distance, true);
  assertEquals(credit.duration, false);
  const noGps = fixture(1000, 1000);
  noGps.rawGpsPoints.splice(0);
  assertEquals(noGps.run().status, "unverified");
  const noSteps = fixture(1000, 1000);
  noSteps.rawStepIntervals.splice(0);
  assertEquals(noSteps.run().status, "unverified");
});

Deno.test("old aggregate-only ledger and incomplete positive archive fail closed", () => {
  const f = fixture(1000, 1000);
  f.snapshot.eligibility_gps_edges.complete = false;
  assertEquals(f.run().status, "unverified");
  const old = fixture(1000, 1000);
  delete (old.snapshot as Partial<typeof old.snapshot>).eligibility_gps_edges;
  assertEquals(old.run().status, "unverified");
});

Deno.test("raw observation retry and equal-time conflicts cannot inflate credit", () => {
  const f = fixture(1000, 1000);
  f.rawGpsPoints.push({ ...f.rawGpsPoints[100] });
  f.audit.raw_gps_fix_count++;
  assertEquals(
    f.run().evidence.credit_contract,
    fixture(1000, 1000).run().evidence.credit_contract,
  );
  f.rawGpsPoints.push({ ...f.rawGpsPoints[100], latitude: 0.1 });
  f.audit.raw_gps_fix_count++;
  assertEquals(f.run().status, "unverified");
});

Deno.test("receipt reversal, mocked endpoint and ambiguous microsecond timestamps abstain", () => {
  const f = fixture(1000, 1000);
  f.rawGpsPoints[100].received_at = at(99);
  assertEquals(f.run().status, "unverified");
  const mocked = fixture(1000, 1000);
  mocked.rawGpsPoints[100].is_mocked = true;
  assertEquals(mocked.run().status, "unverified");
  const ambiguous = fixture(1000, 1000);
  ambiguous.rawGpsPoints.push({
    ...ambiguous.rawGpsPoints[100],
    timestamp: at(100).replace(".000Z", ".000001Z"),
  });
  ambiguous.audit.raw_gps_fix_count++;
  assertEquals(ambiguous.run().status, "unverified");
});

Deno.test("late evidence can restore eligibility without changing recorded metrics", () => {
  const f = fixture(5000, 1000);
  const complete = fixture();
  // The original immutable declaration already names the full evidence set.
  f.audit.raw_gps_fix_count = complete.rawGpsPoints.length;
  assertEquals(f.run().status, "unverified");
  f.rawGpsPoints.splice(0, f.rawGpsPoints.length, ...complete.rawGpsPoints);
  // The archived measurement declared only 2000 steps; raw later arrivals
  // do not change it. Distance can qualify, but step count cannot.
  f.rawStepIntervals.push({
    interval_start: at(1000),
    interval_end: at(5000),
    steps_count: 8000,
    device_source: "androidStepCounter",
  });
  const decision = f.run();
  assertEquals(decision.status, "valid");
  assertEquals(
    (decision.evidence.credit_contract as Record<string, unknown>).steps,
    false,
  );
});

Deno.test("same total distance cannot hide a large per-edge mismatch", () => {
  const f = fixture();
  f.snapshot.eligibility_gps_edges.edges[0].meters = 52;
  for (let i = 1; i <= 50; i++) {
    f.snapshot.eligibility_gps_edges.edges[i].meters = 1;
  }
  const decision = f.run();
  assertEquals(decision.status, "unverified");
  assertEquals(decision.reasons, ["aligned_gps_distance_discrepancy"]);
});

Deno.test("broad step aggregate cannot grant step credit or erase independently aligned GPS distance", () => {
  const f = fixture(1000, 1000, 100);
  f.rawStepIntervals[0].interval_end = at(1100);
  const decision = f.run();
  assertEquals(decision.status, "valid");
  const credit = decision.evidence.credit_contract as Record<string, unknown>;
  assertEquals(credit.distance, true);
  assertEquals(credit.steps, false);
});

Deno.test("different persisted row at same instant cannot masquerade as a duplicate", () => {
  const f = fixture(1000, 1000);
  f.rawGpsPoints.push({ ...f.rawGpsPoints[100], id: 20000 });
  f.audit.raw_gps_fix_count++;
  assertEquals(f.run().status, "unverified");
});

Deno.test("actual canonical worker grants indoor walk/run and outdoor cycling with bound calories", () => {
  for (
    const [activity, mode] of [
      ["walking", "indoor"],
      ["running", "indoor"],
      ["walking", "outdoor"],
      ["running", "outdoor"],
      ["cycling", "outdoor"],
    ]
  ) {
    const f = fixture(120, 120, 0, activity, mode, "available");
    const decision = f.run();
    assertEquals(
      decision.status,
      "valid",
      `${activity}/${mode}: ${decision.reasons}`,
    );
    const contract = decision.evidence.credit_contract as Record<
      string,
      unknown
    >;
    assertEquals(contract.calories, true);
    assertEquals(contract.calories_kcal, 12);
    assertEquals(contract.duration, true);
    assertEquals(contract.distance_km, 0.24);
    assertEquals(contract.steps, activity !== "cycling");
    assertEquals(
      contract.steps_count,
      activity === "cycling" ? null : f.workout.steps,
    );
  }
});

Deno.test("actual canonical worker keeps partial calorie estimates uncredited", () => {
  for (
    const [activity, mode] of [
      ["walking", "indoor"],
      ["running", "indoor"],
      ["walking", "outdoor"],
      ["running", "outdoor"],
      ["cycling", "outdoor"],
    ]
  ) {
    const decision = fixture(120, 120, 0, activity, mode, "partial_estimate")
      .run();
    assertEquals(decision.status, "valid");
    const contract = decision.evidence.credit_contract as Record<
      string,
      unknown
    >;
    assertEquals(contract.calories, false);
    assertEquals(contract.calories_kcal, null);
  }
});

Deno.test("actual worker rejects indoor source forgery and abnormal outdoor cycling", () => {
  for (const activity of ["walking", "running"]) {
    const indoor = fixture(120, 120, 0, activity, "indoor");
    indoor.rawStepIntervals[0].device_source = "client_estimate";
    assertEquals(indoor.run().status, "unverified");
    indoor.rawStepIntervals.splice(0);
    assertEquals(indoor.run().status, "unverified");
  }
  const cycling = fixture(120, 120, 0, "cycling", "outdoor");
  for (const point of cycling.rawGpsPoints) point.latitude *= 20;
  assertEquals(cycling.run().status, "unverified");
  const incomplete = fixture(120, 60, 0, "cycling", "outdoor");
  assertEquals(incomplete.run().status, "unverified");
});

Deno.test("phone cycling replay at 28.8 km/h is not rejected by the 20 km/h intensity gate", () => {
  const f = fixture(120, 120, 0, "cycling", "outdoor", "unavailable", 8);
  const decision = f.run();
  assertEquals(decision.status, "valid", JSON.stringify(decision.reasons));
  assertEquals(
    (decision.evidence.credit_contract as Record<string, unknown>).distance_km,
    0.96,
  );
});

Deno.test("motorized cycling replay above the existing 20 m/s screen never earns credit", () => {
  const f = fixture(120, 120, 0, "cycling", "outdoor", "unavailable", 25);
  assertEquals(f.run().status, "unverified");
});
