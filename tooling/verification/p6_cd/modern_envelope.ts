import { extractMeasurementCoverage } from "../../../backend/supabase/functions/_shared/measurement_coverage_contract.ts";
import {
  computeCanonicalMetrics,
  incompleteRawEvidence,
} from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";
import {
  type CustodySnapshot,
  projectAuditEvidence,
} from "./provenance_projection.ts";

type Input = Parameters<typeof computeCanonicalMetrics>[0];
type MetricResult = ReturnType<typeof computeCanonicalMetrics>;
type Result =
  | { status: "deferred"; reason: string }
  | { status: "ready"; metrics: MetricResult };

function record(value: unknown): Record<string, unknown> | null {
  return value !== null && typeof value === "object" && !Array.isArray(value)
    ? value as Record<string, unknown>
    : null;
}

function canonicalJson(value: unknown): unknown {
  if (Array.isArray(value)) return value.map(canonicalJson);
  const object = record(value);
  if (object === null) return value;
  return Object.fromEntries(
    Object.keys(object).sort().map((key) => [key, canonicalJson(object[key])]),
  );
}

function sameMembers(
  actual: unknown,
  expected: ReadonlyArray<{ event_id: string; raw_id: string }>,
): boolean {
  if (
    !Array.isArray(actual) || actual.length !== expected.length ||
    actual.length > 32768
  ) return false;
  const expectedById = new Map(
    expected.map((event) => [event.event_id, event.raw_id]),
  );
  for (const item of actual) {
    const pair = record(item);
    if (
      pair == null || Object.keys(pair).length !== 2 ||
      typeof pair.event_id !== "string" || typeof pair.raw_id !== "string" ||
      expectedById.get(pair.event_id) !== pair.raw_id
    ) return false;
    expectedById.delete(pair.event_id);
  }
  return expectedById.size === 0;
}

/** Inactive service-only wrapper. snapshot is fetched from the server database. */
export function computeReviewedWorkout(
  input: Input,
  snapshot: CustodySnapshot,
): Result {
  if (
    snapshot.context === "unknown" ||
    snapshot.workout_id !== input.workout.id ||
    snapshot.owner_id !== input.workout.user_id
  ) {
    return { status: "deferred", reason: "workout_context_mismatch" };
  }
  const claimValue = input.workout.client_research_result_json;
  const claim = record(claimValue);
  const audit = record(claim?.audit);
  if (snapshot.context === "legacy") {
    const coverage = extractMeasurementCoverage(claim);
    if (
      (claimValue != null && claim?.version !== 1) ||
      coverage.status !== "legacy_absent" ||
      (audit != null && Object.hasOwn(audit, "coverage"))
    ) {
      return {
        status: "deferred",
        reason: "modern_claim_without_modern_creation",
      };
    }
    const legacy = { ...input, rawGpsPoints: snapshot.archive };
    const incomplete = incompleteRawEvidence(
      legacy.workout,
      legacy.rawGpsPoints,
      legacy.rawStepIntervals,
    );
    if (incomplete) return { status: "deferred", reason: incomplete };
    return { status: "ready", metrics: computeCanonicalMetrics(legacy) };
  }

  if (claim?.version !== 2 || audit === null) {
    return { status: "deferred", reason: "unsupported_modern_envelope" };
  }
  if (
    claim.session_id !== input.workout.id ||
    claim.activity_type !== input.workout.activity_type.toLowerCase() ||
    claim.mode !== input.workout.mode || audit.scientific_result_version !== 1
  ) {
    return { status: "deferred", reason: "modern_claim_identity_mismatch" };
  }
  const coverage = extractMeasurementCoverage(claim);
  if (coverage.status !== "valid") {
    return { status: "deferred", reason: "missing_or_invalid_modern_coverage" };
  }
  if (Object.hasOwn(audit, "coverage")) {
    const nested = extractMeasurementCoverage({ coverage: audit.coverage });
    if (
      nested.status !== "valid" ||
      JSON.stringify(canonicalJson(audit.coverage)) !==
        JSON.stringify(canonicalJson(claim.coverage))
    ) {
      return { status: "deferred", reason: "conflicting_modern_coverage" };
    }
  }
  // Step-only and mixed policy changes require independent owner approval.
  if (
    audit.distance_selection_policy !== "recorded_gps_distance" &&
    audit.distance_selection_policy !== "aekf_filtered_then_preprocessed_clean"
  ) {
    return { status: "deferred", reason: "modern_distance_policy_unapproved" };
  }
  const projection = projectAuditEvidence(snapshot, input.workout);
  if (projection.status === "deferred") return projection;
  if (!sameMembers(claim.custody_members, snapshot.observations)) {
    return {
      status: "deferred",
      reason: "modern_identity_membership_mismatch",
    };
  }
  // Invoke existing recorded-GPS validation with its established vocabulary
  // after checking the durable outer envelope. Neither archive is mutated.
  const existingClaim = { ...claim, version: 1 };
  const workout = {
    ...input.workout,
    client_research_result_json: existingClaim,
  };
  const incomplete = incompleteRawEvidence(
    workout,
    projection.auditRows,
    input.rawStepIntervals,
  );
  if (incomplete) return { status: "deferred", reason: incomplete };
  const metrics = computeCanonicalMetrics({
    ...input,
    workout,
    rawGpsPoints: projection.auditRows,
  });
  const validity =
    metrics.routeMatchMetricsJson.workout_validity_status === "verified"
      ? "partial"
      : metrics.routeMatchMetricsJson.workout_validity_status;
  return {
    status: "ready",
    metrics: {
      ...metrics,
      routeMatchMetricsJson: {
        ...metrics.routeMatchMetricsJson,
        workout_validity_status: validity,
        exact_observation_count: projection.observationCount,
        distinct_raw_archive_count: projection.distinctRawCount,
        admission_provenance_conflict_count: projection.contradictions,
      },
      logSummary: { ...metrics.logSummary, workoutValidityStatus: validity },
    },
  };
}
