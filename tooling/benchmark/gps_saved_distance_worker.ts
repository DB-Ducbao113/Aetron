import { computeCanonicalMetrics } from "../../backend/supabase/functions/deterministic-finalize-worker/index.ts";

type MetricsInput = Parameters<typeof computeCanonicalMetrics>[0];
type PositionStats = { n: number; rmse_m: number; mae_m: number };
type Replay = {
  activity: string;
  reference_roles: string[];
  skipped_sessions: string[];
  sessions: {
    session: string;
    reference_epochs: number;
    common_position_epochs: number;
    reference_distance_m: number;
    live_gps_distance_m: number;
    local_saved_distance_m: number;
    p03_inserted_points: number;
    position_errors: Record<string, PositionStats>;
    sampled_position_path_distance_error_pct?: Record<string, number>;
    route_length_m: { raw: number; fixed_alpha: number };
    worker_input: MetricsInput;
  }[];
};

const path = Deno.args[0];
if (!path) {
  throw new Error("Pass the JSON from gps_saved_distance_replay_test.");
}
const { activity, reference_roles, sessions, skipped_sessions } = JSON.parse(
  Deno.readTextFileSync(path),
) as Replay;
const results = sessions.map(({ worker_input, ...session }) => {
  const worker = computeCanonicalMetrics(worker_input);
  const reconciliation = worker.routeMatchMetricsJson
    .client_scientific_reconciliation as {
      selected?: boolean;
      reason?: string;
      server_raw_distance_km?: number;
    } | undefined;
  const distances = {
    raw: session.route_length_m.raw,
    fixed_alpha: session.route_length_m.fixed_alpha,
    live: session.live_gps_distance_m,
    local_saved: session.local_saved_distance_m,
    worker_final: worker.distanceKm * 1000,
  };
  const errors = Object.entries(distances).map(([name, distance]) => [
    name,
    100 * Math.abs(distance - session.reference_distance_m) /
    session.reference_distance_m,
  ]);
  return {
    ...session,
    distance_m: distances,
    distance_error_pct: Object.fromEntries(errors) as Record<
      keyof typeof distances,
      number
    >,
    worker_raw_audit_m: reconciliation?.server_raw_distance_km == null
      ? null
      : reconciliation.server_raw_distance_km * 1000,
    worker_selected_client: reconciliation?.selected ?? false,
    worker_reason: reconciliation?.reason,
    worker_nonvalid_segment_reasons: worker.segmentAudits
      .filter((segment) => segment.status !== "valid")
      .map((segment) => segment.reason),
  };
});

const mean = (values: number[]) =>
  values.reduce((sum, value) => sum + value, 0) / values.length;
const positionModels = Object.keys(results[0].position_errors);
const positionSum = (model: string, score: (s: PositionStats) => number) =>
  results.reduce((sum, r) => sum + score(r.position_errors[model]), 0);
const aggregatePosition = Object.fromEntries(
  positionModels.map((model) => {
    const epochs = positionSum(model, (s) => s.n);
    return [model, {
      epochs,
      rmse_m: Math.sqrt(
        positionSum(model, (s) => s.n * s.rmse_m ** 2) / epochs,
      ),
      mae_m: positionSum(model, (s) => s.n * s.mae_m) / epochs,
    }];
  }),
);
const aggregateDistance = Object.fromEntries(
  Object.keys(results[0].distance_error_pct).map((model) => [
    model,
    mean(
      results.map((r) =>
        r.distance_error_pct[model as keyof typeof r.distance_error_pct]
      ),
    ),
  ]),
);
const sampledPathErrors = results[0].sampled_position_path_distance_error_pct;
const aggregateSampledPath = sampledPathErrors && Object.fromEntries(
  positionModels.map((model) => [
    model,
    mean(
      results.map((r) => r.sampled_position_path_distance_error_pct![model]),
    ),
  ]),
);
console.log(JSON.stringify(
  {
    activity,
    reference_roles,
    session_count: results.length,
    skipped_sessions,
    worker_selected_client_count: results.filter((r) =>
      r.worker_selected_client
    ).length,
    pooled_position_error: aggregatePosition,
    mean_sampled_position_path_distance_error_pct: aggregateSampledPath,
    mean_session_distance_error_pct: aggregateDistance,
    sessions: results,
  },
  null,
  2,
));
