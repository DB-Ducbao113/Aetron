import { utcMicroseconds } from "./eligibility_evidence_alignment.ts";

type CheckpointWorkout = { client_research_result_json?: unknown };
type GpsIdentity = { timestamp: string; latitude: number; longitude: number };
type StepIdentity = {
  interval_start: string;
  interval_end: string;
  steps_count: number;
  device_source?: string | null;
};
const objectRecord = (value: unknown): Record<string, unknown> | null =>
  value !== null && typeof value === "object" && !Array.isArray(value)
    ? value as Record<string, unknown>
    : null;

type CheckpointEvidence = { gps: unknown[][]; steps: unknown[][] };

export function checkpointEvidence(
  workout: CheckpointWorkout,
): CheckpointEvidence | null {
  const claim = objectRecord(workout.client_research_result_json);
  const audit = objectRecord(claim?.audit);
  if (
    audit?.recording_recovered !== true || audit.checkpoint_evidence == null
  ) return null;
  const boundary = objectRecord(audit.checkpoint_evidence);
  const gps = boundary?.gps;
  const steps = boundary?.steps;
  const finite = (n: unknown) => typeof n === "number" && Number.isFinite(n);
  const micros = (n: unknown) =>
    typeof n === "number" && Number.isSafeInteger(n);
  if (
    boundary?.version !== 1 || !Array.isArray(gps) || !Array.isArray(steps) ||
    gps.some((p) =>
      !Array.isArray(p) || p.length !== 3 || !micros(p[0]) || !finite(p[1]) ||
      !finite(p[2])
    ) ||
    steps.some((p) =>
      !Array.isArray(p) || p.length !== 4 || !micros(p[0]) || !micros(p[1]) ||
      !Number.isSafeInteger(p[2]) || p[2] < 0 ||
      (p[3] !== null && typeof p[3] !== "string")
    )
  ) {
    throw new Error("Invalid checkpoint evidence boundary");
  }
  return { gps, steps };
}

// Scope every finalization stage to the captured identities; archive rows remain untouched.
export function scopeCheckpointEvidence<
  G extends GpsIdentity,
  S extends StepIdentity,
>(workout: CheckpointWorkout, gps: G[], steps: S[]) {
  const boundary = checkpointEvidence(workout);
  if (!boundary) return { rawGpsPoints: gps, rawStepIntervals: steps };
  const gpsKeys = new Set(boundary.gps.map((p) => JSON.stringify(p)));
  const stepKeys = new Set(boundary.steps.map((p) => JSON.stringify(p)));
  return {
    rawGpsPoints: gps.filter((p) =>
      gpsKeys.has(JSON.stringify([
        utcMicroseconds(p.timestamp),
        p.latitude,
        p.longitude,
      ]))
    ),
    rawStepIntervals: steps.filter((p) =>
      stepKeys.has(JSON.stringify([
        utcMicroseconds(p.interval_start),
        utcMicroseconds(p.interval_end),
        p.steps_count,
        p.device_source ?? null,
      ]))
    ),
  };
}
