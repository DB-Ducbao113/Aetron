import { assertEquals, assertAlmostEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { computeCanonicalMetrics } from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";
const controlsPath = Deno.env.get("AETRON_QA_NATIVE_CONTROLS_OUTPUT");
const path = controlsPath ?? Deno.env.get("AETRON_QA_NATIVE_MOTION_OUTPUT") ?? "docs/qa/pre_field_20261206/evidence/native-motion-pipeline-final.json.gz";
const bytes = await Deno.readFile(path);
const stream = new Blob([bytes]).stream();
const rows = JSON.parse(await new Response(path.endsWith(".gz") ? stream.pipeThrough(new DecompressionStream("gzip")) : stream).text());
const results: unknown[] = [];
for (const row of rows) {
  Deno.test(`native QA Record to worker ${row.id}`, () => {
    const input = row.result.worker_input;
    const saved = row.final_saved ?? row.result.persisted.at(-1);
    const metrics = computeCanonicalMetrics(input);
    assertEquals(metrics.steps, saved.steps);
    assertEquals(metrics.movingTimeSec, saved.moving_sec);
    assertEquals(metrics.routeMatchMetricsJson.adaptive_tracking, input.workout.client_research_result_json.audit.adaptive_tracking);
    assertEquals(metrics.routeMatchMetricsJson.coverage, input.workout.client_research_result_json.coverage);
    assertAlmostEquals(metrics.distanceKm, saved.distance_km, 1e-6);
    assertEquals(metrics.durationSec, saved.duration_sec);
    assertEquals(metrics.caloriesKcal, saved.calories);
    results.push({id: row.id, steps: metrics.steps, distance_km: metrics.distanceKm,
      duration_sec: metrics.durationSec, calories: metrics.caloriesKcal,
      checked_scalar_fields_match: true});
  });
}
Deno.test("native QA result receipt", () => {
  assertEquals(results.length, controlsPath ? 12 : 16);
  assertEquals(results.length, rows.length);
});
