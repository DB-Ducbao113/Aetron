import {
  computeCanonicalMetrics,
  incompleteRawEvidence,
} from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";

type WorkerInput = Parameters<typeof computeCanonicalMetrics>[0];
type WireRow = WorkerInput["rawGpsPoints"][number];
type WorkerTrace = {
  case: string;
  workout: WorkerInput["workout"];
  wire_requests: WireRow[][];
  deduplicated_worker_rows: WireRow[];
};
const normal = "geolocator_position_stream";
const flagged = `${normal}_recovery_future_at_receipt`;
const tracePath = Deno.env.get("AETRON_P6_TRANSPORT_TRACE");
if (!tracePath) throw new Error("Set AETRON_P6_TRANSPORT_TRACE to Dart trace");
const trace: { cases: WorkerTrace[] } = JSON.parse(
  await Deno.readTextFile(tracePath),
);
const base = Date.parse("2026-01-01T00:00:00Z");
const center = "2026-01-01T00:00:03.000Z";
const full = [[0, 6000, 6.67]];
const split = [[0, 2000, 2.22], [4000, 6000, 2.22]];
const expected = [
  {
    label: "PB-01-ordinary-first-exact",
    raw: 5,
    stored: [normal],
    conflicts: 0,
    breaks: 0,
    audits: full,
  },
  {
    label: "PB-02-flag-first-exact",
    raw: 5,
    stored: [flagged],
    conflicts: 0,
    breaks: 2,
    audits: split,
  },
  {
    label: "PB-03-flagged-distinct-position",
    raw: 6,
    stored: [normal, flagged],
    conflicts: 1,
    breaks: 2,
    audits: split,
  },
  {
    label: "PB-04-missing-distinct-upload",
    raw: 4,
    stored: [normal],
    conflicts: null,
    breaks: null,
    audits: null,
  },
];

function expect(actual: unknown, expected: unknown) {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(
      `Expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`,
    );
  }
}

expect(trace.cases.map((v) => v.case), expected.map((e) => e.label));
for (let i = 0; i < expected.length; i++) {
  const arm = expected[i];
  Deno.test(`${arm.label}: actual worker on Dart transport trace`, () => {
    const input = trace.cases[i];
    const raw = input.deduplicated_worker_rows;
    const centerWire = input.wire_requests.flat().filter((r) =>
      r.timestamp === center
    );
    const centers = raw.filter((r) => r.timestamp === center).map((r) =>
      r.device_source
    );
    expect(centerWire.length, 2);
    expect(centers, arm.stored);
    expect(raw.length, arm.raw);
    const pending = incompleteRawEvidence(input.workout, raw, []);
    const auditClaim = (input.workout.client_research_result_json as {
      audit: { raw_gps_observation_count: number; raw_gps_fix_count: number };
    }).audit;
    const info = {
      case: input.case,
      posted_observations: input.wire_requests.flat().length,
      attempted_center_tags: centerWire.map((p) => p.device_source),
      declared_observations: auditClaim.raw_gps_observation_count,
      declared_unique_raw_keys: auditClaim.raw_gps_fix_count,
      stored_rows: raw.length,
      center_tags: centers,
      incomplete_reason: pending,
    };
    if (arm.audits == null) {
      // Replay the worker precheck. Its HTTP handler returns before computing
      // or publishing final metrics when raw evidence is incomplete.
      expect(pending, "awaiting_raw_gps_upload");
      console.log(JSON.stringify(info));
      return;
    }
    expect(pending, null);
    const result = computeCanonicalMetrics({
      workout: input.workout,
      rawGpsPoints: raw,
      rawStepIntervals: [],
      userProfile: null,
    });
    const metadata = result.routeMatchMetricsJson;
    const reconciliation = metadata.client_scientific_reconciliation as Record<
      string,
      unknown
    >;
    const audited = result.segmentAudits.map((r) => [
      Date.parse(r.startedAt) - base,
      Date.parse(r.endedAt) - base,
      r.distanceM,
    ]);
    // R * latitude change along the fixture's constant longitude yields 2.22 m
    // per legal adjacent end segment and 6.67 m for the unbroken full route.
    expect(audited, arm.audits);
    expect(metadata.raw_gps_point_count, raw.length);
    expect(metadata.equal_time_conflict_count, arm.conflicts);
    expect(metadata.recovery_break_count, arm.breaks);
    expect(reconciliation.selected, true);
    expect(reconciliation.reason, "client_recording_distance_preserved");
    expect(result.distanceKm, 0.007);
    expect(result.durationSec, 8);
    expect(result.movingTimeSec, 6);
    console.log(JSON.stringify({
      ...info,
      audits: audited,
      recovery_breaks: metadata.recovery_break_count,
      equal_time_conflicts: metadata.equal_time_conflict_count,
      raw_audit_km: reconciliation.server_raw_distance_km,
      saved_client_km: result.distanceKm,
      saved_client_reason: reconciliation.reason,
    }));
  });
}
