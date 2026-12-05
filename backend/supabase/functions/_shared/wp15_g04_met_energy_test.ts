import {
  compendiumDistanceMet,
  PUBLISHED_RUNNING_SPEED_RANGE_GENERATION,
  publishedRunningMetForSpeed,
} from "./compendium_met.ts";
import { computeCanonicalMetrics } from "../deterministic-finalize-worker/index.ts";

const FIXTURE_URL = new URL(
  "../../../../test/helpers/benchmark/wp15_g04_met_energy_fixtures.json",
  import.meta.url,
);
const EXPECTED_FIXTURE_SHA256 =
  "07380519948cfea200a76726bb136a4f4ad64434ea663c3742f05da8001ebf8a";

function assert(condition: unknown, message = "Assertion failed") {
  if (!condition) throw new Error(message);
}

function assertEquals<T>(actual: T, expected: T, message?: string) {
  if (actual !== expected) {
    throw new Error(
      message ?? `Expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`,
    );
  }
}

function decodeTaggedNumeric(raw: unknown): number {
  if (typeof raw === "number") return raw;
  if (typeof raw === "string") {
    switch (raw) {
      case "__NAN__":
        return Number.NaN;
      case "__POS_INF__":
        return Number.POSITIVE_INFINITY;
      case "__NEG_INF__":
        return Number.NEGATIVE_INFINITY;
      default:
        return Number(raw);
    }
  }
  throw new Error(`Unsupported numeric token: ${String(raw)}`);
}

async function sha256Hex(bytes: Uint8Array): Promise<string> {
  const hashBuffer = await crypto.subtle.digest("SHA-256", bytes as BufferSource);
  return Array.from(new Uint8Array(hashBuffer))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

const rawBytes = await Deno.readFile(FIXTURE_URL);
const fixture = JSON.parse(new TextDecoder().decode(rawBytes));
const kmPerMile: number = fixture.km_per_mile;

Deno.test("WP-15 selects the Compendium's explicit Running ranges only", () => {
  for (const [mph, code, met] of [
    [4.0, "12028", 6.5],
    [4.2, "12028", 6.5],
    [4.3, "12029", 7.8],
    [4.8, "12029", 7.8],
    [5.0, "12030", 8.5],
    [5.2, "12030", 8.5],
    [5.5, "12045", 9.0],
    [5.8, "12045", 9.0],
    [6.0, "12050", 9.3],
    [6.3, "12050", 9.3],
    [9.3, "12115", 14.8],
    [9.6, "12115", 14.8],
  ] as const) {
    const match = publishedRunningMetForSpeed(mph * kmPerMile);
    assertEquals(match?.code, code);
    assertEquals(match?.met, met);
  }
  for (const mph of [0, 3.5, 4.25, 4.9, 5.3, 6.7, 9.7, Infinity]) {
    assertEquals(publishedRunningMetForSpeed(mph * kmPerMile), null);
  }
});

Deno.test("WP-15 G04 T15-MET-TABLE: shared fixture SHA-256 matches pinned digest", async () => {
  const digest = await sha256Hex(rawBytes);
  assertEquals(digest, EXPECTED_FIXTURE_SHA256);
});

Deno.test("WP-15 G04 T15-MET-TABLE: all 38 published rows / 35 unique 2024 Compendium codes", () => {
  const rows: Array<{
    activity: string;
    mph: number;
    expected_code: string;
    expected_met: number;
  }> = fixture.published_rows;
  assertEquals(rows.length, fixture.expected_counts.published_rows);

  const uniqueByMode: Record<string, Set<string>> = {
    walking: new Set(),
    running: new Set(),
    cycling: new Set(),
  };

  for (const row of rows) {
    const result = compendiumDistanceMet(row.activity, row.mph * kmPerMile);
    assert(result != null, `Missing MET for ${row.activity} @ ${row.mph} mph`);
    assertEquals(result!.code, row.expected_code);
    assertEquals(result!.met, row.expected_met);
    uniqueByMode[row.activity].add(result!.code);
  }

  assertEquals(uniqueByMode.walking.size, fixture.expected_counts.walking_codes);
  assertEquals(uniqueByMode.running.size, fixture.expected_counts.running_codes);
  assertEquals(uniqueByMode.cycling.size, fixture.expected_counts.cycling_codes);
  const allUnique = new Set([
    ...uniqueByMode.walking,
    ...uniqueByMode.running,
    ...uniqueByMode.cycling,
  ]);
  assertEquals(allUnique.size, fixture.expected_counts.unique_codes);
});

Deno.test("WP-15 G04 T15-MET-TABLE: exact midpoint boundaries and Cycling <= 20.0 closed bound", () => {
  const boundaries: Array<{
    activity: string;
    threshold_mph: number;
    position: string;
    mph: number;
    expected_code: string;
    expected_met: number;
  }> = fixture.midpoint_boundaries;
  assertEquals(boundaries.length, 87);

  for (const row of boundaries) {
    const result = compendiumDistanceMet(row.activity, row.mph * kmPerMile);
    assert(result != null);
    assertEquals(
      result!.code,
      row.expected_code,
      `Boundary code mismatch for ${row.activity} @ ${row.mph} mph (${row.position} of ${row.threshold_mph})`,
    );
    assertEquals(
      result!.met,
      row.expected_met,
      `Boundary MET mismatch for ${row.activity} @ ${row.mph} mph (${row.position} of ${row.threshold_mph})`,
    );
  }

  const below20 = compendiumDistanceMet("cycling", 19.999999 * kmPerMile);
  const exact20 = compendiumDistanceMet("cycling", 20.0 * kmPerMile);
  const above20 = compendiumDistanceMet("cycling", 20.000001 * kmPerMile);
  assertEquals(below20?.code, "01050");
  assertEquals(below20?.met, 12.0);
  assertEquals(exact20?.code, "01050");
  assertEquals(exact20?.met, 12.0);
  assertEquals(above20?.code, "01060");
  assertEquals(above20?.met, 16.8);
});

Deno.test("WP-15 G04 T15-MET-TABLE: extreme clamping, case variants, and tagged invalid speeds", () => {
  for (const row of fixture.extreme_clamping) {
    const result = compendiumDistanceMet(row.activity, row.mph * kmPerMile);
    assertEquals(result?.code, row.expected_code);
    assertEquals(result?.met, row.expected_met);
  }

  for (const row of fixture.case_variants) {
    const result = compendiumDistanceMet(row.activity, row.mph * kmPerMile);
    if (row.expected_code === null) {
      assertEquals(result, null);
    } else {
      assertEquals(result?.code, row.expected_code);
      assertEquals(result?.met, row.expected_met);
    }
  }

  for (const row of fixture.invalid_speeds) {
    const speedKmh = decodeTaggedNumeric(row.speed_kmh_token);
    const result = compendiumDistanceMet(row.activity, speedKmh);
    assertEquals(
      result?.code,
      row.expected_code,
      `Invalid speed ${row.speed_kmh_token} for ${row.activity}`,
    );
    assertEquals(
      result?.met,
      row.expected_met,
      `Invalid speed MET ${row.speed_kmh_token} for ${row.activity}`,
    );
  }
});

Deno.test("WP-15 G04 T15-MET-TABLE: 9,000-point monotonicity sweep matches Dart canonical SHA-256", async () => {
  const grid = fixture.monotonicity_grid;
  const lines: string[] = [];

  for (const mode of grid.modes as string[]) {
    let prevMet = 0.0;
    for (let h = grid.start_hundredths; h <= grid.end_hundredths; h++) {
      const mph = h / 100.0;
      const entry = compendiumDistanceMet(mode, mph * kmPerMile);
      assert(entry != null);
      assert(
        entry!.met >= prevMet,
        `Monotonicity inversion for ${mode} at ${mph} mph: ${entry!.met} < ${prevMet}`,
      );
      prevMet = entry!.met;
      lines.push(`${mode}:${h}:${entry!.code}:${entry!.met.toFixed(1)}`);
    }
  }

  assertEquals(lines.length, 9000);
  const digest = await sha256Hex(new TextEncoder().encode(lines.join("\n")));
  assertEquals(digest, grid.canonical_table_sha256);
});

Deno.test("WP-15 G04 T15-ENERGY-FORMULA: unrounded <= 1e-9 kcal, integer rounding parity with Dart, zero gender sensitivity", () => {
  for (const row of fixture.energy_formula_cases) {
    const weightKg = decodeTaggedNumeric(row.weight_kg);
    const distanceKm = row.distance_m > 0 ? row.distance_m / 1000.0 : 0.0;
    const activeSec: number = row.moving_sec ?? row.elapsed_sec;
    const speedKmh = activeSec > 0 ? distanceKm / (activeSec / 3600.0) : 0.0;
    const entry = compendiumDistanceMet(row.activity, speedKmh);
    assert(entry != null);
    assertEquals(entry!.code, row.expected_code, `${row.id} code mismatch`);
    assertEquals(entry!.met, row.expected_met, `${row.id} met mismatch`);

    const validEnergy = distanceKm > 0 && activeSec > 0 &&
      Number.isFinite(weightKg) && weightKg > 0;
    const unrounded = validEnergy
      ? entry!.met * weightKg * activeSec / 3600.0
      : 0.0;
    assert(
      Math.abs(unrounded - row.expected_unrounded_kcal) <= 1e-9,
      `${row.id} unrounded diff ${Math.abs(unrounded - row.expected_unrounded_kcal)}`,
    );

    // Cross-check through worker computeCanonicalMetrics (indoor branch uses exact unrounded distanceKm)
    const workerMetrics = computeCanonicalMetrics({
      workout: {
        id: "00000000-0000-0000-0000-000000000101",
        user_id: "00000000-0000-0000-0000-000000000102",
        activity_type: row.activity.toLowerCase(),
        mode: "indoor",
        started_at: "2026-12-01T00:00:00.000Z",
        ended_at: new Date(
          Date.parse("2026-12-01T00:00:00.000Z") + row.elapsed_sec * 1000,
        ).toISOString(),
        duration_sec: row.elapsed_sec,
        moving_time_sec: row.moving_sec,
        distance_km: distanceKm,
        avg_speed_kmh: null,
        calories_kcal: 0,
        steps: 0,
      },
      rawGpsPoints: [],
      rawStepIntervals: [],
      userProfile: row.valid_weight
        ? { weight_kg: weightKg, gender: row.gender }
        : { weight_kg: null, gender: row.gender },
    });

    assertEquals(
      workerMetrics.caloriesKcal,
      row.expected_rounded_kcal,
      `${row.id} worker rounded kcal mismatch`,
    );

    // Verify zero gender sensitivity in worker
    const otherGenderMetrics = computeCanonicalMetrics({
      workout: {
        id: "00000000-0000-0000-0000-000000000101",
        user_id: "00000000-0000-0000-0000-000000000102",
        activity_type: row.activity.toLowerCase(),
        mode: "indoor",
        started_at: "2026-12-01T00:00:00.000Z",
        ended_at: new Date(
          Date.parse("2026-12-01T00:00:00.000Z") + row.elapsed_sec * 1000,
        ).toISOString(),
        duration_sec: row.elapsed_sec,
        moving_time_sec: row.moving_sec,
        distance_km: distanceKm,
        avg_speed_kmh: null,
        calories_kcal: 0,
        steps: 0,
      },
      rawGpsPoints: [],
      rawStepIntervals: [],
      userProfile: row.valid_weight
        ? {
          weight_kg: weightKg,
          gender: row.gender === "male" ? "female" : "male",
        }
        : {
          weight_kg: null,
          gender: row.gender === "male" ? "female" : "male",
        },
    });
    assertEquals(
      otherGenderMetrics.caloriesKcal,
      workerMetrics.caloriesKcal,
      `${row.id} worker must have zero gender sensitivity`,
    );
  }
});

Deno.test("P6-M1 Worker: unsupported indoor energy is unavailable; matched GPS uses snapshotted weight", () => {
  const coverageBlock = {
    coverage_version: 1,
    elapsed_active_ms: 1800000,
    manual_paused_ms: 0,
    supported_moving_ms: 1800000,
    confirmed_stationary_ms: 0,
    unknown_active_ms: 0,
    coverage_completeness: "complete_positive",
    moving_availability: "complete",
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
      moving_speed: "available",
      moving_pace: "available",
      cadence: "available",
      calories: "available",
      max_speed: "unavailable",
    },
    weight_kg_used: 70.0,
    weight_provenance: "user_profile",
    energy_basis: "gross_compendium_2024_1kcal_per_kg_h",
    met_code_used: "17190",
    met_value_used: 3.8,
  };

  // Indoor walking: 2.414 km in 1800 s => 4.828 km/h = 3.0 mph => 17190 (3.8 MET)
  // At snapshotted 70 kg: 3.8 * 70 * 0.5 = 133 kcal.
  // Later profile edit to 100 kg MUST NOT silently rewrite historical kcal to 190 kcal!
  const distanceKm = 3.0 * 1.609344 * 0.5;
  const input = {
    workout: {
      id: "00000000-0000-0000-0000-000000000201",
      user_id: "00000000-0000-0000-0000-000000000202",
      activity_type: "walking",
      mode: "indoor",
      started_at: "2026-12-01T00:00:00.000Z",
      ended_at: "2026-12-01T00:30:00.000Z",
      duration_sec: 1800,
      moving_time_sec: 1800,
      distance_km: distanceKm,
      avg_speed_kmh: null,
      calories_kcal: 133,
      steps: 3200,
      client_research_result_json: {
        version: 1,
        session_id: "00000000-0000-0000-0000-000000000201",
        activity_type: "walking",
        mode: "indoor",
        distance_km: distanceKm,
        duration_sec: 1800,
        moving_time_sec: 1800,
        steps: 3200,
        calories_kcal: 133,
        lap_splits: [
          { index: 1, distanceKm: 1.0, durationSeconds: 746, paceMinPerKm: 746 / 60 },
          { index: 2, distanceKm: 1.0, durationSeconds: 746, paceMinPerKm: 746 / 60 },
          {
            index: 3,
            distanceKm: distanceKm - 2.0,
            durationSeconds: 308,
            paceMinPerKm: (308 / 60) / (distanceKm - 2.0),
          },
        ],
        coverage: coverageBlock,
        audit: {
          scientific_result_version: 1,
          distance_selection_policy: "live_accumulated_adaptive_walk_steps",
          coverage: coverageBlock,
        },
      },
    },
    rawGpsPoints: [],
    rawStepIntervals: [],
    userProfile: { weight_kg: 100.0, gender: "male" },
  };
  const result = computeCanonicalMetrics(input);

  // §5.20 keeps the archived estimate but requires a numeric sentinel for
  // unowned modern step support. This input supplies no raw step observations.
  assertEquals(result.caloriesKcal, 0);
  assertEquals(input.workout.client_research_result_json.calories_kcal, 133);
  assertEquals(result.routeMatchMetricsJson.weight_kg_used, 70.0);
  assertEquals(result.routeMatchMetricsJson.weight_provenance, "user_profile");
  const preservedCov = result.routeMatchMetricsJson.coverage as Record<string, unknown> | undefined;
  assert(preservedCov != null, "Validated client coverage block must be preserved in routeMatchMetricsJson");
  assertEquals(preservedCov!["weight_kg_used"], 70.0);
  assertEquals(preservedCov!["weight_provenance"], "user_profile");
  assertEquals(preservedCov!["energy_basis"], "unavailable");
  assertEquals((preservedCov!["metric_availability"] as Record<string, unknown>).calories, "unavailable");

  const gpsCoverage = {
    ...coverageBlock,
    moving_support_sources: ["gps_accepted_edge_ticks"],
    distance_time_alignment: "aligned_gps_edges",
    metric_availability: { ...coverageBlock.metric_availability, cadence: "unavailable" },
  };
  const startedAt = Date.parse(input.workout.started_at);
  const rawGpsPoints = Array.from({ length: 361 }, (_, i) => ({
    timestamp: new Date(startedAt + i * 5000).toISOString(),
    latitude: (i / 360) * distanceKm * 1000 / 111194.9266,
    longitude: 106,
    altitude: 10,
    speed: 1.34112,
    accuracy: 4,
    heading: 0,
    device_source: "test",
  }));
  const matched = computeCanonicalMetrics({
    ...input,
    rawGpsPoints,
    workout: {
      ...input.workout,
      mode: "outdoor",
      client_research_result_json: {
        ...input.workout.client_research_result_json,
        mode: "outdoor",
        coverage: gpsCoverage,
        audit: {
          scientific_result_version: 1,
          distance_selection_policy: "recorded_gps_distance",
          raw_gps_fix_count: rawGpsPoints.length,
          step_distance_m: 0,
          gps_live_distance_m: distanceKm * 1000,
          live_distance_km: distanceKm,
          coverage: gpsCoverage,
        },
      },
    },
  });
  assertEquals(matched.distanceKm, distanceKm);
  assertEquals(matched.caloriesKcal, 133, "Matched GPS support must retain the 70 kg snapshot, not the later 100 kg profile");
  assertEquals(matched.routeMatchMetricsJson.energy_provenance, "client_aligned_gps_support_unreplayed");

  // B6: a compatible MET row alone cannot claim an energy calculation when
  // the versioned client contract explicitly withholds energy support.
  const unavailableCoverage = {
    ...gpsCoverage,
    metric_availability: {
      ...gpsCoverage.metric_availability,
      calories: "unavailable",
    },
    energy_basis: "unavailable",
    met_code_used: null,
    met_value_used: null,
  };
  const abstained = computeCanonicalMetrics({
    ...input,
    rawGpsPoints,
    workout: {
      ...input.workout,
      mode: "outdoor",
      calories_kcal: 0,
      client_research_result_json: {
        ...input.workout.client_research_result_json,
        mode: "outdoor",
        calories_kcal: 0,
        coverage: unavailableCoverage,
        audit: {
          scientific_result_version: 1,
          distance_selection_policy: "recorded_gps_distance",
          raw_gps_fix_count: rawGpsPoints.length,
          step_distance_m: 0,
          gps_live_distance_m: distanceKm * 1000,
          live_distance_km: distanceKm,
          coverage: unavailableCoverage,
        },
      },
    },
  });
  assertEquals(abstained.distanceKm, distanceKm);
  assertEquals(abstained.caloriesKcal, 0);
  const abstainedCoverage = abstained.routeMatchMetricsJson.coverage as Record<string, unknown>;
  assertEquals(abstainedCoverage.energy_basis, "unavailable");
  assertEquals((abstainedCoverage.metric_availability as Record<string, unknown>).calories, "unavailable");
  assertEquals((abstained.routeMatchMetricsJson.client_scientific_reconciliation as Record<string, unknown>).reason, "client_recording_distance_preserved");
  assertEquals(abstained.routeMatchMetricsJson.energy_provenance, "unavailable");

  for (const [mph, expectedCode, expectedCalories] of [
    [4.5, "12029", 273],
    [4.25, null, 0],
  ] as const) {
    const distance = mph * kmPerMile * 0.5;
    const coverage = {
      ...gpsCoverage,
      source_generation: PUBLISHED_RUNNING_SPEED_RANGE_GENERATION,
      met_code_used: "12026",
      met_value_used: 3.3,
    };
    const running = computeCanonicalMetrics({
      ...input,
      rawGpsPoints: rawGpsPoints.map((point) => ({
        ...point,
        latitude: point.latitude * distance / distanceKm,
      })),
      workout: {
        ...input.workout,
        activity_type: "running",
        mode: "outdoor",
        distance_km: distance,
        client_research_result_json: {
          ...input.workout.client_research_result_json,
          activity_type: "running",
          mode: "outdoor",
          distance_km: distance,
          lap_splits: [],
          coverage,
          audit: {
            scientific_result_version: 1,
            distance_selection_policy: "recorded_gps_distance",
            raw_gps_fix_count: rawGpsPoints.length,
            step_distance_m: 0,
            gps_live_distance_m: distance * 1000,
            live_distance_km: distance,
            coverage,
          },
        },
      },
    });
    assertEquals(running.distanceKm, distance);
    assertEquals(running.caloriesKcal, expectedCalories);
    const canonical = running.routeMatchMetricsJson.coverage as Record<string, unknown>;
    assertEquals(canonical.met_code_used, expectedCode);
    assertEquals(
      canonical.source_generation,
      expectedCode == null ? null : PUBLISHED_RUNNING_SPEED_RANGE_GENERATION,
    );
  }
});

Deno.test("P6-M4 Worker: indoor branch preserves valid client indoor laps instead of wiping to []", () => {
  const result = computeCanonicalMetrics({
    workout: {
      id: "00000000-0000-0000-0000-000000000301",
      user_id: "00000000-0000-0000-0000-000000000302",
      activity_type: "walking",
      mode: "indoor",
      started_at: "2026-12-01T00:00:00.000Z",
      ended_at: "2026-12-01T00:15:00.000Z",
      duration_sec: 900,
      moving_time_sec: 900,
      distance_km: 1.35,
      avg_speed_kmh: null,
      calories_kcal: 70,
      steps: 1800,
      client_research_result_json: {
        version: 1,
        session_id: "00000000-0000-0000-0000-000000000301",
        activity_type: "walking",
        mode: "indoor",
        distance_km: 1.35,
        duration_sec: 900,
        moving_time_sec: 900,
        steps: 1800,
        calories_kcal: 70,
        lap_splits: [
          { index: 1, distanceKm: 1.0, durationSeconds: 667, paceMinPerKm: 667 / 60 },
          { index: 2, distanceKm: 0.35, durationSeconds: 233, paceMinPerKm: (233 / 60) / 0.35 },
        ],
        audit: {
          scientific_result_version: 1,
          distance_selection_policy: "live_accumulated_adaptive_walk_steps",
        },
      },
    },
    rawGpsPoints: [],
    rawStepIntervals: [],
    userProfile: { weight_kg: 70.0, gender: "male" },
  });

  assertEquals(result.lapSplits.length, 2, "Indoor branch must NOT wipe valid client laps to []");
  assertEquals(result.lapSplits[0].distanceKm, 1.0);
  assertEquals(result.lapSplits[0].durationSeconds, 667);
  assertEquals(result.lapSplits[1].distanceKm, 0.35);
  assertEquals(result.lapSplits[1].durationSeconds, 233);
  assertEquals(
    result.routeMatchMetricsJson.lap_split_policy,
    "bounded_client_indoor_elapsed_laps",
  );
});

