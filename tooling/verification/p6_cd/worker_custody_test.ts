import { assert, assertEquals } from "jsr:@std/assert@1.0.19";
import { computeCanonicalMetrics } from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";
import {
  type CustodySnapshot,
  projectAuditEvidence,
} from "./provenance_projection.ts";

type Input = Parameters<typeof computeCanonicalMetrics>[0];
type Fixture = {
  case: string;
  workout: Input["workout"];
  snapshot: Exclude<CustodySnapshot, { context: "unknown" }>;
};
export const snapshotFile = Deno.env.get("AETRON_P6_CD_SQL_SNAPSHOTS");
if (!snapshotFile) throw new Error("Supply the actual SQL replay output");
const sql = JSON.parse(await Deno.readTextFile(snapshotFile));
const cases: Fixture[] = sql.cases;
export { cases };
const t0 = Date.parse("2026-01-01T00:00:00.000Z");
const split = [[0, 2000, 2.22], [4000, 6000, 2.22]];

for (const [index, test] of cases.entries()) {
  Deno.test(test.case + " persisted custody and actual worker audit", () => {
    const immutable = JSON.stringify(test.snapshot);
    const projected = projectAuditEvidence(test.snapshot, test.workout);
    if (index === 3) {
      assertEquals(projected, {
        status: "deferred",
        reason: "awaiting_exact_observation_membership",
      });
      assertEquals(test.snapshot.archive.length, 4);
      assertEquals(test.snapshot.observations.length, 5);
      return;
    }
    assert(projected.status === "ready");
    assertEquals(projected.observationCount, 6);
    assertEquals(projected.distinctRawCount, index === 2 ? 6 : 5);
    assertEquals(projected.contradictions, index === 2 ? 0 : 1);
    const center = test.snapshot.archive.filter((row) =>
      Date.parse(row.timestamp) === t0 + 3000
    );
    assertEquals(center.length, index === 2 ? 2 : 1);
    assertEquals(
      center[0].device_source?.includes("future_at_receipt"),
      index === 1,
    );
    const result = computeCanonicalMetrics({
      workout: test.workout,
      rawGpsPoints: projected.auditRows,
      rawStepIntervals: [],
      userProfile: null,
    });
    const legs = result.segmentAudits.map((leg) => [
      Date.parse(leg.startedAt) - t0,
      Date.parse(leg.endedAt) - t0,
      leg.distanceM,
    ]);
    assertEquals(legs, split);
    assertEquals(
      [result.distanceKm, result.durationSec, result.movingTimeSec],
      [0.007, 8, 6],
    );
    assertEquals(
      result.routeMatchMetricsJson.raw_gps_point_count,
      index === 2 ? 6 : 5,
    );
    assertEquals(JSON.stringify(test.snapshot), immutable);
    console.log(
      JSON.stringify({
        case: test.case,
        observations: projected.observationCount,
        raw: projected.distinctRawCount,
        conflict: projected.contradictions,
        legs,
        savedKm: result.distanceKm,
      }),
    );
  });
}

Deno.test("service-snapshot owner and workout binding and unsupported sub-ms collision", () => {
  const test = cases[0];
  assertEquals(
    projectAuditEvidence(test.snapshot, {
      ...test.workout,
      user_id: "foreign",
    }),
    {
      status: "deferred",
      reason: "custody_context_mismatch",
    },
  );
  const snapshot = structuredClone(test.snapshot);
  snapshot.archive[0].timestamp = "2026-01-01T00:00:00.001001+00:00";
  snapshot.archive[1].timestamp = "2026-01-01T00:00:00.001002+00:00";
  assertEquals(projectAuditEvidence(snapshot, test.workout), {
    status: "deferred",
    reason: "legacy_audit_clock_resolution",
  });
});
