import { assert, assertEquals } from "jsr:@std/assert";
import { computeCanonicalMetrics } from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";
import {
  classifyIndoorStepClaimGate,
  type WorkerMetricsInput,
} from "../../../backend/supabase/functions/deterministic-finalize-worker/d1_walking_v2_prototype.ts";

const begin = Date.parse("2026-12-01T00:00:00.000Z");
const instant = (offsetMs: number) => new Date(begin + offsetMs).toISOString();
const validPolicy = "live_step_distance_only";

type RawInterval = WorkerMetricsInput["rawStepIntervals"][number];
type Steps = [number, number, number];

function stepIntervals(specs: Steps[]): RawInterval[] {
  return specs.map(([start, end, count]) => ({
    interval_start: instant(start),
    interval_end: instant(end),
    steps_count: count,
  }));
}

function makeCoverage(elapsedMs: number, supportedMs: number) {
  return {
    coverage_version: 1,
    elapsed_active_ms: elapsedMs,
    manual_paused_ms: 0,
    supported_moving_ms: supportedMs,
    confirmed_stationary_ms: 0,
    unknown_active_ms: elapsedMs - supportedMs,
    coverage_completeness: elapsedMs === supportedMs
      ? "complete_positive"
      : "partial",
    moving_availability: elapsedMs === supportedMs ? "complete" : "partial",
    moving_support_sources: ["oak_estimated_positive_intervals"],
    stationary_evidence_basis: "none",
    clock_basis: {
      elapsed_clock: "monotonic_stopwatch",
      capture_clock_mapping: "compatible_utc_wall",
      wall_clock_reversal_observed: false,
    },
    distance_time_alignment: "aligned_supported_step_intervals",
    metric_availability: {
      distance: "available",
      avg_speed: "available",
      avg_pace: "available",
      moving_speed: "unavailable",
      moving_pace: "unavailable",
      cadence: "unavailable",
      calories: "unavailable",
      max_speed: "unavailable",
    },
    weight_kg_used: null,
    weight_provenance: "unavailable",
    energy_basis: "unavailable",
    met_code_used: null,
    met_value_used: null,
    source_generation: "walking-epoch-A",
  };
}

function fixture(
  id: string,
  options: {
    activity?: string;
    elapsedMs?: number;
    supportedMs?: number;
    distanceM?: number;
    count?: number;
    coverage?: boolean;
    outerVersion?: number;
    policy?: string;
    movingSec?: number;
    durationSec?: number;
  } = {},
) {
  const elapsedMs = options.elapsedMs ?? 6000;
  const supportedMs = options.supportedMs ?? 3000;
  const distanceM = options.distanceM ?? 6;
  const activity = options.activity ?? "walking";
  const count = options.count ?? 4;
  const distanceKm = distanceM / 1000;
  const durationSec = options.durationSec ?? Math.floor(elapsedMs / 1000);
  const movingSec = options.movingSec ?? Math.floor(supportedMs / 1000);
  const coverage = makeCoverage(elapsedMs, supportedMs);
  const audit: Record<string, unknown> = {
    scientific_result_version: 1,
    distance_selection_policy: options.policy ?? validPolicy,
    step_distance_m: distanceM,
    gps_live_distance_m: 0,
    raw_gps_fix_count: 0,
  };
  const claim: Record<string, unknown> = {
    version: options.outerVersion ?? 2,
    session_id: id,
    activity_type: activity,
    mode: "indoor",
    distance_km: distanceKm,
    duration_sec: durationSec,
    moving_time_sec: movingSec,
    steps: count,
    calories_kcal: 0,
    source_generation: "walking-epoch-A",
    lap_splits: [],
    filtered_route: [],
    reconstructed_route: [],
    audit,
  };
  if (options.coverage !== false) claim.coverage = coverage;
  const input: WorkerMetricsInput = {
    workout: {
      id,
      user_id: "synthetic-owner",
      activity_type: activity,
      mode: "indoor",
      started_at: instant(0),
      ended_at: instant(elapsedMs),
      duration_sec: durationSec,
      moving_time_sec: movingSec,
      distance_km: distanceKm,
      avg_speed_kmh: 0,
      calories_kcal: 0,
      steps: count,
      client_research_result_json: claim,
    },
    rawGpsPoints: [],
    rawStepIntervals: stepIntervals([[0, supportedMs, count]]),
    userProfile: { weight_kg: 70, gender: null },
  };
  return { input, claim, audit, coverage };
}

type SyntheticCase = ReturnType<typeof fixture>;

function capture(id: string, input: WorkerMetricsInput) {
  const output = computeCanonicalMetrics(input);
  const diagnostics = output.routeMatchMetricsJson;
  type Reconciliation = {
    selected?: boolean;
    reason?: string;
    client_distance_km?: number;
    elapsed_speed_ms?: number;
    supported_speed_ms?: number;
  };
  const rec = diagnostics.client_scientific_reconciliation as
    | Reconciliation
    | undefined;
  const gate = classifyIndoorStepClaimGate(
    input.workout.client_research_result_json,
  );
  const observation = {
    id,
    gate: gate.kind,
    coverageErrors: gate.coverageResolution.errors.map((error) => error.code),
    distanceM: output.distanceKm * 1000,
    avgSpeedKmh: output.avgSpeedKmh,
    calories: output.caloriesKcal,
    steps: output.steps,
    validity: diagnostics.workout_validity_status,
    selected: rec?.selected ?? null,
    reason: rec?.reason ?? diagnostics.distance_provenance ?? null,
    provenance: diagnostics.distance_provenance ?? null,
    archivedClientM: rec?.client_distance_km == null
      ? null
      : rec.client_distance_km * 1000,
    elapsedSpeedMs: rec?.elapsed_speed_ms ?? null,
    supportedSpeedMs: rec?.supported_speed_ms ?? null,
  };
  console.log(`E_D1 ${JSON.stringify(observation)}`);
  return observation;
}

function expectArchiveOnly(id: string, input: WorkerMetricsInput) {
  const observation = capture(id, input);
  assertEquals(observation.distanceM, 0, `${id}: no canonical step distance`);
  assertEquals(observation.selected, false, `${id}: explicit rejection`);
  assertEquals(observation.validity, "unverified");
  assertEquals(observation.archivedClientM, input.workout.distance_km! * 1000);
}

for (
  const [id, activity, durationSec, movingSec, count, distanceM] of [
    ["v1-counter-walking", "walking", 4, 0, 7, 5.278464727916351],
    ["v1-counter-running", "running", 4, 1, 7, 8.49413893230523],
    ["v1-wall-reversal-walking", "walking", 5, 1, 6, 4.524398338214016],
  ] as const
) {
  Deno.test(id, () => {
    const { input } = fixture(id, {
      activity,
      durationSec,
      movingSec,
      count,
      distanceM,
      outerVersion: 1,
      coverage: false,
    });
    expectArchiveOnly(id, input);
  });
}

Deno.test("legacy absent retains explicitly unverified echo", () => {
  const { input } = fixture("legacy-absent");
  input.workout.client_research_result_json = null;
  const observation = capture("legacy-absent", input);
  assertEquals(observation.distanceM, 6);
  assertEquals(observation.reason, "client_reported_indoor_unreplayed");
  assertEquals(observation.validity, "unverified");
});

Deno.test("outer v1 absent coverage is ambiguous after stripping", () => {
  const test = fixture("stripped-v1", { outerVersion: 1, policy: "unknown" });
  const legacy = structuredClone(test.input);
  const historical = legacy.workout.client_research_result_json as Record<
    string,
    unknown
  >;
  delete historical.coverage;
  delete historical.source_generation;
  test.audit.coverage = test.coverage;
  delete test.claim.coverage;
  delete test.audit.coverage;
  delete test.claim.source_generation;
  // The serializer uses outer v1 for both present-day and historical records.
  // If both coverage locations have been stripped, the claim is identical.
  assertEquals(
    test.input.workout.client_research_result_json,
    legacy.workout.client_research_result_json,
  );
  const observed = capture("stripped-v1", test.input);
  assertEquals(observed.gate, "legacy_v1_passthrough");
  assertEquals(
    observed.distanceM,
    6,
    "ambiguity reproduced on the actual hook",
  );
  assertEquals(observed.validity, "unverified");
});

const rejectedMutations: Record<string, (fixture: SyntheticCase) => void> = {
  "v2-missing-unknown-policy": ({ claim, audit }) => {
    delete claim.coverage;
    audit.distance_selection_policy = "live_step_distance_only ";
  },
  "v2-null-unknown-policy": ({ claim, audit }) => {
    claim.coverage = null;
    audit.distance_selection_policy = "LIVE_STEP_DISTANCE_ONLY";
  },
  "v2-missing-before-policy": ({ claim }) => {
    delete claim.coverage;
  },
  "v2-missing-outer-nested-only": ({ claim, audit, coverage }) => {
    delete claim.coverage;
    audit.coverage = coverage;
  },
  "v2-bad-partition": ({ coverage }) => {
    coverage.unknown_active_ms = 1;
  },
  "v2-unsupported-outer-version": ({ claim }) => {
    claim.version = 3;
  },
  "v2-unsupported-coverage-version": ({ claim, coverage }) => {
    claim.coverage = { ...coverage, coverage_version: 2 };
  },
  "v2-mixed-policy": ({ audit }) => {
    audit.distance_selection_policy = "segmented_gps_plus_step_distance";
  },
  "v2-unknown-policy": ({ audit }) => {
    audit.distance_selection_policy = "walking_only";
  },
  "v2-invalid-audit": ({ claim }) => {
    claim.audit = [];
  },
  "v2-wrong-session": ({ claim }) => {
    claim.session_id = "different-synthetic-session";
  },
  "v2-wrong-mode": ({ claim }) => {
    claim.mode = "outdoor";
  },
  "v2-raw-step-count": ({ claim }) => {
    claim.steps = 3;
  },
  "v2-raw-gps-count": ({ audit }) => {
    audit.raw_gps_fix_count = 1;
  },
  "v2-fabricated-route": ({ claim }) => {
    claim.filtered_route = [[{ lat: 0, lng: 0 }]];
  },
  "v2-conflicting-epoch": ({ claim }) => {
    claim.source_generation = "walking-epoch-B";
  },
  "v2-inconsistent-duration": ({ claim }) => {
    claim.duration_sec = 5;
  },
  "v2-inconsistent-distance": ({ claim }) => {
    claim.distance_km = 0.02;
  },
  "v2-invalid-interval-time": ({ input }) => {
    input.rawStepIntervals = stepIntervals([[1000, 999, 4]]);
  },
  "v2-negative-gps-meters": ({ audit }) => {
    audit.gps_live_distance_m = -0.1;
  },
  "v2-nonnumeric-gps-meters": ({ audit }) => {
    audit.gps_live_distance_m = "unknown";
  },
  "v2-duplicate-raw-interval": ({ input }) => {
    input.rawStepIntervals = stepIntervals([[0, 3000, 2], [0, 3000, 2]]);
  },
  "v2-overlapping-raw-interval": ({ input }) => {
    input.rawStepIntervals = stepIntervals([[0, 2000, 2], [1500, 3000, 2]]);
  },
  "v2-outside-workout-interval": ({ input }) => {
    input.rawStepIntervals = stepIntervals([[7000, 10000, 4]]);
  },
  "v2-incompatible-clock": ({ coverage }) => {
    coverage.clock_basis.capture_clock_mapping = "unavailable";
  },
  "v2-wall-reversal": ({ coverage }) => {
    coverage.clock_basis.wall_clock_reversal_observed = true;
    coverage.clock_basis.capture_clock_mapping = "wall_reversal_observed";
  },
  "v2-no-epoch-evidence": ({ claim, coverage }) => {
    delete claim.source_generation;
    Object.assign(coverage, { source_generation: null });
  },
  "v2-gps-support-flag-on-step-policy": ({ coverage }) => {
    coverage.moving_support_sources.push("gps_accepted_edge_ticks");
  },
  "v2-inconsistent-moving-seconds": ({ claim }) => {
    claim.moving_time_sec = 0;
  },
  "v2-contradictory-nested-coverage": ({ audit, coverage }) => {
    audit.coverage = {
      ...coverage,
      supported_moving_ms: 2000,
      unknown_active_ms: 4000,
      source_generation: "walking-epoch-B",
    };
  },
  "v2-malformed-nested-coverage": ({ audit }) => {
    audit.coverage = null;
  },
  "v2-confirmed-zero": ({ coverage }) => {
    Object.assign(coverage, {
      supported_moving_ms: 0,
      confirmed_stationary_ms: 6000,
      unknown_active_ms: 0,
      coverage_completeness: "confirmed_zero",
      moving_availability: "confirmed_zero",
      moving_support_sources: ["none"],
      stationary_evidence_basis: "gps_stationary_sensor_policy",
      distance_time_alignment: "not_applicable",
    });
  },
};

for (const [id, mutate] of Object.entries(rejectedMutations)) {
  Deno.test(id, () => {
    const test = fixture(id);
    mutate(test);
    const observation = capture(id, test.input);
    assertEquals(observation.distanceM, 0, `${id}: invalid step ownership`);
    assertEquals(observation.selected, false, `${id}: explicit rejection`);
    assertEquals(observation.validity, "unverified");
  });
}

for (const activity of ["running", "cycling", "rowing"]) {
  Deno.test(`v2-restrict-${activity}`, () => {
    const id = `v2-restrict-${activity}`;
    const { input } = fixture(id, { activity });
    expectArchiveOnly(id, input);
    if (activity === "cycling") {
      assertEquals(computeCanonicalMetrics(input).steps, 0);
    }
  });
}

for (
  const [id, elapsedMs, supportedMs, distanceM, accepted] of [
    ["v2-999ms-below-cap", 999, 999, 2.996, true],
    ["v2-999ms-above-cap", 999, 999, 2.998, false],
    ["v2-1900ms-below-cap", 1900, 1900, 3.016266, true],
    ["v2-exact-cap", 3000, 3000, 9, true],
    ["v2-elapsed-cap-exceeded", 3000, 3000, 9.001, false],
    ["v2-support-cap-exceeded", 6000, 3000, 9.001, false],
  ] as const
) {
  Deno.test(id, () => {
    const { input } = fixture(id, { elapsedMs, supportedMs, distanceM });
    const observation = capture(id, input);
    assertEquals(observation.selected, accepted);
    assertEquals(observation.validity, "unverified");
    assertEquals(observation.calories, 0);
    if (accepted) {
      assert(Math.abs(observation.distanceM - distanceM) < 1e-12);
      assertEquals(
        observation.avgSpeedKmh,
        Math.round((distanceM / (elapsedMs / 1000)) * 3.6 * 100) / 100,
      );
    }
  });
}

Deno.test("identical nested and outer coverage stay one unverified input", () => {
  const test = fixture("v1-identical-coverage", { outerVersion: 1 });
  test.audit.coverage = structuredClone(test.coverage);
  const observation = capture("v1-identical-coverage", test.input);
  assertEquals(observation.distanceM, 6);
  assertEquals(observation.validity, "unverified");
});

Deno.test("valid GPS v1 with coverage remains delegated", () => {
  const id = "v1-gps-valid";
  const test = fixture(id, {
    outerVersion: 1,
    policy: "recorded_gps_distance",
    count: 0,
  });
  test.input.rawStepIntervals = [];
  test.input.rawGpsPoints = [0, 1, 2, 3].map((index) => ({
    timestamp: instant(index * 2000),
    latitude: index * 0.000015,
    longitude: 0,
    altitude: 0,
    speed: 1,
    accuracy: 1,
    heading: null,
    device_source: "synthetic",
  }));
  test.audit.raw_gps_fix_count = 4;
  test.audit.step_distance_m = 0;
  test.audit.live_distance_km = 0.006;
  test.audit.gps_live_distance_m = 6;
  test.claim.coverage = {
    ...test.coverage,
    moving_support_sources: ["gps_accepted_edge_ticks"],
    distance_time_alignment: "aligned_gps_edges",
  };
  const observed = capture(id, test.input);
  assertEquals(observed.distanceM, 6);
  assertEquals(observed.selected, true);
  assertEquals(observed.reason, "client_recording_distance_preserved");
  assert(observed.validity !== "verified");
});

const uploaderFixture = Deno.env.get("AETRON_D1_CURRENT_ENVELOPE");
if (uploaderFixture) {
  Deno.test("shipping Dart uploader can emit indistinguishable stripped outer v1", async () => {
    const claims = JSON.parse(await Deno.readTextFile(uploaderFixture));
    const test = fixture("synthetic-envelope", { outerVersion: 1 });
    test.input.workout.client_research_result_json = claims.modern;
    const modern = capture("dart-modern-envelope", test.input);
    test.input.workout.client_research_result_json = claims.stripped;
    const stripped = capture("dart-stripped-envelope", test.input);

    assertEquals(modern.gate, "modern_v2_candidate");
    assertEquals(stripped.gate, "legacy_v1_passthrough");
    assertEquals(stripped.distanceM, 6);
    assertEquals(stripped.reason, "indoor_client_distance_unreplayed");
    assertEquals(stripped.provenance, "client_reported_indoor_unreplayed");
    assertEquals(stripped.validity, "unverified");
  });
}
