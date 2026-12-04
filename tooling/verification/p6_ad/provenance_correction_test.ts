import {
  computeCanonicalMetrics,
  incompleteRawEvidence,
} from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";

type Input = Parameters<typeof computeCanonicalMetrics>[0];
type Raw = Input["rawGpsPoints"][number] & { workout_id: string };
type Capture = { id: string; owner: string; row: Raw };
type Arm = {
  case: string;
  workout: Input["workout"];
  wire_requests: Raw[][];
  deduplicated_worker_rows: Raw[];
};
const path = Deno.env.get("AETRON_P6_TRANSPORT_TRACE");
if (!path) {
  throw new Error(
    "Set AETRON_P6_TRANSPORT_TRACE to the frozen Dart bridge trace",
  );
}
const { cases }: { cases: Arm[] } = JSON.parse(await Deno.readTextFile(path));
const [ordinaryFirst, flagFirst, distinct, missing] = cases;
const ordinary = "geolocator_position_stream";
const flagged = `${ordinary}_recovery_future_at_receipt`;
const full = [[0, 6000, 6.67]];
const split = [[0, 2000, 2.22], [4000, 6000, 2.22]];
const epoch = Date.parse("2026-01-01T00:00:00Z");

function same(actual: unknown, expected: unknown) {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(
      `Expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`,
    );
  }
}

function inspect(arm: Arm, rows = arm.deduplicated_worker_rows) {
  const initial = {
    case: arm.case,
    posted: arm.wire_requests.flat().length,
    stored: rows.length,
    retained_center_tags: rows.filter((r) =>
      Date.parse(r.timestamp) === epoch + 3000
    )
      .map((r) => r.device_source),
  };
  const precheck = incompleteRawEvidence(arm.workout, rows, []);
  if (precheck != null) return { ...initial, precheck };
  const metrics = computeCanonicalMetrics({
    workout: arm.workout,
    rawGpsPoints: rows,
    rawStepIntervals: [],
    userProfile: null,
  });
  const information = metrics.routeMatchMetricsJson;
  const reconciliation = information.client_scientific_reconciliation as Record<
    string,
    unknown
  >;
  return {
    ...initial,
    precheck,
    audits: metrics.segmentAudits.map((s) => [
      Date.parse(s.startedAt) - epoch,
      Date.parse(s.endedAt) - epoch,
      s.distanceM,
    ]),
    archive_count: information.raw_gps_point_count,
    admitted_count: information.accepted_point_count,
    equal_time_conflicts: information.equal_time_conflict_count,
    recovery_breaks: information.recovery_break_count,
    future_count: information.future_at_receipt_gps_count,
    future_breaks: information.future_at_receipt_break_count,
    raw_audit_km: reconciliation.server_raw_distance_km,
    saved_client_km: metrics.distanceKm,
    elapsed_sec: metrics.durationSec,
    moving_sec: metrics.movingTimeSec,
    selection: reconciliation.reason,
  };
}

function ready(result: ReturnType<typeof inspect>) {
  if (result.precheck !== null) {
    throw new Error(`Unexpected precheck ${result.precheck}`);
  }
  return result;
}

for (
  const [arm, centerTags, legs, stored] of [
    [ordinaryFirst, [ordinary], full, 5],
    [flagFirst, [flagged], split, 5],
    [distinct, [ordinary, flagged], split, 6],
    [missing, [ordinary], null, 4],
  ] as const
) {
  Deno.test(`${arm.case} pinned integrated diagnostic`, () => {
    const result = inspect(arm);
    console.log(JSON.stringify({ group: "integrated", ...result }));
    same(result.stored, stored);
    same(result.retained_center_tags, centerTags);
    if (legs == null) {
      same(result.precheck, "awaiting_raw_gps_upload");
      return;
    }
    const complete = ready(result);
    same(complete.audits, legs);
    same(
      [complete.saved_client_km, complete.elapsed_sec, complete.moving_sec],
      [
        0.007,
        8,
        6,
      ],
    );
    same(complete.selection, "client_recording_distance_preserved");
  });
}

Deno.test("EC-P6-03 prospective RED: exact-key order cannot alter conservative audit", () => {
  const a = ready(inspect(ordinaryFirst));
  const b = ready(inspect(flagFirst));
  same([a.saved_client_km, b.saved_client_km], [0.007, 0.007]);
  same([a.audits, b.audits], [split, split]);
});

function physicalKey(row: Raw): string {
  // Fixture capture times are exactly representable in integer milliseconds.
  // Actual production identity must preserve microseconds through SQL.
  return JSON.stringify([
    row.workout_id,
    Date.parse(row.timestamp),
    row.latitude,
    row.longitude,
  ]);
}

function ownEvents(arm: Arm): Capture[] {
  return arm.wire_requests.flatMap((request, i) =>
    request.map((row, j) => ({
      id: `${arm.workout.id}/${i}/${j}`,
      owner: arm.workout.user_id,
      row,
    }))
  );
}

/** Test-only projection. This does not write archive rows or authenticate HTTP. */
function proposedAuditProjection(arm: Arm, records: Capture[]): {
  observations: number;
  rows: Raw[];
  contradictions: number;
} {
  const owned = new Map<string, Capture>();
  for (const event of records) {
    if (
      event.owner !== arm.workout.user_id ||
      event.row.workout_id !== arm.workout.id
    ) continue;
    const previous = owned.get(event.id);
    if (previous) same(previous, event);
    owned.set(event.id, event);
  }
  const groups = new Map<string, Set<string | null>>();
  for (const event of owned.values()) {
    const key = physicalKey(event.row);
    const values = groups.get(key) ?? new Set();
    values.add(event.row.device_source ?? null);
    groups.set(key, values);
  }
  let contradictions = 0;
  const rows = arm.deduplicated_worker_rows.map((row) => {
    // Match the exact persisted key, without timestamp-wide suppression.
    const sourceClaims = groups.get(physicalKey(row));
    if (!sourceClaims || !sourceClaims.has(flagged)) return row;
    if (sourceClaims.has(ordinary)) contradictions++;
    // This derived row is fed only to the existing audit calculation. It is
    // not a mutation or replacement of the first-write archived raw row.
    return { ...row, device_source: flagged };
  });
  return { rows, observations: owned.size, contradictions };
}

Deno.test("test-only v1 provenance projection is deterministic across exact retries and orders", () => {
  for (const current of [ordinaryFirst, flagFirst]) {
    const initialArchive = JSON.stringify(current.deduplicated_worker_rows);
    const events = ownEvents(current);
    const retained = proposedAuditProjection(current, [
      ...events,
      ...events.toReversed(),
    ]);
    const audited = ready(inspect(current, retained.rows));
    same(
      [retained.observations, retained.rows.length, retained.contradictions],
      [6, 5, 1],
    );
    same([audited.audits, audited.saved_client_km], [split, 0.007]);
    same(initialArchive, JSON.stringify(current.deduplicated_worker_rows));
  }
});

Deno.test("test-only projection isolates workouts/owners and preserves distinct keys and missing custody", () => {
  const events = ownEvents(ordinaryFirst);
  const rejectedTag = events.at(-1)!;
  const otherOwner = {
    ...rejectedTag,
    id: "different-owner",
    owner: "synthetic-foreign-owner",
  };
  const otherWorkout = {
    ...rejectedTag,
    id: "different-workout",
    row: { ...rejectedTag.row, workout_id: flagFirst.workout.id },
  };
  const isolated = proposedAuditProjection(ordinaryFirst, [
    ...events.slice(0, -1),
    otherOwner,
    otherWorkout,
  ]);
  same([isolated.observations, isolated.contradictions], [5, 0]);
  same(ready(inspect(ordinaryFirst, isolated.rows)).audits, full);
  const separate = proposedAuditProjection(distinct, ownEvents(distinct));
  same([separate.observations, separate.rows.length, separate.contradictions], [
    6,
    6,
    0,
  ]);
  same(ready(inspect(distinct, separate.rows)).audits, split);
  const incomplete = proposedAuditProjection(missing, ownEvents(missing));
  same([incomplete.observations, incomplete.rows.length], [5, 4]);
  same(inspect(missing, incomplete.rows).precheck, "awaiting_raw_gps_upload");
});
