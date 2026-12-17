import {
  collectRawPages,
  computeCanonicalMetrics,
  incompleteRawEvidence,
  parseClientRoute,
} from "./index.ts";
import { compendiumDistanceMet } from "../_shared/compendium_met.ts";
import publishedMet from "../../../../test/helpers/benchmark/compendium_2024_rows.json" with {
  type: "json",
};

function assert(condition: unknown, message = "Assertion failed") {
  if (!condition) throw new Error(message);
}

function assertEquals(actual: unknown, expected: unknown) {
  if (actual !== expected) {
    throw new Error(`Expected ${expected}, got ${actual}`);
  }
}

Deno.test("Compendium matches all 35 published activity codes used by Aetron", () => {
  const codes = new Set<string>();
  for (const [activity, rows] of Object.entries(publishedMet)) {
    for (const [mph, code, met] of rows) {
      const result = compendiumDistanceMet(activity, Number(mph) * 1.609344);
      assertEquals(result?.code, code);
      assertEquals(result?.met, met);
      codes.add(String(code));
    }
  }
  assertEquals(codes.size, 35);
});

const workout = {
  id: "00000000-0000-0000-0000-000000000001",
  user_id: "00000000-0000-0000-0000-000000000002",
  activity_type: "cycling",
  mode: "outdoor",
  started_at: "2026-04-26T00:00:00.000Z",
  ended_at: "2026-04-26T00:05:00.000Z",
  duration_sec: 300,
  moving_time_sec: null,
  distance_km: null,
  avg_speed_kmh: null,
  calories_kcal: null,
  steps: null,
};

function gpsPoint(seconds: number, northMeters: number) {
  return {
    timestamp: new Date(Date.parse(workout.started_at) + seconds * 1000)
      .toISOString(),
    latitude: northMeters / 111_320,
    longitude: 0,
    altitude: null,
    speed: null,
    accuracy: 8,
    heading: null,
    device_source: "test",
  };
}

Deno.test("Running Xu observations cannot add canonical steps", () => {
  const input = {
    workout: { ...workout, activity_type: "running", steps: 0 },
    rawGpsPoints: [],
    userProfile: null,
  };
  const interval = {
    interval_start: workout.started_at,
    interval_end: "2026-04-26T00:00:05.000Z",
    steps_count: 5,
    device_source: "xuRunning_observational",
  };
  const observationOnly = computeCanonicalMetrics({
    ...input,
    rawStepIntervals: [interval],
  });
  assertEquals(observationOnly.steps, 0);
  assertEquals(observationOnly.distanceKm, 0);

  const mixed = computeCanonicalMetrics({
    ...input,
    rawStepIntervals: [
      interval,
      {
        interval_start: interval.interval_end,
        interval_end: "2026-04-26T00:00:10.000Z",
        steps_count: 3,
        device_source: "iosCoreMotion",
      },
    ],
  });
  assertEquals(mixed.steps, 3);
});

Deno.test("Walking stationary Oak observations remain archival through worker reconciliation", () => {
  const stored = {
    ...workout,
    activity_type: "walking",
    mode: "indoor",
    distance_km: 0,
    steps: 0,
  };
  const observation = {
    interval_start: workout.started_at,
    interval_end: "2026-04-26T00:00:05.000Z",
    steps_count: 5,
    device_source: "forestOak_stationary_observational",
  };
  const recovery = {
    interval_start: observation.interval_end,
    interval_end: "2026-04-26T00:00:10.000Z",
    steps_count: 3,
    device_source: "forestOak",
  };
  const compute = (steps: number, rawStepIntervals: typeof observation[]) =>
    computeCanonicalMetrics({
      workout: { ...stored, steps },
      rawGpsPoints: [],
      rawStepIntervals,
      userProfile: null,
    });

  const stationary = compute(0, [observation]);
  assertEquals(stationary.steps, 0);
  assertEquals(stationary.distanceKm, 0);
  assertEquals(compute(3, [observation, recovery]).steps, 3);
  assertEquals(compute(3, [recovery]).steps, 3);

  const claim = {
    ...stored,
    client_research_result_json: {
      ...scientificResult({ activity_type: "walking", steps: 3 }),
      audit: { raw_gps_fix_count: 0 },
    },
  };
  assertEquals(
    incompleteRawEvidence(claim, [], [observation]),
    "awaiting_raw_step_upload",
  );
  assertEquals(incompleteRawEvidence(claim, [], [observation, recovery]), null);
});

Deno.test("cycling at allowed 3:00/km or slower remains valid", () => {
  const metrics = computeCanonicalMetrics({
    workout,
    rawGpsPoints: [
      gpsPoint(0, 0),
      gpsPoint(5, 25),
      gpsPoint(10, 50),
      gpsPoint(15, 75),
      gpsPoint(20, 100),
      gpsPoint(25, 125),
      gpsPoint(30, 150),
      gpsPoint(35, 175),
      gpsPoint(40, 200),
    ],
    rawStepIntervals: [],
    userProfile: null,
  });

  assert(metrics.distanceKm > 0.15);
  assertEquals(
    metrics.segmentAudits.every((audit) => audit.status === "valid"),
    true,
  );
  assertEquals(metrics.routeMatchMetricsJson.suspicious_segment_count, 0);
});

Deno.test("a brief cycling peak over 20 km/h keeps the surrounding distance", () => {
  const metrics = computeCanonicalMetrics({
    workout,
    rawGpsPoints: Array.from(
      { length: 31 },
      (_, second) => gpsPoint(second, second * 4 + (second === 10 ? 3 : 0)),
    ),
    rawStepIntervals: [],
    userProfile: null,
  });

  assertEquals(metrics.distanceKm, 0.120);
  assertEquals(metrics.routeMatchMetricsJson.suspicious_segment_count, 0);
});

Deno.test("an isolated cycling GPS spike is excluded while adjacent motion counts", () => {
  const metrics = computeCanonicalMetrics({
    workout,
    rawGpsPoints: Array.from(
      { length: 31 },
      (_, second) => gpsPoint(second, second * 4 + (second === 10 ? 42 : 0)),
    ),
    rawStepIntervals: [],
    userProfile: null,
  });

  assertEquals(metrics.distanceKm, 0.120);
  assertEquals(metrics.routeMatchMetricsJson.cycling_spike_point_count, 1);
  assertEquals(
    metrics.filteredRouteJson.flat().some((point) =>
      point.lat === gpsPoint(10, 82).latitude
    ),
    false,
  );
});

Deno.test("cycling spike screening respects GPS gaps and recovery marks", () => {
  const cases = [
    [gpsPoint(0, 0), gpsPoint(1, 4), gpsPoint(2, 80), gpsPoint(7, 8)],
    [
      gpsPoint(0, 0),
      gpsPoint(1, 4),
      { ...gpsPoint(2, 80), device_source: "gps_recovery" },
      gpsPoint(3, 8),
    ],
  ];

  for (const rawGpsPoints of cases) {
    const metrics = computeCanonicalMetrics({
      workout,
      rawGpsPoints,
      rawStepIntervals: [],
      userProfile: null,
    });

    assertEquals(metrics.distanceKm, 0.004);
    assertEquals(metrics.routeMatchMetricsJson.cycling_spike_point_count, 0);
  }
});

Deno.test("an outdoor step claim without a GPS route remains unverified and preserves steps", () => {
  const endedAt = gpsPoint(60, 0).timestamp;
  const result = computeCanonicalMetrics({
    workout: {
      ...workout,
      activity_type: "walking",
      ended_at: endedAt,
      duration_sec: 60,
      moving_time_sec: 60,
      calories_kcal: 10,
      steps: 120,
    },
    rawGpsPoints: Array.from(
      { length: 61 },
      (_, second) => gpsPoint(second, 0),
    ),
    rawStepIntervals: [{
      interval_start: workout.started_at,
      interval_end: endedAt,
      steps_count: 120,
    }],
    userProfile: { weight_kg: 70, gender: null },
  });

  assertEquals(
    result.routeMatchMetricsJson.workout_validity_status,
    "unverified",
  );
  assertEquals(result.routeMatchMetricsJson.workout_validity_reason, undefined);
  assertEquals(result.distanceKm, 0);
  assertEquals(result.steps, 120);
  assertEquals(result.caloriesKcal, 0);
  assertEquals(result.movingTimeSec, 60);
});

Deno.test("a stationary indoor GPS trace does not erase treadmill steps", () => {
  const result = computeCanonicalMetrics({
    workout: {
      ...workout,
      activity_type: "walking",
      mode: "indoor",
      distance_km: 0.09,
      steps: 120,
    },
    rawGpsPoints: [gpsPoint(0, 0), gpsPoint(5, 0)].map((fix) => ({
      ...fix,
      speed: 0,
    })),
    rawStepIntervals: [],
    userProfile: null,
  });
  assertEquals(
    result.routeMatchMetricsJson.workout_validity_status,
    "unverified",
  );
  assertEquals(result.distanceKm, 0.09);
  assertEquals(result.steps, 120);
});

Deno.test("continuous slow displacement cannot erase outdoor walking steps", () => {
  const speed = 0.2;
  const latitude = 61.45;
  const metersPerLongitudeDegree = 2 * Math.PI * 6371000 *
    Math.cos(latitude * Math.PI / 180) / 360;
  const rawGpsPoints = Array.from({ length: 61 }, (_, second) => ({
    ...gpsPoint(second, 0),
    latitude,
    longitude: 23.85 + speed * second / metersPerLongitudeDegree,
    accuracy: 5,
    speed,
  }));
  const result = computeCanonicalMetrics({
    workout: {
      ...workout,
      activity_type: "walking",
      ended_at: rawGpsPoints.at(-1)!.timestamp,
      duration_sec: 60,
      moving_time_sec: 60,
      distance_km: 0.012,
      steps: 60,
    },
    rawGpsPoints,
    rawStepIntervals: [],
    userProfile: null,
  });

  assert(
    result.routeMatchMetricsJson.workout_validity_reason !== "stationary_gps",
  );
  assertEquals(result.steps, 60);
  assertEquals(result.movingTimeSec, 60);
});

Deno.test("a short stationary window cannot invalidate a longer outdoor session", () => {
  const result = computeCanonicalMetrics({
    workout: { ...workout, activity_type: "walking", steps: 45 },
    rawGpsPoints: [gpsPoint(0, 0), gpsPoint(5, 0)].map((fix) => ({
      ...fix,
      speed: 0,
    })),
    rawStepIntervals: [],
    userProfile: null,
  });
  assertEquals(result.steps, 45);
  assertEquals(
    result.routeMatchMetricsJson.workout_validity_status,
    "unverified",
  );
  assertEquals(
    result.routeMatchMetricsJson.workout_validity_reason,
    undefined,
  );
});

Deno.test("ordinary walking with a corroborated raw route can still be verified", () => {
  const result = computeCanonicalMetrics({
    workout: {
      ...workout,
      activity_type: "walking",
      ended_at: gpsPoint(60, 0).timestamp,
      duration_sec: 60,
      steps: 45,
    },
    rawGpsPoints: Array.from({ length: 61 }, (_, second) => ({
      ...gpsPoint(second, second * 1.2),
      speed: 1.2,
    })),
    rawStepIntervals: [],
    userProfile: null,
  });
  assertEquals(result.steps, 45);
  assertEquals(result.distanceKm, 0.072);
  assertEquals(
    result.routeMatchMetricsJson.workout_validity_status,
    "verified",
  );
});

Deno.test("cycling at 2:00/km is flagged and excluded from canonical distance", () => {
  const metrics = computeCanonicalMetrics({
    workout,
    rawGpsPoints: [
      gpsPoint(0, 0),
      gpsPoint(5, 41.67),
      gpsPoint(10, 83.34),
      gpsPoint(15, 125.01),
      gpsPoint(20, 166.68),
    ],
    rawStepIntervals: [],
    userProfile: null,
  });

  assertEquals(metrics.distanceKm, 0);
  assertEquals(metrics.segmentAudits[0].status, "suspicious");
  assertEquals(metrics.segmentAudits[0].reason, "suspicious_fast_for_cycling");
  assertEquals(metrics.routeMatchMetricsJson.suspicious_segment_count, 2);
  assertEquals(metrics.logSummary.workoutValidityStatus, "unverified");
});

Deno.test("fast cycling followed by idle time remains flagged", () => {
  const idlePoints = Array.from(
    { length: 13 },
    (_, index) => gpsPoint(15 + index * 5, 125.01),
  );
  const metrics = computeCanonicalMetrics({
    workout: { ...workout, duration_sec: 180 },
    rawGpsPoints: [
      gpsPoint(0, 0),
      gpsPoint(5, 41.67),
      gpsPoint(10, 83.34),
      gpsPoint(15, 125.01),
      ...idlePoints,
    ],
    rawStepIntervals: [],
    userProfile: null,
  });

  assertEquals(metrics.distanceKm, 0);
  assertEquals(metrics.segmentAudits[0].status, "suspicious");
  assertEquals(metrics.routeMatchMetricsJson.suspicious_segment_count, 1);
  assert(
    Number(metrics.routeMatchMetricsJson.rest_after_fast_duration_sec ?? 0) >=
      60,
  );
});

// --- Route preservation: never wipe the client's live-snapshot route ---

const clientRoute = [
  Array.from({ length: 12 }, (_, index) => ({ lat: index * 0.0001, lng: 0 })),
];

Deno.test("outdoor with no raw GPS keeps the client live-snapshot route", () => {
  const metrics = computeCanonicalMetrics({
    workout,
    clientFilteredRoute: clientRoute,
    rawGpsPoints: [],
    rawStepIntervals: [],
    userProfile: null,
  });

  assertEquals(metrics.filteredRouteJson.length, 1);
  assertEquals(metrics.filteredRouteJson[0].length, 12);
  assertEquals(metrics.filteredRouteJson[0][0].lat, 0);
  assertEquals(metrics.routeMatchStatus, "pending");
  assertEquals(metrics.routeMatchMetricsJson.route_source, "client_fallback");
});

Deno.test("outdoor with no raw GPS and no client route stays empty", () => {
  const metrics = computeCanonicalMetrics({
    workout,
    rawGpsPoints: [],
    rawStepIntervals: [],
    userProfile: null,
  });

  assertEquals(metrics.filteredRouteJson.length, 0);
  assertEquals(metrics.routeMatchStatus, "not_requested");
  assertEquals(metrics.routeMatchMetricsJson.route_source, "none");
});

Deno.test(
  "suspicious raw points are NOT overridden by the client route fallback",
  () => {
    const metrics = computeCanonicalMetrics({
      workout,
      clientFilteredRoute: clientRoute,
      rawGpsPoints: [
        gpsPoint(0, 0),
        gpsPoint(5, 41.67),
        gpsPoint(10, 83.34),
        gpsPoint(15, 125.01),
        gpsPoint(20, 166.68),
      ],
      rawStepIntervals: [],
      userProfile: null,
    });

    assertEquals(metrics.filteredRouteJson.length, 0);
    assertEquals(metrics.routeMatchMetricsJson.route_source, "none");
  },
);

Deno.test("parseClientRoute accepts jsonb arrays, JSON strings, and garbage", () => {
  assertEquals(parseClientRoute(clientRoute).length, 1);
  assertEquals(parseClientRoute(clientRoute)[0].length, 12);
  assertEquals(parseClientRoute(JSON.stringify(clientRoute))[0].length, 12);
  assertEquals(parseClientRoute("[]").length, 0);
  assertEquals(parseClientRoute(null).length, 0);
  assertEquals(parseClientRoute({ not: "a route" }).length, 0);
  assertEquals(parseClientRoute("not json at all").length, 0);
});

Deno.test("Compendium MET uses moving time, not elapsed time or gender", () => {
  for (const mode of ["indoor", "outdoor"]) {
    const metrics = computeCanonicalMetrics({
      workout: {
        ...workout,
        activity_type: "running",
        mode,
        duration_sec: 1800,
        moving_time_sec: 1500,
        distance_km: 5,
      },
      rawGpsPoints: [],
      rawStepIntervals: [],
      userProfile: { weight_kg: 70, gender: "female" },
    });
    // 5 km in 1500s moving = 12 km/h ≈ 7.46 mph -> PAC 12080 (11.8 MET): 11.8 * 70 * 1500/3600 = 344 kcal
    assertEquals(metrics.caloriesKcal, 344);
    assertEquals(metrics.movingTimeSec, 1500);
  }
});

Deno.test("Compendium MET preserves zero when known moving time is zero", () => {
  const metrics = computeCanonicalMetrics({
    workout: {
      ...workout,
      activity_type: "walking",
      mode: "indoor",
      duration_sec: 300,
      moving_time_sec: 0,
      distance_km: 0.1,
    },
    rawGpsPoints: [],
    rawStepIntervals: [],
    userProfile: { weight_kg: 70, gender: "male" },
  });
  assertEquals(metrics.caloriesKcal, 0);
});

Deno.test("Compendium walking, running and cycling use published speed-specific MET", () => {
  for (
    const [activity, mph, met] of [
      ["walking", 3, 3.8],
      ["walking", 3.7, 4.8],
      ["running", 3.2, 3.3],
      ["running", 5.6, 9],
      ["running", 6.2, 9.3],
      ["cycling", 11, 6.8],
      ["cycling", 15, 10],
    ] as const
  ) {
    const metrics = computeCanonicalMetrics({
      workout: {
        ...workout,
        activity_type: activity,
        mode: "indoor",
        duration_sec: 3600,
        moving_time_sec: 1800,
        distance_km: mph * 1.609344 * .5,
      },
      rawGpsPoints: [],
      rawStepIntervals: [],
      userProfile: { weight_kg: 70, gender: "female" },
    });
    assertEquals(metrics.caloriesKcal, Math.round(met * 35));
  }
});

const cleanRaw = Array.from({ length: 9 }, (_, i) => gpsPoint(i * 5, i * 25));
const clientDistance = 175 / 111_320 * Math.PI / 180 * 6_371_000 / 1000;
const researchRoute = [
  cleanRaw.slice(0, 8).map((point) => ({
    lat: point.latitude,
    lng: point.longitude,
  })),
];

function scientificResult(overrides: Record<string, unknown> = {}) {
  return {
    version: 1,
    session_id: workout.id,
    activity_type: "cycling",
    mode: "outdoor",
    distance_km: clientDistance,
    duration_sec: 300,
    moving_time_sec: 300,
    steps: 0,
    calories_kcal: 0,
    filtered_route: researchRoute,
    reconstructed_route: researchRoute,
    reconstruction_status: "reconstructed_pchip",
    audit: {
      scientific_result_version: 1,
      gps_algorithm: "aekf_4state",
      distance_selection_policy: "aekf_filtered_then_preprocessed_clean",
      raw_gps_fix_count: cleanRaw.length,
      step_distance_m: 0,
      reconstruction_enabled: true,
      reconstruction_method: "monotonePchip",
    },
    ...overrides,
  };
}

function replayScientific(claim: unknown, rawGpsPoints = cleanRaw) {
  return computeCanonicalMetrics({
    workout: {
      ...workout,
      distance_km: clientDistance,
      calories_kcal: 0,
      client_research_result_json: claim,
    },
    rawGpsPoints,
    rawStepIntervals: [],
    userProfile: null,
  });
}

Deno.test("the GPS audit preserves the stored recording distance", () => {
  const claim = scientificResult({
    moving_time_sec: 300,
    audit: {
      scientific_result_version: 1,
      distance_selection_policy: "recorded_gps_distance",
      raw_gps_fix_count: 2,
      live_distance_km: clientDistance,
    },
  });
  const result = replayScientific(claim, [gpsPoint(0, 0), gpsPoint(1, 0)]);
  const audit = result.routeMatchMetricsJson
    .client_scientific_reconciliation as Record<string, unknown>;
  assertEquals(result.distanceKm, clientDistance);
  assertEquals(
    result.routeMatchMetricsJson.workout_validity_status,
    "unverified",
  );
  assertEquals(audit.server_raw_distance_km, 0);
  assertEquals(audit.exact_replay, false);

  const inconsistent = replayScientific({
    ...claim,
    distance_km: clientDistance * 2,
  }, [gpsPoint(0, 0), gpsPoint(1, 0)]);
  assertEquals(inconsistent.distanceKm, 0);
  assertEquals(
    (inconsistent.routeMatchMetricsJson
      .client_scientific_reconciliation as Record<string, unknown>).selected,
    false,
  );

  const inflated = computeCanonicalMetrics({
    workout: {
      ...workout,
      distance_km: 1,
      calories_kcal: 0,
      client_research_result_json: {
        ...claim,
        distance_km: 1,
        audit: {
          ...claim.audit,
          live_distance_km: 1,
          raw_gps_fix_count: cleanRaw.length,
        },
      },
    },
    rawGpsPoints: cleanRaw,
    rawStepIntervals: [],
    userProfile: null,
  });
  assertEquals(inflated.distanceKm, 1);
  assertEquals(
    inflated.routeMatchMetricsJson.workout_validity_status,
    "unverified",
  );
});

Deno.test("Walking recording reconciliation follows distinct persisted GPS keys", () => {
  const first = gpsPoint(0, 0);
  const second = gpsPoint(1, 0);
  const claim = scientificResult({
    activity_type: "walking",
    audit: {
      scientific_result_version: 1,
      distance_selection_policy: "recorded_gps_distance",
      raw_gps_observation_count: 3,
      raw_gps_fix_count: 2,
      live_distance_km: clientDistance,
    },
  });
  const stored = {
    ...workout,
    activity_type: "walking",
    distance_km: clientDistance,
    moving_time_sec: 300,
    steps: 0,
    calories_kcal: 0,
    client_research_result_json: claim,
  };
  const compute = (rawGpsPoints: ReturnType<typeof gpsPoint>[]) =>
    computeCanonicalMetrics({
      workout: stored,
      rawGpsPoints,
      rawStepIntervals: [],
      userProfile: null,
    });

  const local = compute([first, { ...first }, second]);
  const transported = compute([first, second]);
  const localAudit = local.routeMatchMetricsJson
    .client_scientific_reconciliation as Record<string, unknown>;
  const transportedAudit = transported.routeMatchMetricsJson
    .client_scientific_reconciliation as Record<string, unknown>;

  assertEquals(localAudit.reason, "inconsistent_recording_distance");
  assertEquals(localAudit.selected, false);
  assertEquals(transportedAudit.reason, "client_recording_distance_preserved");
  assertEquals(transported.distanceKm, clientDistance);
  assertEquals(transportedAudit.server_raw_distance_km, local.distanceKm);
  assertEquals(transportedAudit.exact_replay, false);
  assertEquals(
    transported.routeMatchMetricsJson.workout_validity_status,
    "unverified",
  );
  assertEquals(incompleteRawEvidence(stored, [first, second], []), null);
  assertEquals(
    incompleteRawEvidence(stored, [first], []),
    "awaiting_raw_gps_upload",
  );
});

Deno.test("recorded_gps_distance accepts PostgreSQL 15-digit float8 round-trip serialization", () => {
  const raw = [gpsPoint(0, 0), gpsPoint(300, 0)];
  const claimKm = 0.5117790377754026;
  const stockPgKm = 0.511779037775403;
  const walkingClaim = scientificResult({
    activity_type: "walking",
    distance_km: claimKm,
    audit: {
      scientific_result_version: 1,
      distance_selection_policy: "recorded_gps_distance",
      raw_gps_fix_count: raw.length,
      live_distance_km: claimKm,
    },
  });
  const walkingResult = computeCanonicalMetrics({
    workout: {
      ...workout,
      activity_type: "walking",
      distance_km: stockPgKm,
      moving_time_sec: 300,
      steps: 0,
      calories_kcal: 0,
      client_research_result_json: walkingClaim,
    },
    rawGpsPoints: raw,
    rawStepIntervals: [],
    userProfile: null,
  });
  const walkingAudit = walkingResult.routeMatchMetricsJson
    .client_scientific_reconciliation as Record<string, unknown>;
  assertEquals(walkingAudit.selected, true);
  assertEquals(walkingAudit.reason, "client_recording_distance_preserved");
  assertEquals(walkingResult.distanceKm, claimKm);

  const longClaimKm = 200.12345678901234;
  const longStockPgKm = 200.123456789012;
  const cyclingClaim = scientificResult({
    activity_type: "cycling",
    distance_km: longClaimKm,
    duration_sec: 36000,
    moving_time_sec: 36000,
    audit: {
      scientific_result_version: 1,
      distance_selection_policy: "recorded_gps_distance",
      raw_gps_fix_count: raw.length,
      live_distance_km: longClaimKm,
    },
  });
  const cyclingResult = computeCanonicalMetrics({
    workout: {
      ...workout,
      activity_type: "cycling",
      ended_at: "2026-04-26T10:00:00.000Z",
      duration_sec: 36000,
      moving_time_sec: 36000,
      distance_km: longStockPgKm,
      steps: 0,
      calories_kcal: 0,
      client_research_result_json: cyclingClaim,
    },
    rawGpsPoints: raw,
    rawStepIntervals: [],
    userProfile: null,
  });
  const cyclingAudit = cyclingResult.routeMatchMetricsJson
    .client_scientific_reconciliation as Record<string, unknown>;
  assertEquals(cyclingAudit.selected, true);
  assertEquals(cyclingAudit.reason, "client_recording_distance_preserved");
  assertEquals(cyclingResult.distanceKm, longClaimKm);
});

Deno.test("recorded_gps_distance rejects DB distance divergence beyond float8 round-trip tolerance", () => {
  const raw = [gpsPoint(0, 0), gpsPoint(300, 0)];
  const claimKm = 0.5117790377754026;
  const longClaimKm = 200.12345678901234;
  for (
    const [activity, durationSec, clientKm, tamperedDbKm] of [
      ["walking", 300, claimKm, claimKm + 1e-9],
      ["cycling", 36000, longClaimKm, longClaimKm + 1e-9],
      ["walking", 300, 0, 1e-15],
    ] as const
  ) {
    const claim = scientificResult({
      activity_type: activity,
      distance_km: clientKm,
      duration_sec: durationSec,
      moving_time_sec: durationSec,
      audit: {
        scientific_result_version: 1,
        distance_selection_policy: "recorded_gps_distance",
        raw_gps_fix_count: raw.length,
        live_distance_km: clientKm,
      },
    });
    const result = computeCanonicalMetrics({
      workout: {
        ...workout,
        activity_type: activity,
        duration_sec: durationSec,
        moving_time_sec: durationSec,
        distance_km: tamperedDbKm,
        steps: 0,
        calories_kcal: 0,
        client_research_result_json: claim,
      },
      rawGpsPoints: raw,
      rawStepIntervals: [],
      userProfile: null,
    });
    const audit = result.routeMatchMetricsJson
      .client_scientific_reconciliation as Record<string, unknown>;
    assertEquals(audit.selected, false);
    assertEquals(audit.reason, "inconsistent_recording_distance");
  }
});

Deno.test("recorded_gps_distance still requires exact live_distance_km match inside JSONB", () => {
  const raw = [gpsPoint(0, 0), gpsPoint(300, 0)];
  const claimKm = 0.5117790377754026;
  const roundedLiveKm = 0.511779037775403;
  const claim = scientificResult({
    activity_type: "walking",
    distance_km: claimKm,
    audit: {
      scientific_result_version: 1,
      distance_selection_policy: "recorded_gps_distance",
      raw_gps_fix_count: raw.length,
      live_distance_km: roundedLiveKm,
    },
  });
  const result = computeCanonicalMetrics({
    workout: {
      ...workout,
      activity_type: "walking",
      distance_km: claimKm,
      moving_time_sec: 300,
      steps: 0,
      calories_kcal: 0,
      client_research_result_json: claim,
    },
    rawGpsPoints: raw,
    rawStepIntervals: [],
    userProfile: null,
  });
  const audit = result.routeMatchMetricsJson
    .client_scientific_reconciliation as Record<string, unknown>;
  assertEquals(audit.selected, false);
  assertEquals(audit.reason, "inconsistent_recording_distance");
});

Deno.test("recorded GPS kcal are carried through sync even when the profile weight changes", () => {
  const claim = scientificResult({
    calories_kcal: 7,
    audit: {
      scientific_result_version: 1,
      distance_selection_policy: "recorded_gps_distance",
      raw_gps_fix_count: cleanRaw.length,
      live_distance_km: clientDistance,
    },
  });
  const result = computeCanonicalMetrics({
    workout: {
      ...workout,
      distance_km: clientDistance,
      calories_kcal: 7,
      client_research_result_json: claim,
    },
    rawGpsPoints: cleanRaw,
    rawStepIntervals: [],
    userProfile: { weight_kg: 90, gender: null },
  });
  assertEquals(result.distanceKm, clientDistance);
  assertEquals(result.caloriesKcal, 7);
});

Deno.test("clean bounded client AEKF distance is retained; trajectory reconstruction is archived only", () => {
  const result = replayScientific(scientificResult());
  assertEquals(result.distanceKm, clientDistance);
  assertEquals(result.routeMatchStatus, "not_requested");
  assertEquals(result.routeDistanceSource, "filtered");
  assertEquals(result.routeMatchMetricsJson.reconstruction_display_only, false);
  assertEquals(result.routeMatchMetricsJson.reconstruction_archived_only, true);
  assertEquals(result.reconstructedRouteJson?.length, 0);
  assertEquals(result.filteredRouteJson[0][0].timestamp, undefined);
  const audit = result.routeMatchMetricsJson
    .client_scientific_reconciliation as Record<string, unknown>;
  assertEquals(audit.selected, true);
  assertEquals(audit.exact_replay, false);
  assert(Number(audit.server_raw_distance_km) > result.distanceKm);
});

Deno.test("unverified remote trajectory reconstruction geometry is never promoted by a clean AEKF claim", () => {
  const result = replayScientific(scientificResult({
    reconstructed_route: [[{ lat: 80, lng: 150 }, { lat: 81, lng: 151 }]],
  }));
  assertEquals(result.distanceKm, clientDistance);
  assertEquals(result.reconstructedRouteJson?.length, 0);
  assertEquals(result.routeMatchStatus, "not_requested");
});

Deno.test("mixed walking ending indoors or outdoors retains bounded reported total and raw audit", () => {
  const raw = Array.from({ length: 9 }, (_, i) => gpsPoint(i * 5, i * 6));
  const route = [
    raw.map((point) => ({ lat: point.latitude, lng: point.longitude })),
  ];
  const gpsKm = 48 / 111_320 * Math.PI / 180 * 6_371_000 / 1000;
  const distance = gpsKm + 0.075;
  const intervals = [{
    interval_start: workout.started_at,
    interval_end: workout.ended_at,
    steps_count: 100,
  }];
  for (const mode of ["indoor", "outdoor"]) {
    const claim = scientificResult({
      activity_type: "walking",
      mode,
      steps: 100,
      distance_km: distance,
      filtered_route: route,
      audit: {
        scientific_result_version: 1,
        distance_selection_policy: "segmented_gps_plus_step_distance",
        raw_gps_fix_count: raw.length,
        step_distance_m: 75,
        gps_live_distance_m: gpsKm * 1000,
      },
    });
    const result = computeCanonicalMetrics({
      workout: {
        ...workout,
        activity_type: "walking",
        mode,
        distance_km: distance,
        steps: 100,
        client_research_result_json: claim,
      },
      rawGpsPoints: raw,
      rawStepIntervals: intervals,
      userProfile: null,
    });
    const audit = result.routeMatchMetricsJson
      .client_scientific_reconciliation as Record<string, unknown>;
    assertEquals(result.distanceKm, distance);
    assertEquals(result.steps, 100);
    assertEquals(audit.selected, true);
    assertEquals(audit.exact_replay, false);
    assertEquals(
      result.routeMatchMetricsJson.workout_validity_status,
      "unverified",
    );
    assertEquals(
      result.routeMatchMetricsJson.source_interval_overlap_verified,
      false,
    );
    assert(result.segmentAudits.length > 0);
    assert(result.filteredRouteJson.length > 0);
    assertEquals(result.reconstructedRouteJson?.length, 0);
  }
});

Deno.test("mixed claim cannot replace audit with missing step observations", () => {
  const walkingRaw = Array.from(
    { length: 9 },
    (_, i) => gpsPoint(i * 5, i * 6),
  );
  const claim = scientificResult({
    activity_type: "walking",
    mode: "indoor",
    steps: 100,
    audit: {
      scientific_result_version: 1,
      distance_selection_policy: "segmented_gps_plus_step_distance",
      step_distance_m: 75,
      raw_gps_fix_count: walkingRaw.length,
    },
  });
  const row = {
    ...workout,
    activity_type: "walking",
    mode: "indoor",
    steps: 100,
    client_research_result_json: claim,
  };
  assertEquals(
    incompleteRawEvidence(row, walkingRaw, []),
    "awaiting_raw_step_upload",
  );
  assertEquals(
    incompleteRawEvidence(row, walkingRaw.slice(0, 8), []),
    "awaiting_raw_gps_upload",
  );
  const result = computeCanonicalMetrics({
    workout: row,
    rawGpsPoints: walkingRaw,
    rawStepIntervals: [],
    userProfile: null,
  });
  const audit = result.routeMatchMetricsJson
    .client_scientific_reconciliation as Record<string, unknown>;
  assertEquals(audit.selected, false);
  assertEquals(audit.client_step_distance_m, 75);
  assert(result.segmentAudits.length > 0);
  assertEquals(result.reconstructedRouteJson?.length, 0);
});

Deno.test("native iOS distance-only update preserves canonical metres with zero aggregate steps", () => {
  const distanceKm = 0.0125;
  const claim = scientificResult({
    activity_type: "walking",
    mode: "indoor",
    distance_km: distanceKm,
    steps: 0,
    filtered_route: [],
    audit: {
      scientific_result_version: 1,
      distance_selection_policy: "live_step_distance_only",
      step_distance_source: "ios_core_motion_device_estimate",
      distance_authority_version: 1,
      distance_owner_total_m: 12.5,
      step_distance_m: 12.5,
      gps_live_distance_m: 0,
      raw_gps_fix_count: 0,
      live_distance_km: distanceKm,
    },
  });
  const result = computeCanonicalMetrics({
    workout: {
      ...workout,
      activity_type: "walking",
      mode: "indoor",
      distance_km: distanceKm,
      steps: 0,
      moving_time_sec: 300,
      client_research_result_json: claim,
    },
    rawGpsPoints: [],
    rawStepIntervals: [],
    userProfile: null,
  });
  assertEquals(result.distanceKm, distanceKm);
  assertEquals(result.caloriesKcal, 0);
  const audit = result.routeMatchMetricsJson
    .client_scientific_reconciliation as Record<string, unknown>;
  assertEquals(audit.selected, true);
  assertEquals(audit.reason, "client_native_distance_preserved_unverified");
  assertEquals(result.routeMatchMetricsJson.step_distance_verified, false);
  assertEquals(
    result.routeMatchMetricsJson.source_interval_overlap_verified,
    false,
  );
});

Deno.test("exclusive native/GPS owner totals remain canonical despite raw GPS discrepancy", () => {
  const raw = [gpsPoint(0, 0), gpsPoint(5, 50), gpsPoint(10, 200)];
  const distanceKm = 0.06;
  const claim = scientificResult({
    activity_type: "running",
    mode: "outdoor",
    distance_km: distanceKm,
    steps: 12,
    filtered_route: [],
    audit: {
      scientific_result_version: 1,
      distance_selection_policy: "segmented_gps_plus_step_distance",
      step_distance_source: "ios_core_motion_device_estimate",
      distance_authority_version: 1,
      distance_owner_total_m: 60,
      step_distance_m: 10,
      gps_live_distance_m: 50,
      raw_gps_fix_count: raw.length,
      live_distance_km: distanceKm,
    },
  });
  const result = computeCanonicalMetrics({
    workout: {
      ...workout,
      activity_type: "running",
      mode: "outdoor",
      distance_km: distanceKm,
      steps: 12,
      moving_time_sec: 300,
      client_research_result_json: claim,
    },
    rawGpsPoints: raw,
    rawStepIntervals: [{
      interval_start: workout.started_at,
      interval_end: workout.ended_at,
      steps_count: 12,
      device_source: "iosCoreMotion",
    }],
    userProfile: null,
  });
  assertEquals(result.distanceKm, distanceKm);
  const audit = result.routeMatchMetricsJson
    .client_scientific_reconciliation as Record<string, unknown>;
  assertEquals(audit.selected, true);
  assertEquals(audit.exact_replay, false);
  assertEquals(
    result.routeMatchMetricsJson.source_interval_overlap_verified,
    false,
  );
});

Deno.test("native distance policy rejects inconsistent source totals and cycling claims", () => {
  const baseline = {
    scientific_result_version: 1,
    distance_selection_policy: "live_step_distance_only",
    step_distance_source: "ios_core_motion_device_estimate",
    distance_authority_version: 1,
    distance_owner_total_m: 12.5,
    step_distance_m: 12.5,
    gps_live_distance_m: 0,
    raw_gps_fix_count: 0,
    live_distance_km: 0.0125,
  };
  for (
    const [activity, audit] of [
      ["walking", { ...baseline, distance_owner_total_m: 100 }],
      ["cycling", baseline],
    ] as const
  ) {
    const result = computeCanonicalMetrics({
      workout: {
        ...workout,
        activity_type: activity,
        mode: "indoor",
        distance_km: 0.0125,
        steps: 0,
        moving_time_sec: 300,
        client_research_result_json: scientificResult({
          activity_type: activity,
          mode: "indoor",
          distance_km: 0.0125,
          audit,
        }),
      },
      rawGpsPoints: [],
      rawStepIntervals: [],
      userProfile: null,
    });
    const reconciliation = result.routeMatchMetricsJson
      .client_scientific_reconciliation as Record<string, unknown>;
    assertEquals(reconciliation.selected, false);
    assertEquals(
      reconciliation.reason,
      "native_distance_authority_claim_inconsistent",
    );
  }
});

Deno.test("raw route and audit do not bridge a gap inside one audit bucket", () => {
  const raw = [
    gpsPoint(0, 0),
    gpsPoint(5, 6),
    gpsPoint(50, 200),
    gpsPoint(55, 206),
  ];
  const result = computeCanonicalMetrics({
    workout: { ...workout, activity_type: "walking" },
    rawGpsPoints: raw,
    rawStepIntervals: [],
    userProfile: null,
  });
  assertEquals(result.filteredRouteJson.length, 2);
  assertEquals(result.segmentAudits.length, 2);
  assertEquals(result.routeMatchMetricsJson.gps_gap_count, 1);
  assert(result.distanceKm < 0.02);
});

Deno.test("scientific marker does not bypass suspicious raw audit", () => {
  const raw = Array.from({ length: 9 }, (_, i) => gpsPoint(i * 5, i * 41.67));
  const result = replayScientific(scientificResult(), raw);
  assertEquals(result.distanceKm, 0);
  const audit = result.routeMatchMetricsJson
    .client_scientific_reconciliation as Record<string, unknown>;
  assertEquals(audit.selected, false);
  assertEquals(audit.reason, "raw_audit_not_clean");
  assertEquals(result.reconstructedRouteJson?.length, 0);
});

Deno.test("incomplete raw data, mixed contributions and malformed payload do not select client", () => {
  for (
    const [claim, raw] of [
      [scientificResult(), cleanRaw.slice(0, 8)],
      [
        scientificResult({
          audit: { ...scientificResult().audit, step_distance_m: 30 },
        }),
        cleanRaw,
      ],
      [
        scientificResult({
          filtered_route: [[{ lat: 200, lng: 0 }, { lat: 201, lng: 0 }]],
        }),
        cleanRaw,
      ],
      [scientificResult({ distance_km: 42 }), cleanRaw],
      [
        scientificResult({
          filtered_route: [
            researchRoute[0].map((p) => ({ lat: p.lat + 20, lng: p.lng })),
          ],
        }),
        cleanRaw,
      ],
      [scientificResult({ duration_sec: 10 }), cleanRaw],
    ] as const
  ) {
    const result = replayScientific(claim, raw);
    const audit = result.routeMatchMetricsJson
      .client_scientific_reconciliation as Record<string, unknown>;
    assertEquals(audit.selected, false);
    assertEquals(result.reconstructedRouteJson?.length, 0);
  }
});

Deno.test("cycling never produces steps even when raw pedometer counts exist", () => {
  const result = computeCanonicalMetrics({
    workout: { ...workout, steps: 99 },
    rawGpsPoints: cleanRaw,
    rawStepIntervals: [{
      interval_start: workout.started_at,
      interval_end: workout.ended_at,
      steps_count: 99,
    }],
    userProfile: null,
  });
  assertEquals(result.steps, 0);
});

Deno.test("raw paging reads all samples and empty terminal page", async () => {
  const rows = [1, 2, 3, 4, 5, 6];
  const calls: number[] = [];
  const result = await collectRawPages((from, to) => {
    calls.push(from);
    return Promise.resolve(rows.slice(from, to + 1));
  }, 2);
  assertEquals(JSON.stringify(result), JSON.stringify(rows));
  assertEquals(JSON.stringify(calls), "[0,2,4,6]");
});

Deno.test("raw paging stops on a short page without requesting another", async () => {
  const calls: string[] = [];
  const rows = await collectRawPages((from, to) => {
    calls.push(`${from}-${to}`);
    return Promise.resolve(from === 0 ? [1, 2] : [3]);
  }, 2);
  assertEquals(JSON.stringify(rows), "[1,2,3]");
  assertEquals(JSON.stringify(calls), '["0-1","2-3"]');
});

Deno.test("raw paging propagates a failed later page without returning partial rows", async () => {
  const failure = new Error("page failed");
  let caught: unknown;
  try {
    await collectRawPages((from) =>
      from === 0 ? Promise.resolve([1, 2]) : Promise.reject(failure), 2);
  } catch (error) {
    caught = error;
  }
  assertEquals(caught, failure);
});
