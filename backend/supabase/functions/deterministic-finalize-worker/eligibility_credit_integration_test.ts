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
) {
  const duration = recordedMovingSec + stationarySec;
  const distanceM = recordedMovingSec * 2;
  const rawGpsPoints = Array.from(
    { length: rawMovingSec + 1 },
    (_, i) => gpsPoint(i, i * 2),
  );
  if (rawMovingSec === recordedMovingSec) {
    for (let i = 1; i <= stationarySec; i++) {
      rawGpsPoints.push(gpsPoint(rawMovingSec + i, rawMovingSec * 2));
    }
  }
  const rawStepIntervals = [{
    interval_start: at(0),
    interval_end: at(rawMovingSec),
    steps_count: rawMovingSec * 2,
    device_source: "androidStepCounter",
  }];
  const id = "11111111-1111-4111-8111-111111111111";
  const scalars = {
    distance_km: distanceM / 1000,
    duration_sec: duration,
    moving_time_sec: recordedMovingSec,
    avg_speed_kmh: distanceM * 3.6 / duration,
    steps: rawMovingSec * 2,
    calories_kcal: 0,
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
    moving_support_sources: ["gps_accepted_edge_ticks"],
    stationary_evidence_basis: stationarySec
      ? "gps_stationary_sensor_policy"
      : "none",
    clock_basis: {
      elapsed_clock: "monotonic_stopwatch",
      capture_clock_mapping: "compatible_utc_wall",
      wall_clock_reversal_observed: false,
    },
    distance_time_alignment: "aligned_gps_edges",
    metric_availability: {
      distance: "available",
      avg_speed: "available",
      avg_pace: "available",
      moving_speed: "available",
      moving_pace: "available",
      cadence: "available",
      calories: "unavailable",
      max_speed: "unavailable",
    },
    weight_kg_used: null,
    weight_provenance: "unavailable",
    energy_basis: "unavailable",
    met_code_used: null,
    met_value_used: null,
  };
  const snapshot = {
    version: 1,
    session_id: id,
    activity_type: "walking",
    ...scalars,
    elapsed_active_ms: duration * 1000,
    manual_paused_ms: 0,
    end_us: duration * 1000000,
    measured_ms: duration * 1000,
    distance_m: distanceM,
    distance_availability: "available",
    avg_pace_min_per_km: duration / (60 * scalars.distance_km),
    calories_available: false,
    environment: "outdoor",
    epochs: [{
      source: "gps",
      start_us: 0,
      end_us: duration * 1000000,
      paused: false,
    }],
    intervals: [{
      source: "gps",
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
        meters: 2,
        supported: true,
      })),
    },
  };
  const audit = {
    scientific_result_version: 1,
    distance_selection_policy: "adaptive_exclusive_intervals_v1",
    gps_live_distance_m: distanceM,
    step_distance_m: 0,
    raw_gps_fix_count: rawGpsPoints.length,
    adaptive_tracking: snapshot,
    coverage,
  };
  const workout = {
    id,
    user_id: "synthetic-owner",
    activity_type: "Walking",
    mode: "outdoor",
    started_at: at(0),
    ended_at: at(duration),
    ...scalars,
    client_research_result_json: {
      version: 1,
      session_id: id,
      activity_type: "walking",
      mode: "outdoor",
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

Deno.test("unknown active intervals, missing GPS and missing steps do not earn credit", () => {
  const f = fixture(1000, 1000, 1800);
  Object.assign(f.coverage, {
    confirmed_stationary_ms: 0,
    unknown_active_ms: 1800000,
    coverage_completeness: "partial",
    moving_availability: "partial",
    stationary_evidence_basis: "none",
  });
  assertEquals(f.run().status, "unverified");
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

Deno.test("step aggregate spanning stationary time does not corroborate the moving edges", () => {
  const f = fixture(1000, 1000, 100);
  f.rawStepIntervals[0].interval_end = at(1100);
  const decision = f.run();
  assertEquals(decision.status, "unverified");
  assertEquals(decision.reasons, [
    "platform_steps_not_aligned_with_gps_movement",
  ]);
});

Deno.test("different persisted row at same instant cannot masquerade as a duplicate", () => {
  const f = fixture(1000, 1000);
  f.rawGpsPoints.push({ ...f.rawGpsPoints[100], id: 20000 });
  f.audit.raw_gps_fix_count++;
  assertEquals(f.run().status, "unverified");
});
