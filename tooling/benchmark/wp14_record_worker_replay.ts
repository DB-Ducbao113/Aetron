import { computeCanonicalMetrics } from "../../backend/supabase/functions/deterministic-finalize-worker/index.ts";

type Input = Parameters<typeof computeCanonicalMetrics>[0];
type Capture = { id: string; mode: string; worker_input: Input };
const [tracePath, fixturePath] = Deno.args;
if (!tracePath || !fixturePath) throw new Error("Provide trace and fixture");
const trace = JSON.parse(Deno.readTextFileSync(tracePath)) as Capture[];
const fixture = JSON.parse(Deno.readTextFileSync(fixturePath)) as {
  cases: Array<{ id: string; mode: string }>;
};
if (
  JSON.stringify(trace.map(({ id, mode }) => [id, mode])) !==
    JSON.stringify(fixture.cases.map(({ id, mode }) => [id, mode]))
) {
  throw new Error("Trace membership differs from frozen fixture");
}

const results = trace.map(({ id, mode, worker_input: input }) => {
  const canonical = computeCanonicalMetrics(input);
  const raw = computeCanonicalMetrics({
    ...input,
    workout: {
      ...input.workout,
      client_research_result_json: null,
      filtered_route_json: null,
    },
  });
  const claim = input.workout.client_research_result_json as {
    audit?: { raw_gps_fix_count?: number; distance_selection_policy?: string };
  } | null;
  return {
    id,
    mode,
    client_distance_km: input.workout.distance_km,
    client_moving_s: input.workout.moving_time_sec,
    client_steps: input.workout.steps,
    client_raw_gps: input.rawGpsPoints.length,
    client_raw_step_intervals: input.rawStepIntervals.length,
    client_policy: claim?.audit?.distance_selection_policy,
    worker_distance_km: canonical.distanceKm,
    worker_moving_s: canonical.movingTimeSec,
    worker_steps: canonical.steps,
    exact_distance: canonical.distanceKm === input.workout.distance_km,
    exact_moving_time:
      canonical.movingTimeSec === input.workout.moving_time_sec,
    exact_steps: canonical.steps === input.workout.steps,
    worker_reconciliation:
      canonical.routeMatchMetricsJson.client_scientific_reconciliation,
    worker_raw_only_distance_km: raw.distanceKm,
    worker_raw_segment_audits: raw.segmentAudits.map((segment) => ({
      meters: segment.distanceM,
      reason: segment.reason,
    })),
    worker_raw_conflicts: raw.routeMatchMetricsJson.equal_time_conflict_count,
    worker_raw_recovery_breaks: raw.routeMatchMetricsJson.recovery_break_count,
    worker_route_points: canonical.filteredRouteJson.flat().length,
  };
});
console.log(JSON.stringify(results, null, 2));
