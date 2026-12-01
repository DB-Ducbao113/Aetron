import { computeCanonicalMetrics } from "../../backend/supabase/functions/deterministic-finalize-worker/index.ts";

type WorkerInput = Parameters<typeof computeCanonicalMetrics>[0];
type Baseline = { id: string; worker_input: WorkerInput };
const path = Deno.args[0];
if (!path) throw new Error("Pass the frozen Record replay output");
const records = JSON.parse(Deno.readTextFileSync(path)) as Baseline[];
const expected = [
  "W05-conflict-A-B",
  "W05-conflict-B-A",
  "W05-pause-resume-anchor",
];
if (JSON.stringify(records.map((row) => row.id)) !== JSON.stringify(expected)) {
  throw new Error("Unexpected following-leg or pause/resume case membership");
}
const results = records.map(({ id, worker_input: input }) => {
  const worker = computeCanonicalMetrics(input);
  const raw = computeCanonicalMetrics({
    ...input,
    workout: {
      ...input.workout,
      client_research_result_json: null,
      filtered_route_json: null,
    },
  });
  return {
    id,
    client_distance_km: input.workout.distance_km,
    worker_distance_km: worker.distanceKm,
    exact_client_distance: worker.distanceKm === input.workout.distance_km,
    raw_only_distance_km: raw.distanceKm,
    raw_only_route: raw.filteredRouteJson,
    raw_only_segment_audits: raw.segmentAudits,
    client_route: input.workout.filtered_route_json,
    raw_points: input.rawGpsPoints.length,
    audit: worker.routeMatchMetricsJson.client_scientific_reconciliation,
    raw_audit: raw.routeMatchMetricsJson,
  };
});
console.log(JSON.stringify(results, null, 2));
