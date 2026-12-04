import { assert, assertEquals } from "jsr:@std/assert@1.0.19";
import { computeCanonicalMetrics } from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";
import { computeReviewedWorkout } from "./modern_envelope.ts";
import type { CustodySnapshot } from "./provenance_projection.ts";

const sqlPath = Deno.env.get("AETRON_P6_CD_SQL_SNAPSHOTS");
const dtoPath = Deno.env.get("AETRON_D1_CURRENT_ENVELOPE");
if (!sqlPath || !dtoPath) {
  throw new Error("Supply SQL snapshots and Dart D1 serializer fixture");
}
const { cases, legacy } = JSON.parse(await Deno.readTextFile(sqlPath));
const { modern, stripped } = JSON.parse(await Deno.readTextFile(dtoPath));
type Input = Parameters<typeof computeCanonicalMetrics>[0];
const test = cases[0] as {
  workout: Input["workout"];
  snapshot: Exclude<CustodySnapshot, { context: "unknown" }>;
};

function input(claim: unknown): Input {
  return {
    workout: { ...test.workout, client_research_result_json: claim },
    rawGpsPoints: [],
    rawStepIntervals: [],
    userProfile: null,
  };
}

function reviewedClaim() {
  const original = test.workout.client_research_result_json as Record<
    string,
    unknown
  >;
  const coverage = {
    ...modern.coverage,
    elapsed_active_ms: 8000,
    supported_moving_ms: 6000,
    unknown_active_ms: 2000,
    moving_support_sources: ["gps_accepted_edge_ticks"],
    distance_time_alignment: "aligned_gps_edges",
  };
  const audit = { ...original.audit as Record<string, unknown> };
  delete audit.coverage;
  return {
    ...original,
    version: 2,
    audit,
    coverage,
    custody_members: test.snapshot.observations.map(({ event_id, raw_id }) => ({
      event_id,
      raw_id,
    })),
  };
}

Deno.test("modern claim stripped, null, v1 downgrade, unknown version or forged legacy marker never echoes", () => {
  for (
    const claim of [
      null,
      stripped,
      { ...stripped, version: 2 },
      { ...stripped, version: 99 },
      {
        ...stripped,
        version: 2,
        context: "legacy",
        custody: { context: "legacy" },
      },
      { ...reviewedClaim(), coverage: null },
      { ...reviewedClaim(), coverage: [] },
    ]
  ) {
    const result = computeReviewedWorkout(input(claim), test.snapshot);
    assert(result.status === "deferred");
    assert(
      [
        "unsupported_modern_envelope",
        "missing_or_invalid_modern_coverage",
        "modern_claim_identity_mismatch",
      ]
        .includes(result.reason),
    );
  }
});

Deno.test("coverage has one authority or exact equivalent copies", () => {
  const claim = reviewedClaim();
  const altered = { ...claim.coverage, source_generation: "different" };
  for (const copy of [null, altered]) {
    const invalid = { ...claim, audit: { ...claim.audit, coverage: copy } };
    assertEquals(computeReviewedWorkout(input(invalid), test.snapshot), {
      status: "deferred",
      reason: "conflicting_modern_coverage",
    });
  }
  for (
    const envelope of [
      claim,
      {
        ...claim,
        audit: { ...claim.audit, coverage: structuredClone(claim.coverage) },
      },
    ]
  ) {
    const result = computeReviewedWorkout(input(envelope), test.snapshot);
    assert(result.status === "ready");
    assertEquals(result.metrics.distanceKm, 0.007);
    assertEquals(
      result.metrics.routeMatchMetricsJson.exact_observation_count,
      6,
    );
    assert(
      result.metrics.routeMatchMetricsJson.workout_validity_status !==
        "verified",
    );
  }
});

Deno.test("server-certified legacy v1 and absent echo survive; claimed modern or foreign context cannot choose legacy", () => {
  const legacyWorkout: Input["workout"] = {
    ...test.workout,
    id: legacy.workout_id,
    mode: "indoor",
    distance_km: 0.006,
    client_research_result_json: null,
  };
  const baseline = { ...input(null), workout: legacyWorkout };
  const legacyResult = computeReviewedWorkout(baseline, legacy);
  assert(legacyResult.status === "ready");
  assertEquals(legacyResult.metrics.distanceKm, 0.006);
  assertEquals(
    legacyResult.metrics.routeMatchMetricsJson.workout_validity_status,
    "unverified",
  );
  const forged = {
    ...baseline,
    workout: {
      ...legacyWorkout,
      client_research_result_json: { ...modern, version: 2 },
    },
  };
  assertEquals(computeReviewedWorkout(forged, legacy), {
    status: "deferred",
    reason: "modern_claim_without_modern_creation",
  });
  assertEquals(computeReviewedWorkout(input(stripped), legacy), {
    status: "deferred",
    reason: "workout_context_mismatch",
  });
});

Deno.test("unknown workout, missing custody and step-only policy remain deferred", () => {
  const claim = reviewedClaim();
  assertEquals(computeReviewedWorkout(input(claim), { context: "unknown" }), {
    status: "deferred",
    reason: "workout_context_mismatch",
  });
  assertEquals(
    computeReviewedWorkout(input(claim), { ...test.snapshot, sealed: false }),
    {
      status: "deferred",
      reason: "awaiting_exact_observation_membership",
    },
  );
  for (
    const policy of [
      "live_step_distance_only",
      "segmented_gps_plus_step_distance",
    ]
  ) {
    const steps = {
      ...claim,
      audit: { ...claim.audit, distance_selection_policy: policy },
    };
    assertEquals(computeReviewedWorkout(input(steps), test.snapshot), {
      status: "deferred",
      reason: "modern_distance_policy_unapproved",
    });
  }
});

Deno.test("complete SQL seal does not authorize a same-size forged claim membership", () => {
  const claim = reviewedClaim();
  claim.custody_members[0].event_id = "70000000-0000-4000-8000-000000000099";
  assertEquals(computeReviewedWorkout(input(claim), test.snapshot), {
    status: "deferred",
    reason: "modern_identity_membership_mismatch",
  });
});
