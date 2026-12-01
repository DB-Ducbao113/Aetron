import {
  classifyIndoorStepClaimGate,
  type D1WalkingV2PolicyMode,
  evaluateWalkingV2StepOnlyPrototype,
  shouldBypassLegacyIndoorEcho,
  WALKING_V2_MAX_EXPECTED_SPEED_MS,
  type WorkerCanonicalMetrics,
  type WorkerMetricsInput,
} from "./d1_walking_v2_prototype.ts";
import { computeCanonicalMetrics } from "./index.ts";

function assert(condition: boolean, message: string): void {
  if (!condition) throw new Error(message);
}

function assertEqual<T>(actual: T, expected: T, message: string): void {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(
      `${message}: expected ${JSON.stringify(expected)}, got ${
        JSON.stringify(actual)
      }`,
    );
  }
}

const BASE_START = "2026-12-01T00:00:00.000Z";

function makeRawStepIntervals(
  steps: number,
  durationSec: number,
): WorkerMetricsInput["rawStepIntervals"] {
  if (steps <= 0) return [];
  const startMs = Date.parse(BASE_START);
  const half = Math.max(1, Math.floor(steps / 2));
  const rest = steps - half;
  const midMs = startMs + Math.max(500, Math.floor((durationSec * 1000) / 2));
  const endMs = startMs + Math.max(1000, durationSec * 1000);
  return rest > 0
    ? [
      {
        interval_start: new Date(startMs).toISOString(),
        interval_end: new Date(midMs).toISOString(),
        steps_count: half,
      },
      {
        interval_start: new Date(midMs).toISOString(),
        interval_end: new Date(endMs).toISOString(),
        steps_count: rest,
      },
    ]
    : [
      {
        interval_start: new Date(startMs).toISOString(),
        interval_end: new Date(endMs).toISOString(),
        steps_count: steps,
      },
    ];
}

function makeRawBaseline(input: WorkerMetricsInput): WorkerCanonicalMetrics {
  // Compute baseline server raw metrics without letting legacy indoor echo
  // leak client distance into server_raw_distance_km.
  const durationSec = input.workout.duration_sec ?? 0;
  const activity = input.workout.activity_type.toLowerCase();
  const rawSteps = activity === "cycling"
    ? 0
    : input.rawStepIntervals.reduce((s, r) => s + r.steps_count, 0);
  return {
    durationSec,
    movingTimeSec: input.workout.moving_time_sec ?? 0,
    distanceKm: 0,
    avgSpeedKmh: 0,
    caloriesKcal: 0,
    steps: rawSteps,
    lapSplits: [],
    filteredRouteJson: [],
    dataQualityScore: 35,
    routeMatchStatus: "not_requested",
    routeDistanceSource: "filtered",
    segmentAudits: [],
    routeMatchMetricsJson: {
      route_source: "none",
      workout_validity_status: "unverified",
      raw_gps_point_count: input.rawGpsPoints.length,
    },
    logSummary: {
      mode: input.workout.mode,
      durationSec,
      movingTimeSec: input.workout.moving_time_sec ?? 0,
      distanceKm: 0,
      avgSpeedKmh: 0,
      caloriesKcal: 0,
      steps: rawSteps,
      workoutValidityStatus: "unverified",
    },
  };
}

function makeValidCoverage(
  overrides: Record<string, unknown> = {},
): Record<string, unknown> {
  return {
    coverage_version: 1,
    elapsed_active_ms: 6000,
    manual_paused_ms: 0,
    supported_moving_ms: 3000,
    confirmed_stationary_ms: 0,
    unknown_active_ms: 3000,
    coverage_completeness: "partial",
    moving_availability: "partial",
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
      moving_speed: "partial_estimate",
      moving_pace: "partial_estimate",
      cadence: "available",
      calories: "partial_estimate",
      max_speed: "unavailable",
    },
    weight_kg_used: 70.0,
    weight_provenance: "user_profile",
    energy_basis: "gross_compendium_2024_1kcal_per_kg_h",
    met_code_used: "17190",
    met_value_used: 3.8,
    source_generation: "oak_v1_epoch_1",
    ...overrides,
  };
}

function makeStepOnlyInput(opts: {
  id: string;
  activity: string;
  durationSec: number;
  movingTimeSec: number;
  steps: number;
  distanceM: number;
  coverage?: unknown;
  claimVersion?: number;
  policy?: string;
  rawGpsPoints?: WorkerMetricsInput["rawGpsPoints"];
  rawStepIntervals?: WorkerMetricsInput["rawStepIntervals"];
  rawGpsFixCount?: number;
  gpsLiveDistanceM?: number;
  filteredRoute?: unknown;
  reconstructedRoute?: unknown;
  recordSourceGeneration?: string | null;
  omitCoverage?: boolean;
}): WorkerMetricsInput {
  const distanceKm = opts.distanceM / 1000;
  const endMs = Date.parse(BASE_START) + opts.durationSec * 1000;
  const claim: Record<string, unknown> = {
    version: opts.claimVersion ?? 2,
    session_id: opts.id,
    activity_type: opts.activity.toLowerCase(),
    mode: "indoor",
    distance_km: distanceKm,
    duration_sec: opts.durationSec,
    moving_time_sec: opts.movingTimeSec,
    steps: opts.steps,
    calories_kcal: 0,
    lap_splits: [],
    ...(opts.filteredRoute !== undefined
      ? { filtered_route: opts.filteredRoute }
      : {}),
    ...(opts.reconstructedRoute !== undefined
      ? { reconstructed_route: opts.reconstructedRoute }
      : {}),
    ...(opts.recordSourceGeneration !== undefined
      ? { source_generation: opts.recordSourceGeneration }
      : {}),
    audit: {
      scientific_result_version: 1,
      distance_selection_policy: opts.policy ?? "live_step_distance_only",
      step_distance_m: opts.distanceM,
      gps_live_distance_m: opts.gpsLiveDistanceM ?? 0,
      raw_gps_fix_count: opts.rawGpsFixCount ?? (opts.rawGpsPoints?.length ?? 0),
    },
  };
  if (!opts.omitCoverage) {
    claim.coverage = opts.coverage ?? makeValidCoverage();
  }
  return {
    workout: {
      id: opts.id,
      user_id: "d1-test-user",
      activity_type: opts.activity,
      mode: "indoor",
      started_at: BASE_START,
      ended_at: new Date(endMs).toISOString(),
      duration_sec: opts.durationSec,
      moving_time_sec: opts.movingTimeSec,
      distance_km: distanceKm,
      avg_speed_kmh: opts.durationSec > 0
        ? Number((distanceKm / (opts.durationSec / 3600)).toFixed(2))
        : 0,
      calories_kcal: 0,
      steps: opts.steps,
      client_research_result_json: claim,
    },
    rawGpsPoints: opts.rawGpsPoints ?? [],
    rawStepIntervals: opts.rawStepIntervals ??
      makeRawStepIntervals(opts.steps, opts.durationSec),
    userProfile: { weight_kg: 70, gender: "male" },
  };
}

function evalBothModes(input: WorkerMetricsInput) {
  const raw = makeRawBaseline(input);
  const strict = evaluateWalkingV2StepOnlyPrototype({
    input,
    raw,
    policyMode: "strict_aligned_only",
  });
  const elapsedBounded = evaluateWalkingV2StepOnlyPrototype({
    input,
    raw,
    policyMode: "elapsed_bounded_partial_unverified",
  });
  return { strict, elapsedBounded };
}

// ============================================================================
// 1. Historical v1 & legacy absent preservation (including all 3 WP-14 locks)
// ============================================================================

Deno.test(
  "D1 prototype preserves all 3 historical v1 WP-14 step-only rejections untouched",
  () => {
    const historicalCases = [
      {
        id: "W14-counter-order-walking",
        activity: "Walking",
        durationSec: 4,
        movingTimeSec: 0,
        steps: 7,
        distanceM: 5.278464727916351,
      },
      {
        id: "W14-counter-order-running",
        activity: "Running",
        durationSec: 4,
        movingTimeSec: 1,
        steps: 7,
        distanceM: 8.49413893230523,
      },
      {
        id: "W14-wall-reversal-walking",
        activity: "Walking",
        durationSec: 5,
        movingTimeSec: 1,
        steps: 6,
        distanceM: 4.524398338214016,
      },
    ];

    for (const c of historicalCases) {
      const input = makeStepOnlyInput({
        ...c,
        claimVersion: 1,
        omitCoverage: true,
      });
      const { strict, elapsedBounded } = evalBothModes(input);
      assertEqual(strict.handled, false, `${c.id} v1 must remain unhandled`);
      assertEqual(
        elapsedBounded.handled,
        false,
        `${c.id} v1 must remain unhandled in elapsed_bounded`,
      );
      assertEqual(
        strict.gate.kind,
        "legacy_v1_passthrough",
        `${c.id} gate kind`,
      );
      assertEqual(
        shouldBypassLegacyIndoorEcho(input.workout.client_research_result_json),
        true,
        `${c.id} v1 live_step_distance_only must still bypass indoor echo`,
      );

      // Active shipping index.ts retains exact 0 m rejection + archived claim
      const shipping = computeCanonicalMetrics(input);
      assertEqual(shipping.distanceKm, 0, `${c.id} shipping v1 distanceKm`);
      const rec = shipping.routeMatchMetricsJson
        .client_scientific_reconciliation as {
          selected: boolean;
          reason: string;
          client_distance_km: number;
          server_raw_distance_km: number;
        };
      assertEqual(rec.selected, false, `${c.id} shipping v1 selected`);
      assertEqual(
        rec.reason,
        "mixed_or_step_claim_not_corroborated_archive_preserved",
        `${c.id} shipping v1 reason`,
      );
      assertEqual(
        rec.server_raw_distance_km,
        0,
        `${c.id} shipping v1 raw distance`,
      );
      assert(
        Math.abs(rec.client_distance_km - c.distanceM / 1000) < 1e-12,
        `${c.id} archived claim preserved`,
      );
    }
  },
);

Deno.test(
  "D1 prototype distinguishes legacy absent (null claim) from modern malformed v2",
  () => {
    const legacyInput: WorkerMetricsInput = {
      workout: {
        id: "legacy-indoor-null-claim",
        user_id: "d1-test-user",
        activity_type: "Walking",
        mode: "indoor",
        started_at: BASE_START,
        ended_at: "2026-12-01T00:00:10.000Z",
        duration_sec: 10,
        moving_time_sec: 0,
        distance_km: 0.015,
        avg_speed_kmh: 5.4,
        calories_kcal: 2,
        steps: 20,
        client_research_result_json: null,
      },
      rawGpsPoints: [],
      rawStepIntervals: makeRawStepIntervals(20, 10),
      userProfile: { weight_kg: 70, gender: "male" },
    };

    const gate = classifyIndoorStepClaimGate(
      legacyInput.workout.client_research_result_json,
    );
    assertEqual(gate.kind, "legacy_absent", "null claim is legacy_absent");
    assertEqual(
      shouldBypassLegacyIndoorEcho(null),
      false,
      "legacy absent keeps separately labeled indoor echo path",
    );
    const evalResult = evaluateWalkingV2StepOnlyPrototype({
      input: legacyInput,
      raw: makeRawBaseline(legacyInput),
    });
    assertEqual(evalResult.handled, false, "legacy absent not hijacked");

    const shipping = computeCanonicalMetrics(legacyInput);
    assertEqual(
      shipping.routeMatchMetricsJson.distance_provenance,
      "client_reported_indoor_unreplayed",
      "legacy absent provenance preserved",
    );
    assertEqual(
      shipping.routeMatchMetricsJson.workout_validity_status,
      "unverified",
      "legacy absent remains unverified",
    );
  },
);

// ============================================================================
// 2. Malformed & missing v2 NEVER fall through to legacy indoor echo
// ============================================================================

Deno.test(
  "D1 prototype fails closed on malformed/missing v2 and blocks legacy indoor echo fallthrough",
  () => {
    const malformedPayloads: Array<{ label: string; claim: unknown }> = [
      { label: "non_object_string", claim: "corrupted-json" },
      { label: "non_object_array", claim: [1, 2, 3] },
      {
        label: "explicit_null_coverage",
        claim: {
          version: 2,
          session_id: "malformed-v2",
          activity_type: "walking",
          mode: "indoor",
          distance_km: 0.01,
          duration_sec: 10,
          moving_time_sec: 5,
          steps: 12,
          coverage: null,
          audit: {
            scientific_result_version: 1,
            distance_selection_policy: "live_step_distance_only",
            step_distance_m: 10,
            raw_gps_fix_count: 0,
          },
        },
      },
      {
        label: "unknown_coverage_version_2",
        claim: {
          version: 2,
          session_id: "malformed-v2",
          activity_type: "walking",
          mode: "indoor",
          distance_km: 0.01,
          duration_sec: 10,
          moving_time_sec: 5,
          steps: 12,
          coverage: makeValidCoverage({ coverage_version: 2 }),
          audit: {
            scientific_result_version: 1,
            distance_selection_policy: "live_step_distance_only",
            step_distance_m: 10,
            raw_gps_fix_count: 0,
          },
        },
      },
      {
        label: "forbidden_confidence_field",
        claim: {
          version: 2,
          session_id: "malformed-v2",
          activity_type: "walking",
          mode: "indoor",
          distance_km: 0.01,
          duration_sec: 10,
          moving_time_sec: 5,
          steps: 12,
          coverage: makeValidCoverage({ confidence_score: 0.95 }),
          audit: {
            scientific_result_version: 1,
            distance_selection_policy: "live_step_distance_only",
            step_distance_m: 10,
            raw_gps_fix_count: 0,
          },
        },
      },
      {
        label: "partition_sum_mismatch",
        claim: {
          version: 2,
          session_id: "malformed-v2",
          activity_type: "walking",
          mode: "indoor",
          distance_km: 0.01,
          duration_sec: 10,
          moving_time_sec: 5,
          steps: 12,
          coverage: makeValidCoverage({
            elapsed_active_ms: 10000,
            supported_moving_ms: 4000,
            confirmed_stationary_ms: 0,
            unknown_active_ms: 4000,
          }),
          audit: {
            scientific_result_version: 1,
            distance_selection_policy: "live_step_distance_only",
            step_distance_m: 10,
            raw_gps_fix_count: 0,
          },
        },
      },
      {
        label: "modern_v2_missing_coverage_block",
        claim: {
          version: 2,
          session_id: "malformed-v2",
          activity_type: "walking",
          mode: "indoor",
          distance_km: 0.01,
          duration_sec: 10,
          moving_time_sec: 5,
          steps: 12,
          audit: {
            scientific_result_version: 1,
            distance_selection_policy: "live_accumulated_adaptive_walk_steps",
            step_distance_m: 10,
            raw_gps_fix_count: 0,
          },
        },
      },
      {
        label: "unsupported_outer_version_99",
        claim: {
          version: 99,
          session_id: "malformed-v2",
          activity_type: "walking",
          mode: "indoor",
          distance_km: 0.01,
        },
      },
    ];

    for (const tc of malformedPayloads) {
      assertEqual(
        shouldBypassLegacyIndoorEcho(tc.claim),
        true,
        `${tc.label}: MUST block legacy indoor echo fallthrough`,
      );
      const input: WorkerMetricsInput = {
        workout: {
          id: "malformed-v2",
          user_id: "d1-test-user",
          activity_type: "Walking",
          mode: "indoor",
          started_at: BASE_START,
          ended_at: "2026-12-01T00:00:10.000Z",
          duration_sec: 10,
          moving_time_sec: 5,
          distance_km: 0.01,
          avg_speed_kmh: 3.6,
          calories_kcal: 1,
          steps: 12,
          client_research_result_json: tc.claim,
        },
        rawGpsPoints: [],
        rawStepIntervals: makeRawStepIntervals(12, 10),
        userProfile: { weight_kg: 70, gender: "male" },
      };

      for (
        const mode of [
          "strict_aligned_only",
          "elapsed_bounded_partial_unverified",
        ] as D1WalkingV2PolicyMode[]
      ) {
        const res = evaluateWalkingV2StepOnlyPrototype({
          input,
          raw: makeRawBaseline(input),
          policyMode: mode,
        });
        assertEqual(res.handled, true, `${tc.label}/${mode}: handled`);
        assertEqual(
          res.reconciliation?.selected,
          false,
          `${tc.label}/${mode}: must fail closed`,
        );
        assertEqual(
          res.canonicalMetrics?.distanceKm,
          0,
          `${tc.label}/${mode}: canonical distance must be 0`,
        );
        assertEqual(
          res.canonicalMetrics?.routeMatchMetricsJson.workout_validity_status,
          "unverified",
          `${tc.label}/${mode}: never verified`,
        );
        assert(
          (res.reconciliation?.validation_errors.length ?? 0) > 0,
          `${tc.label}/${mode}: must report validation error`,
        );
      }
    }
  },
);

// ============================================================================
// 3. Valid Walking v2 aligned & subsecond timing (1900 ms vs 1 s floor)
// ============================================================================

Deno.test(
  "D1 prototype accepts valid aligned Walking v2 as unverified (never verified)",
  () => {
    const input = makeStepOnlyInput({
      id: "v2-valid-aligned-oak-walking",
      activity: "Walking",
      durationSec: 6,
      movingTimeSec: 3,
      steps: 8,
      distanceM: 6.032531117618688,
      coverage: makeValidCoverage({
        elapsed_active_ms: 6000,
        supported_moving_ms: 3000,
        unknown_active_ms: 3000,
        coverage_completeness: "partial",
        moving_availability: "partial",
        distance_time_alignment: "aligned_supported_step_intervals",
      }),
    });

    const { strict, elapsedBounded } = evalBothModes(input);
    for (const [label, res] of [
      ["strict", strict],
      ["elapsedBounded", elapsedBounded],
    ] as const) {
      assertEqual(res.handled, true, `${label}: handled`);
      assertEqual(res.reconciliation?.selected, true, `${label}: selected`);
      assertEqual(
        res.reconciliation?.reason,
        "walking_v2_step_aligned_supported_unverified",
        `${label}: reason`,
      );
      assert(
        Math.abs((res.canonicalMetrics?.distanceKm ?? 0) - 0.006032531117618688) <
          1e-12,
        `${label}: exact client distance preserved`,
      );
      assertEqual(
        res.canonicalMetrics?.routeMatchMetricsJson.workout_validity_status,
        "unverified",
        `${label}: status ceiling strictly unverified`,
      );
      assertEqual(
        res.reconciliation?.can_upgrade_to_verified,
        false,
        `${label}: can_upgrade_to_verified false`,
      );
      assert(
        Math.abs((res.reconciliation?.supported_speed_ms ?? 0) - 2.0108) <
          0.001,
        `${label}: exact supported speed computed`,
      );
    }
  },
);

Deno.test(
  "D1 prototype resolves subsecond truncation (1900 ms aligned vs 1 s floor) without raising 3.0 m/s cap",
  () => {
    // 4 Oak steps = 3.016265558809344 m over 1900 ms exact support.
    // Under v1 floored integer seconds (1 s): 3.016 m/s > 3.0 m/s -> FALSE REJECT!
    // Under v2 exact milliseconds (1.9 s): 1.5875 m/s <= 3.0 m/s -> ACCEPT as unverified!
    const distM = 3.016265558809344;
    const v1Input = makeStepOnlyInput({
      id: "subsecond-1900ms-v1",
      activity: "Walking",
      durationSec: 1,
      movingTimeSec: 1,
      steps: 4,
      distanceM: distM,
      claimVersion: 1,
      omitCoverage: true,
    });
    const v1Shipping = computeCanonicalMetrics(v1Input);
    assertEqual(
      v1Shipping.distanceKm,
      0,
      "v1 floored 1s truncates 1900ms and falsely rejects 3.016 m/s > 3.0 m/s",
    );

    const v2Input = makeStepOnlyInput({
      id: "subsecond-1900ms-v2",
      activity: "Walking",
      durationSec: 1, // floor(1900/1000)
      movingTimeSec: 1,
      steps: 4,
      distanceM: distM,
      coverage: makeValidCoverage({
        elapsed_active_ms: 1900,
        supported_moving_ms: 1900,
        confirmed_stationary_ms: 0,
        unknown_active_ms: 0,
        coverage_completeness: "complete_positive",
        moving_availability: "complete",
        distance_time_alignment: "aligned_supported_step_intervals",
        metric_availability: {
          distance: "available",
          avg_speed: "available",
          avg_pace: "available",
          moving_speed: "available",
          moving_pace: "available",
          cadence: "available",
          calories: "available",
          max_speed: "unavailable",
        },
      }),
    });

    const { strict, elapsedBounded } = evalBothModes(v2Input);
    for (const res of [strict, elapsedBounded]) {
      assertEqual(res.handled, true, "v2 subsecond handled");
      assertEqual(res.reconciliation?.selected, true, "v2 subsecond selected");
      assert(
        Math.abs((res.canonicalMetrics?.distanceKm ?? 0) - distM / 1000) <
          1e-12,
        "v2 subsecond preserves exact distance",
      );
      assert(
        Math.abs((res.reconciliation?.supported_speed_ms ?? 0) - 1.5875) <
          0.001,
        "v2 subsecond divides by exact 1.9 s, not floored 1 s",
      );
      assertEqual(
        res.canonicalMetrics?.routeMatchMetricsJson.workout_validity_status,
        "unverified",
        "v2 subsecond strictly unverified",
      );
    }
  },
);

// ============================================================================
// 4. supported=0 (W14-counter-order-walking v2) & unaligned partial
//    (W14-wall-reversal-walking v2) — explicit sub-mode comparison
// ============================================================================

Deno.test(
  "D1 prototype compares strict_aligned_only vs elapsed_bounded on supported=0 (W14-counter-order-walking v2)",
  () => {
    const distM = 5.278464727916351;
    const input = makeStepOnlyInput({
      id: "W14-counter-order-walking",
      activity: "Walking",
      durationSec: 4,
      movingTimeSec: 0,
      steps: 7,
      distanceM: distM,
      coverage: makeValidCoverage({
        elapsed_active_ms: 4000,
        supported_moving_ms: 0,
        confirmed_stationary_ms: 0,
        unknown_active_ms: 4000,
        coverage_completeness: "unavailable",
        moving_availability: "unavailable",
        moving_support_sources: ["none"],
        distance_time_alignment: "unaligned_partial_or_aggregate",
        metric_availability: {
          distance: "available",
          avg_speed: "available",
          avg_pace: "available",
          moving_speed: "unavailable",
          moving_pace: "unavailable",
          cadence: "available",
          calories: "unavailable",
          max_speed: "unavailable",
        },
        weight_kg_used: null,
        weight_provenance: "unavailable",
        energy_basis: "unavailable",
        met_code_used: null,
        met_value_used: null,
      }),
    });

    const { strict, elapsedBounded } = evalBothModes(input);

    // strict_aligned_only rejects aggregate-only (preserves archive)
    assertEqual(strict.handled, true, "strict handled");
    assertEqual(strict.reconciliation?.selected, false, "strict rejects supported=0");
    assertEqual(strict.canonicalMetrics?.distanceKm, 0, "strict canonical 0");
    assertEqual(
      strict.reconciliation?.reason,
      "walking_v2_unsupported_aggregate_only_archive_preserved",
      "strict reason",
    );
    assertEqual(
      strict.reconciliation?.supported_speed_ms,
      null,
      "strict never fabricates supported speed",
    );
    assert(
      Math.abs((strict.reconciliation?.client_distance_km ?? 0) - distM / 1000) <
        1e-12,
      "strict preserves archived client distance",
    );

    // elapsed_bounded_partial_unverified accepts under elapsed speed bound (1.320 m/s <= 3.0)
    assertEqual(elapsedBounded.handled, true, "elapsedBounded handled");
    assertEqual(
      elapsedBounded.reconciliation?.selected,
      true,
      "elapsedBounded accepts aggregate-only under elapsed bound",
    );
    assert(
      Math.abs(
        (elapsedBounded.canonicalMetrics?.distanceKm ?? 0) - distM / 1000,
      ) < 1e-12,
      "elapsedBounded preserves exact distance",
    );
    assertEqual(
      elapsedBounded.canonicalMetrics?.caloriesKcal,
      0,
      "elapsedBounded does not fabricate calories when moving support unavailable",
    );
    assertEqual(
      elapsedBounded.reconciliation?.supported_speed_ms,
      null,
      "elapsedBounded never fabricates supported speed",
    );
    assertEqual(
      elapsedBounded.canonicalMetrics?.routeMatchMetricsJson
        .workout_validity_status,
      "unverified",
      "elapsedBounded stays strictly unverified",
    );
  },
);

Deno.test(
  "D1 prototype compares strict_aligned_only vs elapsed_bounded on unaligned partial (W14-wall-reversal-walking v2)",
  () => {
    const distM = 4.524398338214016;
    const input = makeStepOnlyInput({
      id: "W14-wall-reversal-walking",
      activity: "Walking",
      durationSec: 5,
      movingTimeSec: 1,
      steps: 6,
      distanceM: distM,
      coverage: makeValidCoverage({
        elapsed_active_ms: 5000,
        supported_moving_ms: 1900,
        confirmed_stationary_ms: 0,
        unknown_active_ms: 3100,
        coverage_completeness: "partial",
        moving_availability: "partial",
        moving_support_sources: ["oak_estimated_positive_intervals"],
        clock_basis: {
          elapsed_clock: "monotonic_stopwatch",
          capture_clock_mapping: "wall_reversal_observed",
          wall_clock_reversal_observed: true,
        },
        distance_time_alignment: "unaligned_partial_or_aggregate",
        metric_availability: {
          distance: "available",
          avg_speed: "available",
          avg_pace: "available",
          moving_speed: "unavailable",
          moving_pace: "unavailable",
          cadence: "available",
          calories: "unavailable",
          max_speed: "unavailable",
        },
        weight_kg_used: null,
        weight_provenance: "unavailable",
        energy_basis: "unavailable",
        met_code_used: null,
        met_value_used: null,
      }),
    });

    const { strict, elapsedBounded } = evalBothModes(input);

    // Neither sub-mode divides total 4.524 m by partial 1.9 s or manufactures a split!
    assertEqual(strict.reconciliation?.supported_speed_ms, null, "strict no unaligned division");
    assertEqual(elapsedBounded.reconciliation?.supported_speed_ms, null, "elapsedBounded no unaligned division");
    assert(
      Math.abs((strict.reconciliation?.elapsed_speed_ms ?? 0) - 0.9049) < 0.001,
      "elapsed speed = 4.5244 / 5.0 = 0.9049 m/s",
    );

    // strict_aligned_only rejects unaligned partial
    assertEqual(strict.reconciliation?.selected, false, "strict rejects unaligned");
    assertEqual(strict.canonicalMetrics?.distanceKm, 0, "strict canonical 0");
    assertEqual(
      strict.reconciliation?.reason,
      "walking_v2_unaligned_partial_support_archive_preserved",
      "strict unaligned reason",
    );

    // elapsed_bounded_partial_unverified accepts under elapsed bound with 0 kcal
    assertEqual(elapsedBounded.reconciliation?.selected, true, "elapsedBounded accepts unaligned");
    assert(
      Math.abs(
        (elapsedBounded.canonicalMetrics?.distanceKm ?? 0) - distM / 1000,
      ) < 1e-12,
      "elapsedBounded distance preserved",
    );
    assertEqual(elapsedBounded.canonicalMetrics?.caloriesKcal, 0, "no fabricated kcal");
    assertEqual(
      elapsedBounded.reconciliation?.reason,
      "walking_v2_elapsed_bounded_partial_unverified",
      "elapsedBounded unaligned reason",
    );
    assertEqual(
      elapsedBounded.canonicalMetrics?.routeMatchMetricsJson
        .workout_validity_status,
      "unverified",
      "strictly unverified",
    );
  },
);

// ============================================================================
// 5. Impossible speed claims (> 3.0 m/s), confirmed_zero contradiction,
//    custody violations, fabricated route, mixed source, mode isolation
// ============================================================================

Deno.test(
  "D1 prototype rejects impossible speed claims (> 3.0 m/s) in both elapsed and aligned supported checks",
  () => {
    assertEqual(WALKING_V2_MAX_EXPECTED_SPEED_MS, 3.0, "cap remains 3.0 m/s");

    // A: Elapsed speed 3.1 m/s > 3.0 m/s
    const tooFastElapsed = makeStepOnlyInput({
      id: "too-fast-elapsed",
      activity: "Walking",
      durationSec: 5,
      movingTimeSec: 5,
      steps: 20,
      distanceM: 15.5,
      coverage: makeValidCoverage({
        elapsed_active_ms: 5000,
        supported_moving_ms: 5000,
        unknown_active_ms: 0,
        coverage_completeness: "complete_positive",
        moving_availability: "complete",
        distance_time_alignment: "aligned_supported_step_intervals",
      }),
    });
    for (const res of Object.values(evalBothModes(tooFastElapsed))) {
      assertEqual(res.reconciliation?.selected, false, "reject elapsed > 3.0 m/s");
      assertEqual(
        res.reconciliation?.reason,
        "elapsed_speed_exceeds_walking_ceiling",
        "elapsed ceiling reason",
      );
      assertEqual(res.canonicalMetrics?.distanceKm, 0, "canonical 0");
    }

    // B: Elapsed speed 0.62 m/s <= 3.0 m/s, but aligned supported speed 3.1 m/s > 3.0 m/s
    const tooFastSupported = makeStepOnlyInput({
      id: "too-fast-supported",
      activity: "Walking",
      durationSec: 10,
      movingTimeSec: 2,
      steps: 8,
      distanceM: 6.2,
      coverage: makeValidCoverage({
        elapsed_active_ms: 10000,
        supported_moving_ms: 2000,
        unknown_active_ms: 8000,
        coverage_completeness: "partial",
        moving_availability: "partial",
        distance_time_alignment: "aligned_supported_step_intervals",
      }),
    });
    for (const res of Object.values(evalBothModes(tooFastSupported))) {
      assertEqual(res.reconciliation?.selected, false, "reject supported > 3.0 m/s");
      assertEqual(
        res.reconciliation?.reason,
        "supported_speed_exceeds_walking_ceiling",
        "supported ceiling reason",
      );
      assertEqual(res.canonicalMetrics?.distanceKm, 0, "canonical 0");
    }
  },
);

Deno.test(
  "D1 prototype rejects confirmed_zero contradiction, raw step mismatch, fabricated route, mixed source, epoch & duration mismatches",
  () => {
    // 1. Confirmed zero stationarity contradicts positive step distance
    const confirmedZero = makeStepOnlyInput({
      id: "confirmed-zero-contradiction",
      activity: "Walking",
      durationSec: 5,
      movingTimeSec: 0,
      steps: 5,
      distanceM: 3.5,
      coverage: makeValidCoverage({
        elapsed_active_ms: 5000,
        supported_moving_ms: 0,
        confirmed_stationary_ms: 5000,
        unknown_active_ms: 0,
        coverage_completeness: "confirmed_zero",
        moving_availability: "confirmed_zero",
        moving_support_sources: ["none"],
        stationary_evidence_basis: "gps_stationary_sensor_policy",
        distance_time_alignment: "not_applicable",
        metric_availability: {
          distance: "available",
          avg_speed: "unavailable",
          avg_pace: "unavailable",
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
      }),
    });
    for (const res of Object.values(evalBothModes(confirmedZero))) {
      assertEqual(res.reconciliation?.selected, false, "confirmed_zero rejected");
      assertEqual(
        res.reconciliation?.reason,
        "walking_v2_contradicts_confirmed_zero_stationarity",
        "confirmed_zero reason",
      );
    }

    // 2. Raw step count mismatch
    const stepMismatch = makeStepOnlyInput({
      id: "raw-step-mismatch",
      activity: "Walking",
      durationSec: 6,
      movingTimeSec: 3,
      steps: 10,
      distanceM: 6.0,
      rawStepIntervals: makeRawStepIntervals(6, 6),
    });
    for (const res of Object.values(evalBothModes(stepMismatch))) {
      assertEqual(res.reconciliation?.selected, false, "step mismatch rejected");
      assertEqual(
        res.reconciliation?.reason,
        "raw_step_custody_mismatch",
        "step mismatch reason",
      );
    }

    // 3. Fabricated geographic route on step-only
    const fabricatedRoute = makeStepOnlyInput({
      id: "fabricated-route-step-only",
      activity: "Walking",
      durationSec: 6,
      movingTimeSec: 3,
      steps: 8,
      distanceM: 6.0,
      filteredRoute: [[
        { lat: 10.0, lng: 106.0 },
        { lat: 10.00005, lng: 106.0 },
      ]],
    });
    for (const res of Object.values(evalBothModes(fabricatedRoute))) {
      assertEqual(res.reconciliation?.selected, false, "fabricated route rejected");
      assertEqual(
        res.reconciliation?.reason,
        "fabricated_route_on_step_only",
        "fabricated route reason",
      );
    }

    // 4. Mixed source rejected by step-only branch (segmented policy & raw GPS present)
    const mixedPolicy = makeStepOnlyInput({
      id: "mixed-policy-rejected",
      activity: "Walking",
      durationSec: 6,
      movingTimeSec: 3,
      steps: 8,
      distanceM: 6.0,
      policy: "segmented_gps_plus_step_distance",
    });
    for (const res of Object.values(evalBothModes(mixedPolicy))) {
      assertEqual(res.reconciliation?.selected, false, "mixed policy rejected");
      assertEqual(
        res.reconciliation?.reason,
        "mixed_source_rejected_by_step_only_branch",
        "mixed policy reason",
      );
    }

    const mixedRawGps = makeStepOnlyInput({
      id: "mixed-raw-gps-rejected",
      activity: "Walking",
      durationSec: 6,
      movingTimeSec: 3,
      steps: 8,
      distanceM: 6.0,
      rawGpsPoints: [{
        timestamp: BASE_START,
        latitude: 10.0,
        longitude: 106.0,
        altitude: 10,
        speed: 1.5,
        accuracy: 5,
        heading: 0,
        device_source: "geolocator_position_stream",
      }],
    });
    for (const res of Object.values(evalBothModes(mixedRawGps))) {
      assertEqual(res.reconciliation?.selected, false, "mixed raw GPS rejected");
      assertEqual(
        res.reconciliation?.reason,
        "mixed_source_rejected_by_step_only_branch",
        "mixed raw GPS reason",
      );
    }

    // 5. Source generation / clock epoch mismatch
    const epochMismatch = makeStepOnlyInput({
      id: "epoch-mismatch",
      activity: "Walking",
      durationSec: 6,
      movingTimeSec: 3,
      steps: 8,
      distanceM: 6.0,
      recordSourceGeneration: "oak_v1_epoch_2",
      coverage: makeValidCoverage({ source_generation: "oak_v1_epoch_1" }),
    });
    for (const res of Object.values(evalBothModes(epochMismatch))) {
      assertEqual(res.reconciliation?.selected, false, "epoch mismatch rejected");
      assertEqual(
        res.reconciliation?.reason,
        "source_epoch_mismatch",
        "epoch mismatch reason",
      );
    }

    // 6. Duration / coverage elapsed mismatch
    const durationMismatch = makeStepOnlyInput({
      id: "duration-mismatch",
      activity: "Walking",
      durationSec: 2,
      movingTimeSec: 2,
      steps: 8,
      distanceM: 6.0,
      coverage: makeValidCoverage({ elapsed_active_ms: 10000, supported_moving_ms: 3000, unknown_active_ms: 7000 }),
    });
    for (const res of Object.values(evalBothModes(durationMismatch))) {
      assertEqual(res.reconciliation?.selected, false, "duration mismatch rejected");
      assertEqual(
        res.reconciliation?.reason,
        "duration_coverage_mismatch",
        "duration mismatch reason",
      );
    }
  },
);

Deno.test(
  "D1 prototype restricts Running step-only and enforces Cycling zero pedestrian steps/distance",
  () => {
    const runningV2 = makeStepOnlyInput({
      id: "W14-counter-order-running-v2",
      activity: "Running",
      durationSec: 4,
      movingTimeSec: 4,
      steps: 7,
      distanceM: 8.49413893230523,
      coverage: makeValidCoverage({
        elapsed_active_ms: 4000,
        supported_moving_ms: 4000,
        unknown_active_ms: 0,
        coverage_completeness: "complete_positive",
        moving_availability: "complete",
        moving_support_sources: ["legacy_step_ticker_heuristic"],
        distance_time_alignment: "aligned_supported_step_intervals",
      }),
    });
    for (const res of Object.values(evalBothModes(runningV2))) {
      assertEqual(res.handled, true, "running v2 handled");
      assertEqual(res.reconciliation?.selected, false, "running v2 restricted");
      assertEqual(
        res.reconciliation?.reason,
        "running_step_baseline_restricted",
        "running restriction reason",
      );
      assertEqual(res.canonicalMetrics?.distanceKm, 0, "running canonical 0");
      assert(
        Math.abs((res.reconciliation?.client_distance_km ?? 0) - 0.00849413893230523) <
          1e-12,
        "running archived claim preserved",
      );
    }

    const cyclingV2 = makeStepOnlyInput({
      id: "cycling-step-v2",
      activity: "Cycling",
      durationSec: 6,
      movingTimeSec: 3,
      steps: 8,
      distanceM: 6.0,
      coverage: makeValidCoverage(),
    });
    for (const res of Object.values(evalBothModes(cyclingV2))) {
      assertEqual(res.handled, true, "cycling v2 handled");
      assertEqual(res.reconciliation?.selected, false, "cycling v2 rejected");
      assertEqual(
        res.reconciliation?.reason,
        "cycling_no_step_distance",
        "cycling reason",
      );
      assertEqual(res.canonicalMetrics?.distanceKm, 0, "cycling canonical 0");
      assertEqual(res.canonicalMetrics?.steps, 0, "cycling canonical 0 steps");
    }
  },
);

Deno.test(
  "D1 prototype does not hijack pure GPS policies (recorded_gps_distance) carrying valid coverage",
  () => {
    const gpsV2 = makeStepOnlyInput({
      id: "gps-v2-passthrough",
      activity: "Walking",
      durationSec: 6,
      movingTimeSec: 3,
      steps: 8,
      distanceM: 6.0,
      policy: "recorded_gps_distance",
      coverage: makeValidCoverage({
        moving_support_sources: ["gps_accepted_edge_ticks"],
        distance_time_alignment: "aligned_gps_edges",
      }),
    });
    const { strict, elapsedBounded } = evalBothModes(gpsV2);
    assertEqual(strict.handled, false, "GPS policy left to GPS reconciler");
    assertEqual(
      elapsedBounded.handled,
      false,
      "GPS policy left to GPS reconciler in elapsedBounded",
    );
  },
);

Deno.test(
  "D1 prototype preserves accepted historical v1 step-only controls and rejects distance/GPS-count/identity/overclaimed mismatches",
  () => {
    // 1. Both WP-14 accepted v1 controls remain untouched (handled: false)
    const controls = [
      {
        id: "W14-pause-terminal-walking",
        durationSec: 8,
        movingTimeSec: 4,
        steps: 11,
        distanceM: 8.294730286725695,
      },
      {
        id: "W14-oak-terminal-walking",
        durationSec: 6,
        movingTimeSec: 3,
        steps: 8,
        distanceM: 6.032531117618688,
      },
    ];
    for (const c of controls) {
      const input = makeStepOnlyInput({
        ...c,
        activity: "Walking",
        claimVersion: 1,
        omitCoverage: true,
      });
      const { strict } = evalBothModes(input);
      assertEqual(strict.handled, false, `${c.id} v1 control unhandled`);
      const shipping = computeCanonicalMetrics(input);
      assert(
        Math.abs(shipping.distanceKm - c.distanceM / 1000) < 1e-12,
        `${c.id} shipping v1 control preserves distance`,
      );
    }

    // 2. Distance component mismatch (> 0.001 km between distance_km and step_distance_m/1000)
    const distMismatch = makeStepOnlyInput({
      id: "distance-component-mismatch",
      activity: "Walking",
      durationSec: 6,
      movingTimeSec: 3,
      steps: 8,
      distanceM: 6.0,
    });
    (distMismatch.workout.client_research_result_json as Record<string, unknown>)
      .distance_km = 0.009; // 9 m vs 6 m step_distance_m
    for (const res of Object.values(evalBothModes(distMismatch))) {
      assertEqual(res.reconciliation?.selected, false, "distance mismatch rejected");
      assertEqual(
        res.reconciliation?.reason,
        "inconsistent_step_distance_components",
        "distance mismatch reason",
      );
    }

    // 3. Raw GPS fix count mismatch
    const gpsCountMismatch = makeStepOnlyInput({
      id: "raw-gps-count-mismatch",
      activity: "Walking",
      durationSec: 6,
      movingTimeSec: 3,
      steps: 8,
      distanceM: 6.0,
      rawGpsFixCount: 2,
    });
    for (const res of Object.values(evalBothModes(gpsCountMismatch))) {
      assertEqual(res.reconciliation?.selected, false, "gps count mismatch rejected");
      assertEqual(
        res.reconciliation?.reason,
        "raw_gps_count_mismatch",
        "gps count mismatch reason",
      );
    }

    // 4. Session ID identity mismatch
    const identityMismatch = makeStepOnlyInput({
      id: "session-a",
      activity: "Walking",
      durationSec: 6,
      movingTimeSec: 3,
      steps: 8,
      distanceM: 6.0,
    });
    (identityMismatch.workout.client_research_result_json as Record<string, unknown>)
      .session_id = "session-b";
    for (const res of Object.values(evalBothModes(identityMismatch))) {
      assertEqual(res.reconciliation?.selected, false, "identity mismatch rejected");
      assertEqual(
        res.reconciliation?.reason,
        "v2_contract_identity_mismatch_archive_preserved",
        "identity mismatch reason",
      );
    }

    // 5. Overclaimed moving_speed on unaligned coverage fails closed at coverage validator
    const overclaimed = makeStepOnlyInput({
      id: "overclaimed-moving-speed",
      activity: "Walking",
      durationSec: 5,
      movingTimeSec: 1,
      steps: 6,
      distanceM: 4.5,
      coverage: makeValidCoverage({
        elapsed_active_ms: 5000,
        supported_moving_ms: 1900,
        unknown_active_ms: 3100,
        coverage_completeness: "partial",
        moving_availability: "partial",
        distance_time_alignment: "unaligned_partial_or_aggregate",
        metric_availability: {
          distance: "available",
          avg_speed: "available",
          avg_pace: "available",
          moving_speed: "available", // FORBIDDEN on unaligned!
          moving_pace: "unavailable",
          cadence: "available",
          calories: "unavailable",
          max_speed: "unavailable",
        },
      }),
    });
    assertEqual(
      shouldBypassLegacyIndoorEcho(overclaimed.workout.client_research_result_json),
      true,
      "overclaimed v2 must bypass legacy indoor echo",
    );
    for (const res of Object.values(evalBothModes(overclaimed))) {
      assertEqual(res.reconciliation?.selected, false, "overclaimed fails closed");
      assertEqual(
        res.reconciliation?.reason,
        "v2_coverage_malformed_archive_preserved",
        "overclaimed reason",
      );
      assert(
        res.reconciliation?.validation_errors.includes(
          "overclaimed_metric_availability",
        ) === true,
        "overclaimed error code preserved",
      );
    }
  },
);
