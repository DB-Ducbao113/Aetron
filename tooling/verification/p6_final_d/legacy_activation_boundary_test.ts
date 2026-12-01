import { assert, assertEquals } from "jsr:@std/assert@1.0.19";
import { computeCanonicalMetrics } from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";
import { computeReviewedWorkout } from "../p6_cd/modern_envelope.ts";
import type { CustodySnapshot } from "../p6_cd/provenance_projection.ts";

const sqlPath = Deno.env.get("AETRON_P6_FINAL_D_COMPAT_SQL");
const dtoPath = Deno.env.get("AETRON_D1_CURRENT_ENVELOPE");
const pbPath = Deno.env.get("AETRON_P6_CD_SQL_SNAPSHOTS");
if (!sqlPath || !dtoPath || !pbPath) {
  throw new Error(
    "Supply the compatibility SQL readback, frozen Dart envelope and PB snapshots",
  );
}
const { old, created } = JSON.parse(await Deno.readTextFile(sqlPath)) as {
  old: Exclude<CustodySnapshot, { context: "unknown" }>;
  created: Exclude<CustodySnapshot, { context: "unknown" }>;
};
const { modern, stripped } = JSON.parse(await Deno.readTextFile(dtoPath));
const { cases } = JSON.parse(await Deno.readTextFile(pbPath));
type Input = Parameters<typeof computeCanonicalMetrics>[0];

function claimFor(snapshot: typeof old, source: typeof modern) {
  // The frozen serializer artifact has equal top and nested copies. Only
  // session identity changes to bind identical claims to actual SQL fixtures.
  return { ...source, session_id: snapshot.workout_id };
}

function indoor(snapshot: typeof old, claim: unknown): Input {
  return {
    workout: {
      ...cases[0].workout,
      id: snapshot.workout_id,
      user_id: snapshot.owner_id,
      activity_type: "walking",
      mode: "indoor",
      distance_km: 0.006,
      duration_sec: 6,
      moving_time_sec: 3,
      steps: 4,
      client_research_result_json: claim,
    },
    rawGpsPoints: snapshot.archive,
    rawStepIntervals: [{
      interval_start: "2026-01-01T00:00:00Z",
      interval_end: "2026-01-01T00:00:03Z",
      steps_count: 4,
    }],
    userProfile: null,
  };
}

function assertLegacyEcho(input: Input) {
  const stock = computeCanonicalMetrics(input);
  assertEquals(stock.distanceKm, 0.006);
  assertEquals(
    stock.routeMatchMetricsJson.workout_validity_status,
    "unverified",
  );
  assertEquals(
    stock.routeMatchMetricsJson.distance_provenance,
    "client_reported_indoor_unreplayed",
  );
}

Deno.test("pre-trigger row: existing outer v1 plus structurally valid coverage is refused", () => {
  assertEquals(old.context, "legacy");
  assertEquals(old.version, null);
  assertEquals(modern.version, 1);
  assert(modern.coverage != null);
  assertEquals(modern.coverage, modern.audit.coverage);

  const source = claimFor(old, modern);
  for (
    const claim of [
      source,
      { ...source, audit: { ...stripped.audit } },
      { ...claimFor(old, stripped), audit: { ...source.audit } },
    ]
  ) {
    const record = indoor(old, claim);
    assertLegacyEcho(record);
    assertEquals(computeReviewedWorkout(record, old), {
      status: "deferred",
      reason: "modern_claim_without_modern_creation",
    });
  }
  const compatible = computeReviewedWorkout(
    indoor(old, claimFor(old, stripped)),
    old,
  );
  assert(compatible.status === "ready");
  assertEquals(compatible.metrics.distanceKm, 0.006);
});

Deno.test("post-trigger ordinary insert: genuine old-client v1 and absent payload are refused", () => {
  assertEquals(created.context, "modern");
  assertEquals(created.version, 1);
  assertEquals(created.sealed, false);
  assertEquals(created.observations, []);
  const archived = claimFor(created, stripped);
  for (const claim of [archived, null]) {
    const record = indoor(created, claim);
    assertLegacyEcho(record);
    assertEquals(computeReviewedWorkout(record, created), {
      status: "deferred",
      reason: "unsupported_modern_envelope",
    });
  }
});
