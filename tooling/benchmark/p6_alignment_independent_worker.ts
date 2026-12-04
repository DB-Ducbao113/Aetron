import { computeCanonicalMetrics } from "../../backend/supabase/functions/deterministic-finalize-worker/index.ts";

type WorkerInput = Parameters<typeof computeCanonicalMetrics>[0];
const [expandedLog] = Deno.args;
if (!expandedLog) throw new Error("Provide the pinned Flutter expanded log");
const prefix = "Shell: P6_ALIGNMENT ";
const rows = Deno.readTextFileSync(expandedLog).split("\n")
  .filter((line) => line.startsWith(prefix))
  .map((line) =>
    JSON.parse(line.slice(prefix.length)) as {
      id: string;
      coverage: unknown;
      worker_input: WorkerInput;
    }
  );
const expected = [
  "outside_tick",
  "stale_speed",
  "gps_control",
  "delayed_partial_oak",
  "complete_oak_unmatched",
  "wall_epochs",
  "mixed_handoff",
  "no_snapshot_gps",
  "no_snapshot_step",
];
if (JSON.stringify(rows.map((row) => row.id)) !== JSON.stringify(expected)) {
  throw new Error("Expected exactly nine pinned fixture outcomes in order");
}
const normalize = (value: unknown): string =>
  JSON.stringify(
    value,
    (_, node: unknown) =>
      node != null && typeof node === "object" && !Array.isArray(node)
        ? Object.fromEntries(
          Object.entries(node).sort(([a], [b]) => a.localeCompare(b)),
        )
        : node,
  );
for (const fixture of rows) {
  const input = fixture.worker_input;
  const result = computeCanonicalMetrics(input);
  const audit = result.routeMatchMetricsJson;
  const derivedCoverage = audit.coverage;
  console.log(JSON.stringify({
    id: fixture.id,
    raw_gps_rows: input.rawGpsPoints.length,
    raw_step_interval_rows: input.rawStepIntervals.length,
    saw_same_coverage:
      normalize(derivedCoverage) === normalize(fixture.coverage),
    canonical_distance_km: result.distanceKm,
    canonical_steps: result.steps,
    canonical_moving_sec: result.movingTimeSec,
    canonical_calories_kcal: result.caloriesKcal,
    reconciliation: audit.client_scientific_reconciliation ?? null,
  }));
}
