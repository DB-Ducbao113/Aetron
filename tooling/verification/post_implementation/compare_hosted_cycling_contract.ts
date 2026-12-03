import * as selected from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";

type Worker = Pick<
  typeof selected,
  "computeCanonicalMetrics" | "incompleteRawEvidence"
>;
type WorkerInput = Parameters<Worker["computeCanonicalMetrics"]>[0];
type Workout = WorkerInput["workout"];
type RecordedMetrics =
  & Pick<
    Workout,
    | "distance_km"
    | "duration_sec"
    | "moving_time_sec"
    | "steps"
    | "avg_speed_kmh"
    | "calories_kcal"
    | "lap_splits"
  >
  & { filtered_route: Workout["filtered_route_json"] };

const [downloadedEntrypoint] = Deno.args;
if (!downloadedEntrypoint) {
  throw new Error("Pass the absolute path of the downloaded worker index.ts");
}
const deployed: Worker = await import(downloadedEntrypoint);
const input: WorkerInput = JSON.parse(
  await new Response(Deno.stdin.readable).text(),
);
const persisted = input.workout;
const claim = persisted.client_research_result_json as RecordedMetrics;
// Use the retained client archive to reconstruct the pre-finalization metrics.
const reconstructed = {
  ...persisted,
  distance_km: claim.distance_km,
  duration_sec: claim.duration_sec,
  moving_time_sec: claim.moving_time_sec,
  steps: claim.steps,
  avg_speed_kmh: claim.avg_speed_kmh,
  calories_kcal: claim.calories_kcal,
  filtered_route_json: claim.filtered_route,
  lap_splits: claim.lap_splits,
};

const comparisons = [];
for (
  const [basis, workout] of [
    ["persisted_after_finalization", persisted],
    ["reconstructed_before_finalization", reconstructed],
  ] as const
) {
  const { rawGpsPoints, rawStepIntervals } = input;
  for (
    const [name, worker] of [
      ["downloaded", deployed],
      ["selected", selected],
    ] as const
  ) {
    const pending = worker.incompleteRawEvidence(
      workout,
      rawGpsPoints,
      rawStepIntervals,
    );
    const metrics = pending == null
      ? worker.computeCanonicalMetrics({
        ...input,
        workout,
        clientFilteredRoute: workout.filtered_route_json,
      })
      : null;
    const audit = metrics?.routeMatchMetricsJson
      .client_scientific_reconciliation as
        | { reason: string; selected: boolean }
        | undefined;
    comparisons.push({
      worker: name,
      basis,
      pending,
      distance_km: metrics?.distanceKm ?? null,
      reason: audit?.reason ?? null,
      selected: audit?.selected ?? null,
      validity: metrics?.routeMatchMetricsJson.workout_validity_status ?? null,
    });
  }
}
console.log(JSON.stringify(comparisons, null, 2));
