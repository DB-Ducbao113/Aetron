import { computeCanonicalMetrics } from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";

type Input = Parameters<typeof computeCanonicalMetrics>[0];
type Fixture = {
  id: string;
  row: Input["workout"];
  raw: Input["rawGpsPoints"];
  basis: string;
  oracle_speed_kmh?: number;
  oracle_kcal?: number;
};

const filename = Deno.env.get("P6_MS_TRACE");
if (!filename) {
  throw new Error("Set P6_MS_TRACE to the actual Dart fixture output.");
}
const rows: Fixture[] = JSON.parse(await Deno.readTextFile(filename));
if (rows.length !== 13) {
  throw new Error(`Expected 13 Dart rows, got ${rows.length}.`);
}

function equal(actual: unknown, expected: unknown) {
  if (actual !== expected) {
    throw new Error(
      `Expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`,
    );
  }
}

const wireReadback: Record<string, unknown> = {};
for (const c of rows) {
  const result = computeCanonicalMetrics({
    workout: c.row,
    rawGpsPoints: c.raw,
    rawStepIntervals: [],
    // A later profile change is offered after the client snapshot.
    userProfile: c.basis === "legacy" ? null : { weight_kg: 60, gender: null },
  });
  const audit = result.routeMatchMetricsJson;
  wireReadback[c.id] = {
    ...c.row,
    distance_km: result.distanceKm,
    duration_sec: result.durationSec,
    moving_time_sec: result.movingTimeSec,
    avg_speed_kmh: result.avgSpeedKmh,
    calories_kcal: result.caloriesKcal,
    route_match_metrics_json: audit,
    processing_status: "client_finalized",
  };
  Deno.test(`${c.id} worker reads coverage and client weight without new quantization`, () => {
    const claim = c.row.client_research_result_json as {
      coverage?: Record<string, unknown>;
    } | null;
    const coverage = audit.coverage as Record<string, unknown> | undefined;
    if (c.basis === "legacy" || c.basis === "malformed") {
      equal(coverage, undefined);
      return;
    }
    for (
      const name of [
        "elapsed_active_ms",
        "supported_moving_ms",
        "confirmed_stationary_ms",
        "unknown_active_ms",
        "manual_paused_ms",
        "coverage_completeness",
        "moving_availability",
        "distance_time_alignment",
        "energy_basis",
        "weight_provenance",
      ]
    ) {
      equal(coverage?.[name], claim?.coverage?.[name]);
    }
    equal(audit.weight_kg_used, claim?.coverage?.weight_kg_used);
  });
  console.log(`MS ${c.id} ${
    JSON.stringify({
      distance_km: result.distanceKm,
      duration_sec: result.durationSec,
      moving_sec: result.movingTimeSec,
      avg_speed_kmh: result.avgSpeedKmh,
      calories_kcal: result.caloriesKcal,
      reconciliation: audit.client_scientific_reconciliation,
      coverage: audit.coverage,
      coverage_status: audit.client_coverage_status,
      coverage_errors: audit.client_coverage_errors,
      weight_kg_used: audit.weight_kg_used,
    })
  }`);

  Deno.test(`${c.id} canonical speed uses independently authored active support`, () => {
    if (c.basis === "malformed") {
      equal(audit.client_coverage_status, "malformed");
      return;
    }
    equal(result.avgSpeedKmh, Math.round(c.oracle_speed_kmh! * 100) / 100);
  });
  Deno.test(`${c.id} canonical energy consistency and ownership`, () => {
    if (c.basis === "malformed") {
      equal(audit.coverage, undefined);
      return;
    }
    equal(result.caloriesKcal, c.oracle_kcal);
  });
  Deno.test(`${c.id} custody preserves officially selected fixture meters`, () => {
    if (c.basis === "malformed") {
      equal(audit.client_coverage_status, "malformed");
      return;
    }
    equal(result.distanceKm, c.row.distance_km);
  });
}

const readbackPath = Deno.env.get("P6_MS_WORKER_READBACK");
if (readbackPath) {
  await Deno.writeTextFile(readbackPath, JSON.stringify(wireReadback));
}
