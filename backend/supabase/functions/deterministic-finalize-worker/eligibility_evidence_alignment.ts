// Eligibility-only comparison. Neither the client ledger nor the worker's
// scientific distance is changed here. A matching total is not enough.
type Row = Record<string, unknown>;
const row = (v: unknown): Row | null =>
  v !== null && typeof v === "object" && !Array.isArray(v) ? v as Row : null;
const integer = (v: unknown): v is number =>
  typeof v === "number" && Number.isSafeInteger(v) && v >= 0;
const positive = (v: unknown): v is number =>
  typeof v === "number" && Number.isFinite(v) && v > 0;

// PostgreSQL timestamps preserve microseconds. Do not join on Date.parse alone.
export function utcMicroseconds(value: unknown): number | null {
  if (typeof value !== "string") return null;
  const match =
    /^(\d{4}-\d\d-\d\d[T ]\d\d:\d\d:\d\d)(?:\.(\d{1,6}))?(Z|[+-]\d\d:\d\d)$/
      .exec(value);
  if (!match) return null;
  const us = Date.parse(value) * 1000 +
    Number((match[2] ?? "").padEnd(6, "0").slice(3));
  return Number.isSafeInteger(us) ? us : null;
}

export type EvidenceEdge = {
  startUs: number;
  endUs: number;
  distanceM: number;
};
export type TimeSpan = { startUs: number; endUs: number };
export type ReplayEvidence = {
  // Null means ambiguous/missing endpoint provenance or inadmissible GPS.
  edges: EvidenceEdge[] | null;
  // Stationarity is an independent diagnostic; it never extends distance or
  // grants duration credit. Missing stationary evidence remains unknown.
  stationarySpans?: TimeSpan[];
};

export function covers(spans: TimeSpan[], start: number, end: number): boolean {
  // Input spans must be sorted and merged.
  let lo = 0, hi = spans.length;
  while (lo < hi) {
    const mid = (lo + hi) >>> 1;
    if (spans[mid].startUs <= start) lo = mid + 1;
    else hi = mid;
  }
  return lo > 0 && spans[lo - 1].endUs >= end;
}

export function mergeSpans(spans: TimeSpan[]): TimeSpan[] {
  const merged: TimeSpan[] = [];
  for (const span of spans) {
    const previous = merged.at(-1);
    if (previous && previous.endUs === span.startUs) {
      previous.endUs = span.endUs;
    } else merged.push({ ...span });
  }
  return merged;
}

export function alignRecordedDistance(input: {
  snapshot: unknown;
  recordedDistanceKm: number;
  sessionStartUs: number;
  sessionEndUs: number;
  replay: ReplayEvidence | undefined;
  stepSpans: TimeSpan[];
}) {
  const snapshot = row(input.snapshot);
  const archive = row(snapshot?.eligibility_gps_edges);
  const evidence: Row = {
    recorded_distance_m: input.recordedDistanceKm * 1000,
    independently_replayed_distance_m: input.replay?.edges?.reduce(
      (sum, edge) => sum + edge.distanceM,
      0,
    ) ?? null,
    independently_aligned_distance_m: 0,
    independently_supported_moving_us: 0,
    independently_observed_stationary_us: null,
    independently_unclassified_wall_us: null,
    unsupported_recorded_distance_m: null,
  };
  const fail = (reason: string) => ({ ok: false as const, reason, evidence });
  if (
    !snapshot || !archive || archive.version !== 1 ||
    archive.complete !== true || !Array.isArray(archive.edges) ||
    archive.edges.length === 0 || archive.edges.length > 100000 ||
    !Array.isArray(snapshot.intervals)
  ) {
    return fail("accepted_edge_archive_unavailable");
  }
  const replay = input.replay?.edges;
  if (!replay?.length) return fail("independent_gps_edge_evidence_unavailable");
  // The adaptive snapshot has already passed the canonical custody validator
  // in the worker. Recheck the positive source totals independently here.
  const intervals = snapshot.intervals.map(row);
  let previousIntervalEnd = 0;
  if (
    intervals.some((i) =>
      !i || !integer(i.start_us) ||
      !integer(i.end_us) || !integer(i.epoch) || typeof i.meters !== "number" ||
      !Number.isFinite(i.meters) || i.meters < 0 ||
      (i.meters > 0 && i.source !== "gps")
    )
  ) {
    return fail("non_gps_or_unreplayable_distance_source");
  }
  for (const interval of intervals) {
    const start = Number(interval!.start_us), end = Number(interval!.end_us);
    if (
      start < previousIntervalEnd || end <= start ||
      end > input.sessionEndUs - input.sessionStartUs
    ) {
      return fail("accepted_edge_owned_interval_invalid");
    }
    previousIntervalEnd = end;
  }
  const replayByKey = new Map<string, EvidenceEdge>();
  for (const edge of replay) {
    const key = `${edge.startUs}:${edge.endUs}`;
    if (
      !positive(edge.distanceM) || !integer(edge.startUs) ||
      !integer(edge.endUs) || edge.endUs <= edge.startUs ||
      replayByKey.has(key)
    ) return fail("independent_gps_edge_identity_ambiguous");
    // A startup lock may predate Start. Context legs cannot back an archived
    // session edge, and must not invalidate all subsequent in-session fixes.
    if (
      edge.startUs < input.sessionStartUs || edge.endUs > input.sessionEndUs
    ) continue;
    replayByKey.set(key, edge);
  }
  let cursor = 0, totalClientM = 0, supportedM = 0, supportedUs = 0;
  let absoluteErrorM = 0,
    intervalIndex = 0,
    allMatched = true,
    matchedClientM = 0;
  let positiveDeficitM = 0;
  let edgeDiscrepancy = false;
  const intervalTotals = new Map<number, number>();
  const matchedSpans: TimeSpan[] = [];
  for (const value of archive.edges) {
    const edge = row(value);
    if (
      !edge || !integer(edge.start_us) || !integer(edge.end_us) ||
      !integer(edge.epoch) || !positive(edge.meters) ||
      edge.supported !== true || edge.start_us < cursor ||
      edge.end_us <= edge.start_us ||
      edge.end_us > input.sessionEndUs - input.sessionStartUs
    ) {
      return fail("accepted_edge_archive_invalid");
    }
    cursor = edge.end_us;
    while (
      intervalIndex < intervals.length &&
      Number(intervals[intervalIndex]!.end_us) <= edge.start_us
    ) intervalIndex++;
    const interval = intervals[intervalIndex];
    if (
      !interval || interval.source !== "gps" || interval.epoch !== edge.epoch ||
      Number(interval.start_us) > edge.start_us ||
      Number(interval.end_us) < edge.end_us
    ) {
      return fail("accepted_edge_outside_owned_interval");
    }
    intervalTotals.set(
      intervalIndex,
      (intervalTotals.get(intervalIndex) ?? 0) + edge.meters,
    );
    totalClientM += edge.meters;
    const startUs = input.sessionStartUs + edge.start_us;
    const endUs = input.sessionStartUs + edge.end_us;
    const key = `${startUs}:${endUs}`;
    const independent = replayByKey.get(key);
    if (!independent || !covers(input.stepSpans, startUs, endUs)) {
      allMatched = false;
      continue;
    }
    replayByKey.delete(key);
    // Use the existing distance-convention tolerance on the SAME interval
    // and on the total absolute discrepancy. A large error on one edge
    // cannot hide inside a long workout, nor cancel an opposite error.
    const errorM = Math.abs(edge.meters - independent.distanceM);
    if (errorM > 1 + independent.distanceM * 0.01) edgeDiscrepancy = true;
    absoluteErrorM += errorM;
    positiveDeficitM += Math.max(0, edge.meters - independent.distanceM);
    supportedM += independent.distanceM;
    matchedClientM += edge.meters;
    supportedUs += endUs - startUs;
    matchedSpans.push({ startUs, endUs });
  }
  // Same floating-addition convention as adaptive_canonical_contract.ts.
  const numericalMatch = (a: number, b: number) =>
    Math.abs(a - b) <= 1e-10 * Math.max(1, Math.abs(b));
  for (let index = 0; index < intervals.length; index++) {
    if (
      !numericalMatch(
        intervalTotals.get(index) ?? 0,
        Number(intervals[index]!.meters),
      )
    ) {
      return fail("accepted_edge_ledger_sum_mismatch");
    }
  }
  if (!numericalMatch(totalClientM, input.recordedDistanceKm * 1000)) {
    return fail("accepted_edge_recorded_distance_mismatch");
  }
  evidence.independently_aligned_distance_m = supportedM;
  evidence.independently_supported_moving_us = supportedUs;
  const stationaryUs = input.replay?.stationarySpans?.reduce((sum, span) => {
    // The worker supplies disjoint stationary raw legs; clamp only the
    // diagnostic to the session window, not distance or credit.
    return sum + Math.max(
      0,
      Math.min(span.endUs, input.sessionEndUs) -
        Math.max(span.startUs, input.sessionStartUs),
    );
  }, 0);
  evidence.independently_observed_stationary_us = stationaryUs ?? null;
  evidence.independently_unclassified_wall_us = input.sessionEndUs -
    input.sessionStartUs - supportedUs -
    (stationaryUs ?? 0);
  evidence.absolute_aligned_distance_error_m = absoluteErrorM;
  evidence.distance_engineering_tolerance_m = 1 + supportedM * 0.01;
  // This is a diagnostic difference, NOT a partial-credit quantity.
  evidence.unsupported_recorded_distance_m = allMatched && !edgeDiscrepancy &&
      absoluteErrorM <= 1 + supportedM * 0.01
    ? 0
    : Math.max(0, totalClientM - matchedClientM) + positiveDeficitM;
  // Independent replay may retain legs excluded by the live ledger (startup,
  // pause or source handover). They add no distance or time credit.
  evidence.uncredited_replayed_edge_count = replayByKey.size;
  if (!allMatched) {
    return fail("recorded_gps_edges_not_fully_aligned");
  }
  if (edgeDiscrepancy || absoluteErrorM > 1 + supportedM * 0.01) {
    return fail("aligned_gps_distance_discrepancy");
  }
  return { ok: true as const, evidence, matchedSpans, supportedUs };
}
