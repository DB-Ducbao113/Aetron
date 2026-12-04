import type { computeCanonicalMetrics } from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";

type WorkerInput = Parameters<typeof computeCanonicalMetrics>[0];
type Archive = WorkerInput["rawGpsPoints"][number] & {
  id: string;
  workout_id: string;
};
type Observation = {
  event_id: string;
  workout_id: string;
  raw_id: string;
  captured_at: string;
  latitude: number;
  longitude: number;
  admission: "ordinary" | "future_at_receipt" | "unknown";
  recovery: boolean;
};

export type CustodySnapshot =
  | { context: "unknown" }
  | {
    context: "legacy" | "modern";
    workout_id: string;
    owner_id: string;
    version: number | null;
    sealed: boolean;
    archive: Archive[];
    observations: Observation[];
  };

type Projected =
  | { status: "deferred"; reason: string }
  | {
    status: "ready";
    observationCount: number;
    distinctRawCount: number;
    contradictions: number;
    auditRows: WorkerInput["rawGpsPoints"];
  };

/** Only the service-owned RPC may supply snapshot; never use claim JSON here. */
export function projectAuditEvidence(
  snapshot: CustodySnapshot,
  workout: WorkerInput["workout"],
): Projected {
  if (
    snapshot.context !== "modern" || snapshot.version !== 1 ||
    snapshot.workout_id !== workout.id || snapshot.owner_id !== workout.user_id
  ) {
    return { status: "deferred", reason: "custody_context_mismatch" };
  }
  if (!snapshot.sealed) {
    return {
      status: "deferred",
      reason: "awaiting_exact_observation_membership",
    };
  }
  const grouped = new Map<string, Observation[]>();
  for (const event of snapshot.observations) {
    if (event.admission === "unknown") {
      return {
        status: "deferred",
        reason: "unavailable_observation_provenance",
      };
    }
    const rows = grouped.get(event.raw_id) ?? [];
    rows.push(event);
    grouped.set(event.raw_id, rows);
  }

  const timesByMillisecond = new Map<number, string>();
  const auditRows = [];
  let contradictions = 0;
  for (const row of snapshot.archive) {
    const events = grouped.get(row.id);
    if (!events || row.workout_id !== workout.id) {
      return { status: "deferred", reason: "custody_projection_mismatch" };
    }
    // The existing worker decides discontinuities at JS millisecond resolution.
    // SQL custody retains sub-ms input exactly. Defer this audit when the worker
    // would collapse distinct capture instants into one grouping key.
    const parsedMs = Date.parse(row.timestamp);
    const previous = timesByMillisecond.get(parsedMs);
    if (
      !Number.isFinite(parsedMs) ||
      (previous != null && previous !== row.timestamp)
    ) {
      return { status: "deferred", reason: "legacy_audit_clock_resolution" };
    }
    timesByMillisecond.set(parsedMs, row.timestamp);
    const future = events.some((event) =>
      event.admission === "future_at_receipt"
    );
    const ordinary = events.some((event) => event.admission === "ordinary");
    const recovery = events.some((event) => event.recovery);
    if (future && ordinary) contradictions++;
    auditRows.push({
      ...row,
      device_source: "p6_review_observation" +
        (recovery ? "_recovery" : "") +
        (future ? "_future_at_receipt" : ""),
    });
  }
  return {
    status: "ready",
    observationCount: snapshot.observations.length,
    distinctRawCount: snapshot.archive.length,
    contradictions,
    auditRows,
  };
}
