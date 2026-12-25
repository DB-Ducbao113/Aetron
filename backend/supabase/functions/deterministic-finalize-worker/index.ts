// @deno-types="https://esm.sh/@supabase/supabase-js@2.105.1"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.105.1";
import { authorizedWorkoutDispatcher } from "../_shared/workout_dispatch_auth.ts";

import { compendiumDistanceMet } from "../_shared/compendium_met.ts";
import {
  extractMeasurementCoverage,
  type MeasurementCoverage,
  type MeasurementCoverageResolution,
} from "../_shared/measurement_coverage_contract.ts";
import { MAX_WORKOUT_CALORIES_KCAL } from "../_shared/security.ts";
import { validateAdaptiveCanonical } from "./adaptive_canonical_contract.ts";
import { AdaptiveCanonicalInvalid } from "./adaptive_canonical_invalid.ts";
import { assessAchievementEligibility } from "./achievement_eligibility_policy.ts";
import { type ReplayEvidence, utcMicroseconds } from "./eligibility_evidence_alignment.ts";
import { GPS_LEDGER_ALGORITHM, replayGpsEligibilityModes } from "./gnss_eligibility_replay.ts";
import { collectRawPages } from "./raw_pages.ts";
import { checkpointEvidence, scopeCheckpointEvidence } from "./checkpoint_evidence.ts";
export { scopeCheckpointEvidence } from "./checkpoint_evidence.ts";
export { collectRawPages } from "./raw_pages.ts";

type WorkoutRow = {
  id: string;
  user_id: string;
  activity_type: string;
  mode: string;
  started_at: string;
  ended_at: string | null;
  duration_sec: number | null;
  moving_time_sec: number | null;
  distance_km: number | null;
  avg_speed_kmh: number | null;
  calories_kcal: number | null;
  steps: number | null;
  // jsonb column written by the client's live route snapshot; used as a
  // fallback route when the worker has no raw GPS points to reprocess.
  filtered_route_json?: unknown;
  client_research_result_json?: unknown;
  lap_splits?: unknown;
};

// Revision is a database/worker publication contract, not a numerical input
// to the pure canonical-metric computation used by historical test fixtures.
type FinalizationWorkoutRow = WorkoutRow & { achievement_raw_revision: number };

type ProcessingJobRow = {
  id: string;
  workout_id: string;
  attempt_count: number | null;
  dispatch_nonce: string;
};

type RawGpsPoint = {
  id?: number;
  timestamp: string;
  latitude: number;
  longitude: number;
  altitude: number | null;
  speed: number | null;
  accuracy: number | null;
  heading: number | null;
  device_source: string | null;
  has_future_at_receipt?: boolean;
  has_future_recovery_at_receipt?: boolean;
  received_at?: string | null;
  is_mocked?: boolean | null;
  speed_accuracy?: number | null;
};

type RawStepInterval = {
  interval_start: string;
  interval_end: string;
  steps_count: number;
  device_source?: string | null;
};

type UserProfileRow = {
  weight_kg: number | null;
  gender: string | null;
};

type RoutePoint = {
  lat: number;
  lng: number;
  timestamp: string;
};

type DisplayRoutePoint = { lat: number; lng: number; timestamp?: string };

type CandidateSegment = {
  from: RoutePoint;
  to: RoutePoint;
  durationSec: number;
  distanceM: number;
};

type SegmentAuditRow = {
  segmentIndex: number;
  startedAt: string;
  endedAt: string;
  durationSec: number;
  distanceM: number;
  paceSecPerKm: number | null;
  avgSpeedKmh: number;
  maxSpeedKmh: number;
  avgAccuracyM: number | null;
  status: "valid" | "suspicious" | "invalid";
  reason: string;
  features: Record<string, unknown>;
};

type MovementLeg = CandidateSegment & {
  avgAccuracy: number;
  speedMs: number;
};

type CanonicalMetrics = {
  durationSec: number;
  movingTimeSec: number;
  distanceKm: number;
  avgSpeedKmh: number;
  caloriesKcal: number;
  steps: number;
  lapSplits: Array<{
    index: number;
    distanceKm: number;
    durationSeconds: number;
    paceMinPerKm: number;
  }>;
  filteredRouteJson: DisplayRoutePoint[][];
  reconstructedRouteJson?: DisplayRoutePoint[][];
  dataQualityScore: number;
  routeMatchStatus: string;
  routeDistanceSource: string;
  routeMatchMetricsJson: Record<string, unknown>;
  segmentAudits: SegmentAuditRow[];
  logSummary: Record<string, unknown>;
};

type SupabaseAdminClient = any;

const JOB_TYPE = "deterministic_finalize";
const METRICS_VERSION = 2;
const MAX_ATTEMPTS = 3;
const GAP_THRESHOLD_SEC = 5;
const HARD_GAP_THRESHOLD_SEC = 90;
const HIGH_ACCURACY_METERS = 20;
const POOR_ACCURACY_METERS = 50;
const MAX_ACCURACY_METERS = 100;
const MIN_SEGMENT_DISTANCE_M = 0.75;

const corsHeaders = {
  "Content-Type": "application/json",
};

if (import.meta.main) {
  Deno.serve(handleRequest);
}

export function createWorkerHandler(stages: {
  compute?: typeof computeCanonicalMetrics;
  evaluate?: typeof evaluateWorkoutCredit;
  prepare?: typeof prepareMetrics;
} = {}) {
  return (req: Request) => handleRequestWithStages(req, stages);
}

export function handleRequest(req: Request): Promise<Response> {
  return handleRequestWithStages(req, {});
}

async function handleRequestWithStages(
  req: Request,
  stages: NonNullable<Parameters<typeof createWorkerHandler>[0]>,
): Promise<Response> {
  try {
    if (req.method !== "POST") {
      return json({ error: "Method not allowed" }, 405);
    }

    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ??
      Deno.env.get("AETRON_SERVICE_ROLE_KEY");
    const payload = await authorizedWorkoutDispatcher(
      req,
      "deterministic-finalize-worker",
      Deno.env.get("AETRON_WORKER_DISPATCH_SECRET"),
    );
    if (!payload) {
      return json({ error: "Unauthorized" }, 401);
    }
    if (!serviceRoleKey) return json({ error: "Worker unavailable" }, 503);

    const {
      workout_id: workoutId,
      job_id: jobId,
      dispatch_nonce: dispatchNonce,
    } = payload;

    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      serviceRoleKey,
    );

    const job = await fetchQueuedJob(supabase, {
      workoutId,
      jobId,
      dispatchNonce,
    });
    if (!job) {
      return json({ status: "noop", reason: "job_not_found" });
    }

    const workout = await fetchWorkout(supabase, job.workout_id);
    if (!workout) {
      await failJob(supabase, job.id, "workout_not_found");
      return json({ status: "failed", reason: "workout_not_found" }, 404);
    }
    if (!workout.ended_at) {
      return json({ status: "deferred", reason: "workout_not_finished" });
    }
    if (!await markJobStarted(supabase, job)) {
      return json({ status: "noop", reason: "job_already_claimed" });
    }

    const attempt = Number(job.attempt_count ?? 0) + 1;
    const revision = workout.achievement_raw_revision;
    const claimNonce = job.dispatch_nonce;
    let result: Record<string, unknown> | null = null;
    let reason: string | null = null;
    let exhausted = false;
    let metrics: CanonicalMetrics | undefined;
    try {
      const [allGpsPoints, allStepIntervals, userProfile] = await Promise.all([
        fetchRawGpsPoints(supabase, workout.id),
        fetchRawStepIntervals(supabase, workout.id),
        fetchUserProfile(supabase, workout.user_id),
      ]);
      const { rawGpsPoints, rawStepIntervals } = scopeCheckpointEvidence(workout, allGpsPoints, allStepIntervals);
      reason = incompleteRawEvidence(workout, rawGpsPoints, rawStepIntervals);
      if (reason) {
        exhausted = attempt >= MAX_ATTEMPTS;
        result = {
          raw_gps_point_count: rawGpsPoints.length,
          raw_step_interval_count: rawStepIntervals.length,
        };
      } else {
        metrics = (stages.compute ?? computeCanonicalMetrics)({
          workout, rawGpsPoints, rawStepIntervals, userProfile,
          clientFilteredRoute: workout.filtered_route_json,
        });
        const eligibility = (stages.evaluate ?? evaluateWorkoutCredit)(workout, rawGpsPoints, rawStepIntervals, metrics);
        result = (stages.prepare ?? prepareMetrics)(metrics, {
          ...eligibility,
          evidence: { ...eligibility.evidence, source: JOB_TYPE, job_id: job.id },
        });
      }
    } catch (error) {
      result = null;
      reason = error instanceof AdaptiveCanonicalInvalid
        ? "ADAPTIVE_CANONICAL_INVALID"
        : "processing_error";
      exhausted = error instanceof AdaptiveCanonicalInvalid || attempt >= MAX_ATTEMPTS;
    }

    // This is the sole persistence attempt; an uncertain response is never retried here.
    const outcome = await finishEligibilityProcessing(
      supabase, job.id, claimNonce, revision, result, reason, exhausted,
    );
    if (outcome === "stale_requeued") {
      return json({ status: "deferred", reason: "new_raw_evidence_requires_replay" });
    }
    if (outcome === "stale_claim" || outcome === "not_running" || outcome === "not_found") {
      return json({ status: "noop", reason: outcome });
    }
    if (reason && (outcome === "failed" || outcome === "deferred")) {
      return json({ status: outcome, reason });
    }
    if (outcome !== "completed" || reason || !metrics) {
      throw new Error("unconfirmed finish");
    }

    return json({
      status: "completed",
      workout_id: workout.id,
      job_id: job.id,
      metrics: metrics.logSummary,
    });
  } catch (_) {
    console.error("[deterministic-finalize-worker] failure_persistence_unconfirmed");
    return json({ error: "processing_unavailable" }, 500);
  }
}

async function fetchQueuedJob(
  supabase: SupabaseAdminClient,
  input: { workoutId: string; jobId: string; dispatchNonce: string },
): Promise<ProcessingJobRow | null> {
  const query = supabase
    .from("workout_processing_jobs")
    .select("id, workout_id, attempt_count, dispatch_nonce")
    .eq("job_type", JOB_TYPE)
    .eq("status", "queued")
    .eq("id", input.jobId)
    .eq("workout_id", input.workoutId)
    .eq("dispatch_nonce", input.dispatchNonce)
    .lt("attempt_count", MAX_ATTEMPTS)
    .order("created_at", { ascending: true })
    .limit(1);

  const { data, error } = await query.maybeSingle();
  if (error) throw error;
  return data;
}

async function fetchWorkout(
  supabase: SupabaseAdminClient,
  workoutId: string,
): Promise<FinalizationWorkoutRow | null> {
  const { data, error } = await supabase
    .from("workout_sessions")
    .select(
      "id, user_id, activity_type, mode, started_at, ended_at, duration_sec, moving_time_sec, distance_km, avg_speed_kmh, calories_kcal, steps, filtered_route_json, client_research_result_json, lap_splits, achievement_raw_revision",
    )
    .eq("id", workoutId)
    .maybeSingle();
  if (error) throw error;
  return data;
}

async function fetchRawGpsPoints(
  supabase: SupabaseAdminClient,
  workoutId: string,
): Promise<RawGpsPoint[]> {
  return collectRawPages<RawGpsPoint>(async (from, to) => {
    const { data, error } = await supabase
      .from("raw_gps_points_for_audit")
      .select(
        "id, timestamp, latitude, longitude, altitude, speed, accuracy, heading, device_source, has_future_at_receipt, has_future_recovery_at_receipt, received_at, is_mocked, speed_accuracy",
      )
      .eq("workout_id", workoutId)
      .order("timestamp", { ascending: true })
      .order("id", { ascending: true })
      .range(from, to);
    if (error) throw error;
    return data ?? [];
  });
}

async function fetchRawStepIntervals(
  supabase: SupabaseAdminClient,
  workoutId: string,
): Promise<RawStepInterval[]> {
  return collectRawPages<RawStepInterval>(async (from, to) => {
    const { data, error } = await supabase
      .from("raw_step_intervals")
      .select("interval_start, interval_end, steps_count, device_source")
      .eq("workout_id", workoutId)
      .order("interval_start", { ascending: true })
      .order("id", { ascending: true })
      .range(from, to);
    if (error) throw error;
    return data ?? [];
  });
}

async function fetchUserProfile(
  supabase: SupabaseAdminClient,
  userId: string,
): Promise<UserProfileRow | null> {
  const { data, error } = await supabase
    .from("user_profiles")
    .select("weight_kg, gender")
    .eq("user_id", userId)
    .maybeSingle();
  if (error) throw error;
  return data;
}

async function markJobStarted(
  supabase: SupabaseAdminClient,
  job: ProcessingJobRow,
): Promise<boolean> {
  const { data, error } = await supabase
    .from("workout_processing_jobs")
    .update({
      status: "running",
      started_at: new Date().toISOString(),
      attempt_count: Number(job.attempt_count ?? 0) + 1,
      // Retain the dispatch nonce as the running invocation's claim token.
      finished_at: null,
      error_message: null,
    })
    .eq("id", job.id)
    .eq("status", "queued")
    .eq("attempt_count", Number(job.attempt_count ?? 0))
    .eq("dispatch_nonce", job.dispatch_nonce)
    .select("id").maybeSingle();
  if (error) throw error;
  return data != null;
}

async function finishEligibilityProcessing(
  supabase: SupabaseAdminClient,
  jobId: string,
  claimNonce: string,
  expectedRevision: number,
  result: Record<string, unknown> | null,
  reason: string | null = null,
  exhausted = false,
): Promise<string> {
  const { data, error } = await supabase.rpc(
    "finish_workout_eligibility_processing",
    {
      p_job_id: jobId,
      p_claim_nonce: claimNonce,
      p_expected_raw_revision: expectedRevision,
      p_result: result,
      p_failure_reason: reason,
      p_exhausted: exhausted,
    },
  );
  if (error) throw error;
  return data;
}

async function failJob(
  supabase: SupabaseAdminClient,
  jobId: string,
  errorMessage: string,
) {
  const { error } = await supabase
    .from("workout_processing_jobs")
    .update({
      status: "failed",
      finished_at: new Date().toISOString(),
      error_message: errorMessage,
    })
    .eq("id", jobId);
  if (error) throw error;
}

function prepareMetrics(
  metrics: CanonicalMetrics,
  eligibility: ReturnType<typeof assessAchievementEligibility>,
): Record<string, unknown> {
  const update: Record<string, unknown> = {
    duration_sec: metrics.durationSec,
    moving_time_sec: metrics.movingTimeSec,
    distance_km: metrics.distanceKm,
    avg_speed_kmh: metrics.avgSpeedKmh,
    calories_kcal: metrics.caloriesKcal,
    steps: metrics.steps,
    lap_splits: metrics.lapSplits,
    processing_status: "client_finalized",
    data_quality_score: metrics.dataQualityScore,
    metrics_version: METRICS_VERSION,
    achievement_eligibility_status: eligibility.status,
    achievement_eligibility_version: eligibility.version,
    achievement_eligibility_reasons: eligibility.reasons,
    achievement_eligibility_evidence: eligibility.evidence,
    log_summary: metrics.logSummary,
    segment_audits: segmentAuditPayload(metrics.segmentAudits),
  };
  // Publish this revision's deterministic route, including an empty result.
  // The original client route remains in its separate scientific artifact.
  {
    update.filtered_route_json = metrics.filteredRouteJson;
    update.route_match_status = metrics.routeMatchStatus;
    update.route_distance_source = metrics.routeDistanceSource;
    update.route_match_metrics_json = metrics.routeMatchMetricsJson;
    // A fresh deterministic audit invalidates an earlier matching verdict.
    // Unreplayed trajectory reconstruction geometry remains exclusively in the client artifact.
    update.matched_route_json = [];
    update.matched_distance_km = null;
    update.route_match_confidence = null;
  }
  return update;
}

function segmentAuditPayload(segmentAudits: SegmentAuditRow[]) {
  return segmentAudits.map((audit) => ({
    segment_index: audit.segmentIndex,
    started_at: audit.startedAt,
    ended_at: audit.endedAt,
    duration_sec: audit.durationSec,
    distance_m: audit.distanceM,
    pace_sec_per_km: audit.paceSecPerKm,
    avg_speed_kmh: audit.avgSpeedKmh,
    max_speed_kmh: audit.maxSpeedKmh,
    avg_accuracy_m: audit.avgAccuracyM,
    status: audit.status,
    reason: audit.reason,
    features: audit.features,
  }));

}

/// Parses the client's live-snapshot route (jsonb array or JSON string of
/// segments) into RoutePoint[][]. Returns [] for anything malformed.
export function parseClientRoute(raw: unknown): DisplayRoutePoint[][] {
  try {
    const parsed = typeof raw === "string" ? JSON.parse(raw) : raw;
    if (!Array.isArray(parsed)) return [];
    return parsed
      .filter(Array.isArray)
      .map((segment) =>
        segment
          .filter(
            (point: unknown) =>
              typeof point === "object" && point !== null &&
              typeof (point as Record<string, unknown>).lat === "number" &&
              typeof (point as Record<string, unknown>).lng === "number" &&
              Number.isFinite((point as Record<string, unknown>).lat) &&
              Number.isFinite((point as Record<string, unknown>).lng) &&
              Math.abs((point as Record<string, number>).lat) <= 90 &&
              Math.abs((point as Record<string, number>).lng) <= 180,
          )
          .map((point: Record<string, unknown>) => ({
            lat: point.lat as number,
            lng: point.lng as number,
            ...(typeof point.timestamp === "string" &&
                Number.isFinite(Date.parse(point.timestamp))
              ? { timestamp: point.timestamp }
              : {}),
          }))
      )
      .filter((segment) => segment.length > 0);
  } catch (_) {
    return [];
  }
}

export function computeCanonicalMetrics(input: {
  workout: WorkoutRow;
  rawGpsPoints: RawGpsPoint[];
  rawStepIntervals: RawStepInterval[];
  userProfile: UserProfileRow | null;
  clientFilteredRoute?: unknown;
}): CanonicalMetrics {
  input = { ...input, ...scopeCheckpointEvidence(input.workout, input.rawGpsPoints, input.rawStepIntervals) };
  const adaptive = validateAdaptiveCanonical(input.workout);
  if (adaptive) {
    const claim = objectRecord(input.workout.client_research_result_json)!;
    const audit = objectRecord(claim.audit)!;
    const coverage = resolveClientCoverageMetadata(
      claim,
      input.workout.duration_sec,
      input.workout.moving_time_sec,
    );
    if (coverage.status === "malformed") {
      throw new AdaptiveCanonicalInvalid();
    }
    if (coverage.status === "valid") {
      const c = coverage.coverage!;
      const s = adaptive.snapshot;
      const distanceStatus = s.elapsed_active_ms === 0
        ? "not_applicable"
        : s.distance_availability;
      const paceStatus = s.elapsed_active_ms === 0
        ? "not_applicable"
        : adaptive.distanceKm > 0
        ? distanceStatus
        : "unavailable";
      if (
        c.elapsed_active_ms !== s.elapsed_active_ms ||
        c.manual_paused_ms !== s.manual_paused_ms ||
        Math.floor(c.supported_moving_ms / 1000) !== adaptive.movingTimeSec ||
        c.metric_availability.distance !== distanceStatus ||
        c.metric_availability.avg_speed !== distanceStatus ||
        c.metric_availability.avg_pace !== paceStatus ||
        ((c.metric_availability.calories === "available" ||
          c.metric_availability.calories === "partial_estimate") !==
          s.calories_available)
      ) {
        throw new AdaptiveCanonicalInvalid();
      }
    }
    const reconciliation = {
      version: 1,
      selected: true,
      exact_replay: false,
      reason: "adaptive_canonical_integrity_preserved_physical_unverified",
      declared_interval_overlap_checked: true,
    };
    return {
      durationSec: adaptive.durationSec,
      movingTimeSec: adaptive.movingTimeSec,
      distanceKm: adaptive.distanceKm,
      avgSpeedKmh: adaptive.avgSpeedKmh,
      steps: adaptive.steps,
      caloriesKcal: adaptive.caloriesKcal,
      lapSplits: validClientLaps(
        claim.lap_splits,
        adaptive.distanceKm,
        adaptive.durationSec,
      ),
      filteredRouteJson: parseClientRoute(claim.filtered_route),
      reconstructedRouteJson: [],
      dataQualityScore: 0,
      routeMatchStatus: "not_requested",
      routeDistanceSource: "filtered",
      segmentAudits: [],
      routeMatchMetricsJson: {
        ...audit,
        adaptive_tracking: adaptive.snapshot,
        ...(coverage.status === "valid" ? { coverage: coverage.coverage } : {}),
        workout_validity_status: adaptive.measurementVerification === "validated" ? "verified"
          : adaptive.measurementVerification ?? "unverified",
        physical_activity_verified: false,
        distance_provenance: "client_exclusive_intervals_integrity_checked",
        step_distance_verified: false,
        client_scientific_reconciliation: reconciliation,
      },
      logSummary: { adaptive_contract_version: 1, ...reconciliation },
    };
  }
  const durationSec = resolveDurationSec(input.workout, input.rawGpsPoints);
  const stepCount = input.workout.activity_type.toLowerCase() === "cycling"
    ? 0
    : resolveSteps(input.rawStepIntervals, input.workout.steps);

  const clientRecord = objectRecord(input.workout.client_research_result_json);
  const declaredAudit = objectRecord(clientRecord?.audit);
  const clientCoverageResolution = resolveClientCoverageMetadata(
    input.workout.client_research_result_json,
    input.workout.duration_sec,
    input.workout.moving_time_sec,
  );
  const validClientCoverage: MeasurementCoverage | null =
    clientCoverageResolution.status === "valid"
      ? clientCoverageResolution.coverage
      : null;
  const effectiveWeightSnapshot = resolveEffectiveWeightSnapshot(
    validClientCoverage,
    input.userProfile?.weight_kg ?? null,
  );
  const coverageAuditFields: Record<string, unknown> = validClientCoverage !=
      null
    ? {
      coverage: validClientCoverage,
      weight_kg_used: effectiveWeightSnapshot.weightKg,
      weight_provenance: effectiveWeightSnapshot.provenance,
    }
    : clientCoverageResolution.status === "malformed"
    ? {
      client_coverage_status: "malformed",
      client_coverage_errors: clientCoverageResolution.errors.map((e) =>
        e.code
      ),
    }
    : {};

  const hasScientificGps = input.workout.client_research_result_json != null &&
    (input.rawGpsPoints.length > 0 ||
      declaredAudit?.distance_selection_policy ===
        "segmented_gps_plus_step_distance");
  if (
    input.workout.mode === "indoor" && !hasScientificGps &&
    declaredAudit?.distance_selection_policy !== "live_step_distance_only"
  ) {
    const indoorDistanceKm = sanitizeNonNegative(input.workout.distance_km);
    const indoorAvgSpeedKmh = durationSec > 0
      ? round2(indoorDistanceKm / (durationSec / 3600))
      : 0;
    const indoorMovingTimeSec = resolveMovingTimeSec({
      persistedMovingTimeSec: input.workout.moving_time_sec,
      durationSec,
      mode: input.workout.mode,
      restDurationSec: 0,
    });
    const indoorCaloriesKcal =
      clientCoverageResolution.status === "legacy_absent"
        ? resolveCaloriesKcal({
          activityType: input.workout.activity_type,
          weightKg: effectiveWeightSnapshot.weightKg,
          distanceKm: indoorDistanceKm,
          activeSeconds: indoorMovingTimeSec,
          fallbackCalories: input.workout.calories_kcal,
        })
        : 0;
    const indoorClientLaps = validClientLaps(
      clientRecord?.lap_splits ?? input.workout.lap_splits,
      indoorDistanceKm,
      durationSec,
    );
    return applyVersionedMetrics(input, clientCoverageResolution, {
      durationSec,
      movingTimeSec: indoorMovingTimeSec,
      distanceKm: indoorDistanceKm,
      avgSpeedKmh: indoorAvgSpeedKmh,
      caloriesKcal: indoorCaloriesKcal,
      steps: stepCount,
      lapSplits: indoorClientLaps,
      filteredRouteJson: [],
      dataQualityScore: round2(stepCount > 0 ? 92 : 72),
      routeMatchStatus: "not_requested",
      routeDistanceSource: "filtered",
      segmentAudits: [],
      routeMatchMetricsJson: {
        mode: "indoor",
        workout_validity_status: "unverified",
        distance_provenance: "client_reported_indoor_unreplayed",
        lap_split_policy: indoorClientLaps.length > 0
          ? "bounded_client_indoor_elapsed_laps"
          : "none",
        ...coverageAuditFields,
        ...(input.workout.client_research_result_json != null
          ? {
            client_scientific_reconciliation: {
              version: 1,
              selected: false,
              reason: "indoor_client_distance_unreplayed",
              exact_replay: false,
            },
          }
          : {}),
        rawGpsPointCount: input.rawGpsPoints.length,
        rawStepIntervalCount: input.rawStepIntervals.length,
      },
      logSummary: {
        mode: "indoor",
        workoutValidityStatus: "unverified",
        ...(input.workout.client_research_result_json != null
          ? {
            client_scientific_reconciliation: {
              version: 1,
              selected: false,
              reason: "indoor_client_distance_unreplayed",
              exact_replay: false,
            },
          }
          : {}),
        durationSec,
        movingTimeSec: indoorMovingTimeSec,
        distanceKm: indoorDistanceKm,
        steps: stepCount,
        rawGpsPointCount: input.rawGpsPoints.length,
        rawStepIntervalCount: input.rawStepIntervals.length,
      },
    });
  }

  const processedGps = processRawGpsPoints(
    input.rawGpsPoints,
    input.workout.activity_type,
  );
  const fallbackDistanceKm = sanitizeNonNegative(input.workout.distance_km);
  const distanceKm = input.workout.client_research_result_json != null
    ? processedGps.distanceKm
    : processedGps.distanceKm > 0 ||
        (input.rawGpsPoints.length >= 2 &&
          (processedGps.suspiciousSegmentCount > 0 ||
            processedGps.invalidSegmentCount > 0 ||
            processedGps.droppedSegmentCount > 0))
    ? processedGps.distanceKm
    : fallbackDistanceKm;
  const avgSpeedKmh = durationSec > 0
    ? round2(distanceKm / (durationSec / 3600))
    : 0;
  const lapSplits = buildLapSplits(processedGps.acceptedSegments);
  const movingTimeSec = resolveMovingTimeSec({
    persistedMovingTimeSec: input.workout.moving_time_sec,
    durationSec,
    mode: input.workout.mode,
    restDurationSec: processedGps.restDurationSec,
  });
  const caloriesKcal = clientCoverageResolution.status === "legacy_absent"
    ? resolveCaloriesKcal({
      activityType: input.workout.activity_type,
      weightKg: effectiveWeightSnapshot.weightKg,
      distanceKm,
      activeSeconds: movingTimeSec,
      fallbackCalories: input.workout.calories_kcal,
    })
    : 0;
  const dataQualityScore = computeDataQualityScore({
    rawPointCount: input.rawGpsPoints.length,
    acceptedPointCount: processedGps.acceptedPointCount,
    suspiciousSegmentCount: processedGps.suspiciousSegmentCount,
    droppedSegmentCount: processedGps.droppedSegmentCount,
    invalidSegmentCount: processedGps.invalidSegmentCount,
    gpsGapCount: processedGps.gpsGapCount,
    poorAccuracyPointCount: processedGps.poorAccuracyPointCount,
  });

  // When the worker had no raw GPS to process at all (e.g. web sessions,
  // where raw points are not buffered locally and never reach
  // raw_gps_points), keep the client's live-snapshot route instead of
  // overwriting it with an empty recompute. The fallback must never apply
  // when raw points exist: an empty worker route then means the points were
  // filtered out (e.g. suspicious movement) and the server verdict wins.
  const workerRoute = processedGps.filteredRoute;
  const hasWorkerRoute = workerRoute.flat().length > 0;
  const fallbackRoute = !hasWorkerRoute && input.rawGpsPoints.length === 0 &&
      input.workout.client_research_result_json == null
    ? parseClientRoute(input.clientFilteredRoute)
    : [];
  const effectiveRoute = hasWorkerRoute ? workerRoute : fallbackRoute;
  const routeSource = hasWorkerRoute
    ? "raw_gps"
    : fallbackRoute.length > 0
    ? "client_fallback"
    : "none";
  const workoutValidityStatus = input.workout.mode === "indoor" ||
      !hasWorkerRoute || processedGps.distanceKm <= 0 ||
      processedGps.droppedSegmentCount > 0 ||
      processedGps.invalidSegmentCount > 0 ||
      processedGps.suspiciousDistanceRatio > 0.3
    ? "unverified"
    : processedGps.suspiciousDistanceRatio > 0.1
    ? "partial"
    : "verified";

  const raw: CanonicalMetrics = {
    durationSec,
    movingTimeSec,
    distanceKm,
    avgSpeedKmh,
    caloriesKcal,
    steps: stepCount,
    lapSplits,
    filteredRouteJson: effectiveRoute,
    dataQualityScore,
    routeMatchStatus: effectiveRoute.flat().length >= 10
      ? "pending"
      : "not_requested",
    routeDistanceSource: "filtered",
    segmentAudits: processedGps.segmentAudits,
    routeMatchMetricsJson: {
      route_source: routeSource,
      lap_split_policy: "server_raw_gps_segment_splits",
      ...coverageAuditFields,
      gps_gap_count: processedGps.gpsGapCount,
      gps_gap_duration_sec: processedGps.gpsGapDurationSec,
      accepted_point_count: processedGps.acceptedPointCount,
      cycling_spike_point_count: processedGps.cyclingSpikePointCount,
      suspicious_segment_count: processedGps.suspiciousSegmentCount,
      dropped_segment_count: processedGps.droppedSegmentCount,
      invalid_segment_count: processedGps.invalidSegmentCount,
      valid_distance_km: processedGps.distanceKm,
      suspicious_distance_km: processedGps.suspiciousDistanceKm,
      invalid_distance_km: processedGps.invalidDistanceKm,
      suspicious_distance_ratio: processedGps.suspiciousDistanceRatio,
      workout_validity_status: workoutValidityStatus,
      rest_after_fast_duration_sec: processedGps.restAfterFastDurationSec,
      max_segment_speed_kmh: processedGps.maxSegmentSpeedKmh,
      median_segment_speed_kmh: processedGps.medianSegmentSpeedKmh,
      poor_accuracy_point_count: processedGps.poorAccuracyPointCount,
      recovery_break_count: processedGps.recoveryBreakCount,
      future_at_receipt_gps_count: processedGps.futureAtReceiptGpsCount,
      future_at_receipt_break_count: processedGps.futureAtReceiptBreakCount,
      equal_time_duplicate_count: processedGps.equalTimeDuplicateCount,
      equal_time_conflict_count: processedGps.equalTimeConflictCount,
      raw_gps_point_count: input.rawGpsPoints.length,
      finalized_by: JOB_TYPE,
      finalized_metrics_version: METRICS_VERSION,
    },
    logSummary: {
      mode: input.workout.mode,
      durationSec,
      movingTimeSec,
      distanceKm,
      avgSpeedKmh,
      caloriesKcal,
      steps: stepCount,
      rawGpsPointCount: input.rawGpsPoints.length,
      acceptedPointCount: processedGps.acceptedPointCount,
      cyclingSpikePointCount: processedGps.cyclingSpikePointCount,
      suspiciousSegmentCount: processedGps.suspiciousSegmentCount,
      droppedSegmentCount: processedGps.droppedSegmentCount,
      invalidSegmentCount: processedGps.invalidSegmentCount,
      validDistanceKm: processedGps.distanceKm,
      suspiciousDistanceKm: processedGps.suspiciousDistanceKm,
      invalidDistanceKm: processedGps.invalidDistanceKm,
      suspiciousDistanceRatio: processedGps.suspiciousDistanceRatio,
      workoutValidityStatus,
      restAfterFastDurationSec: processedGps.restAfterFastDurationSec,
      gpsGapCount: processedGps.gpsGapCount,
      gpsGapDurationSec: processedGps.gpsGapDurationSec,
      recoveryBreakCount: processedGps.recoveryBreakCount,
      futureAtReceiptGpsCount: processedGps.futureAtReceiptGpsCount,
      futureAtReceiptBreakCount: processedGps.futureAtReceiptBreakCount,
      dataQualityScore,
    },
  };
  return applyVersionedMetrics(
    input,
    clientCoverageResolution,
    reconcileClientResearch(input, raw, validClientCoverage),
  );
}

/**
 * Engineering reconciliation, NOT a server reproduction of trajectory admission/adaptive GNSS correction.
 * The client's claim is archived independently. Bounded AEKF and segmented
 * client-reported totals may be retained, with explicit non-replay
 * provenance. The raw audit is separate; trajectory reconstruction is archive only.
 */
function reconcileClientResearch(
  input: Parameters<typeof computeCanonicalMetrics>[0],
  raw: CanonicalMetrics,
  coverage: MeasurementCoverage | null,
): CanonicalMetrics {
  const claim = input.workout.client_research_result_json;
  if (claim == null) return raw;
  const record = objectRecord(claim);
  const audit = objectRecord(record?.audit);
  const mark = (reason: string, selected = false) => {
    const reconciliation = {
      version: 1,
      selected,
      reason,
      server_raw_distance_km: raw.distanceKm,
      server_raw_validity_status:
        raw.routeMatchMetricsJson.workout_validity_status,
      client_distance_km: typeof record?.distance_km === "number" &&
          Number.isFinite(record.distance_km)
        ? record.distance_km
        : null,
      exact_replay: false,
      client_distance_policy: audit?.distance_selection_policy ?? null,
      client_step_distance_m: audit?.step_distance_m ?? null,
      client_gps_live_distance_m: audit?.gps_live_distance_m ?? null,
      reconstruction_archived_only: true,
    };
    return {
      ...raw,
      reconstructedRouteJson: [],
      routeMatchStatus: "not_requested",
      routeMatchMetricsJson: {
        ...raw.routeMatchMetricsJson,
        client_scientific_reconciliation: reconciliation,
      },
      logSummary: {
        ...raw.logSummary,
        client_scientific_reconciliation: reconciliation,
      },
    };
  };
  if (
    !record || !audit || record.version !== 1 ||
    record.session_id !== input.workout.id ||
    record.activity_type !== input.workout.activity_type.toLowerCase() ||
    record.mode !== input.workout.mode ||
    audit.scientific_result_version !== 1
  ) {
    return mark("unsupported_client_contract");
  }
  const policy = audit.distance_selection_policy;
  // 1% + 1m is an engineering tolerance for distance conventions and rounding.
  const tolerance = 0.001 + raw.distanceKm * 0.01;
  // iOS CMPedometer reports cumulative device-estimated metres. The canonical
  // Record authority assigns each native delta to a step-only lane epoch and
  // separately records GPS-accepted distance. Raw GPS fixes cannot reproduce
  // native metres or the exclusive lane timeline, so do not replace the saved
  // result with an independent GPS-only calculation. Validate the bounded
  // owner totals and preserve explicit UNVERIFIED provenance.
  if (
    audit.distance_authority_version === 1 &&
    audit.step_distance_source === "ios_core_motion_device_estimate" &&
    (policy === "segmented_gps_plus_step_distance" ||
      policy === "live_step_distance_only")
  ) {
    const activity = input.workout.activity_type.toLowerCase();
    const distance = record.distance_km;
    const nativeMeters = audit.step_distance_m;
    const gpsMeters = audit.gps_live_distance_m;
    const ownerMeters = audit.distance_owner_total_m;
    const rawSteps = resolveSteps(input.rawStepIntervals, 0);
    const mixed = policy === "segmented_gps_plus_step_distance";
    // Numerical tolerance is only for floating addition/serialization; this
    // branch is never an accuracy oracle for the source interval authority.
    const totalDeltaToleranceMeters = 1e-7 *
      Math.max(1, typeof ownerMeters === "number" ? ownerMeters : 1);
    if (
      !["walking", "running"].includes(activity) ||
      typeof nativeMeters !== "number" ||
      !Number.isFinite(nativeMeters) || nativeMeters <= 0 ||
      typeof gpsMeters !== "number" ||
      !Number.isFinite(gpsMeters) || gpsMeters < 0 ||
      typeof ownerMeters !== "number" ||
      !Number.isFinite(ownerMeters) || ownerMeters <= 0 ||
      (mixed && (gpsMeters <= 0 || input.rawGpsPoints.length === 0)) ||
      (!mixed && gpsMeters !== 0) ||
      typeof distance !== "number" ||
      !Number.isFinite(distance) || distance <= 0 ||
      Math.abs(gpsMeters + nativeMeters - ownerMeters) >
        totalDeltaToleranceMeters ||
      Math.abs(distance * 1000 - ownerMeters) >
        totalDeltaToleranceMeters ||
      audit.live_distance_km !== distance ||
      !matchesPostgresFloat8RoundTrip(distance, input.workout.distance_km) ||
      audit.raw_gps_fix_count !== input.rawGpsPoints.length ||
      !Number.isInteger(record.steps) || record.steps !== raw.steps ||
      rawSteps !== raw.steps ||
      // The platform can emit a native metre update without an increment in
      // its aggregated steps; zero steps must remain a valid observation.
      record.duration_sec !== raw.durationSec ||
      record.moving_time_sec !== raw.movingTimeSec ||
      raw.durationSec <= 0 ||
      distance * 1000 / raw.durationSec > maxExpectedSpeedMs(activity)
    ) {
      return mark("native_distance_authority_claim_inconsistent");
    }
    const selected = mark("client_native_distance_preserved_unverified", true);
    const avgSpeedKmh = round2(distance / (raw.durationSec / 3600));
    return {
      ...selected,
      distanceKm: distance,
      avgSpeedKmh,
      // No independent cadence/time alignment exists for native batches;
      // never infer MET energy from these device-estimated intervals.
      caloriesKcal: 0,
      lapSplits: validClientLaps(record.lap_splits, distance, raw.durationSec),
      routeMatchMetricsJson: {
        ...selected.routeMatchMetricsJson,
        distance_provenance: "client_ios_core_motion_exclusive_unreplayed",
        workout_validity_status: "unverified",
        step_distance_verified: false,
        source_interval_overlap_verified: false,
        lap_split_policy: "bounded_client_live_laps_not_replayed",
      },
      logSummary: {
        ...selected.logSummary,
        distanceKm: distance,
        avgSpeedKmh,
        caloriesKcal: 0,
        workoutValidityStatus: "unverified",
      },
    };
  }
  if (policy === "recorded_gps_distance") {
    const activity = input.workout.activity_type.toLowerCase();
    const distance = record.distance_km;
    const caloriesKcal = record.calories_kcal;
    if (
      !["walking", "running", "cycling"].includes(activity) ||
      input.rawGpsPoints.length === 0 ||
      audit.raw_gps_fix_count !== input.rawGpsPoints.length ||
      typeof distance !== "number" || !Number.isFinite(distance) ||
      distance < 0 || distance !== audit.live_distance_km ||
      !matchesPostgresFloat8RoundTrip(distance, input.workout.distance_km) ||
      distance * 1000 >
        ((coverage?.elapsed_active_ms ?? raw.durationSec * 1000) / 1000) *
          maxExpectedSpeedMs(activity) ||
      typeof caloriesKcal !== "number" || !Number.isSafeInteger(caloriesKcal) ||
      caloriesKcal < 0 || caloriesKcal > MAX_WORKOUT_CALORIES_KCAL ||
      caloriesKcal !== input.workout.calories_kcal ||
      (distance === 0 && caloriesKcal !== 0) ||
      record.duration_sec !== raw.durationSec ||
      record.moving_time_sec !== raw.movingTimeSec ||
      record.steps !== raw.steps
    ) {
      return mark("inconsistent_recording_distance");
    }
    const selected = mark("client_recording_distance_preserved", true);
    const validity =
      raw.routeMatchMetricsJson.workout_validity_status !== "unverified" &&
        Math.abs(distance - raw.distanceKm) <= tolerance
        ? "partial"
        : "unverified";
    const avgSpeedKmh = raw.durationSec > 0
      ? round2(distance / (raw.durationSec / 3600))
      : 0;
    return {
      ...selected,
      distanceKm: distance,
      avgSpeedKmh,
      caloriesKcal,
      lapSplits: validClientLaps(record.lap_splits, distance, raw.durationSec),
      routeMatchMetricsJson: {
        ...selected.routeMatchMetricsJson,
        distance_provenance: "client_recording_unreplayed",
        workout_validity_status: validity,
        lap_split_policy: "bounded_client_live_laps_not_replayed",
      },
      logSummary: {
        ...selected.logSummary,
        distanceKm: distance,
        avgSpeedKmh,
        caloriesKcal,
        workoutValidityStatus: validity,
      },
    };
  }
  if (
    policy === "segmented_gps_plus_step_distance" ||
    policy === "live_step_distance_only"
  ) {
    const stepDistance = audit.step_distance_m;
    const distance = record.distance_km;
    const rawSteps = resolveSteps(input.rawStepIntervals, 0);
    const activity = input.workout.activity_type.toLowerCase();
    const route = strictDisplayRoute(record.filtered_route);
    const stepOnly = policy === "live_step_distance_only";
    const gpsDistance = stepOnly ? 0 : route ? routeDistanceKm(route) : NaN;
    if (
      !["walking", "running"].includes(activity) ||
      !finitePositive(stepDistance) || !finitePositive(distance) ||
      !Number.isInteger(record.steps) || record.steps !== rawSteps ||
      rawSteps !== raw.steps || rawSteps <= 0 ||
      record.duration_sec !== raw.durationSec ||
      record.moving_time_sec !== raw.movingTimeSec ||
      raw.movingTimeSec <= 0 ||
      distance * 1000 / raw.movingTimeSec > maxExpectedSpeedMs(activity) ||
      audit.raw_gps_fix_count !== input.rawGpsPoints.length ||
      !Number.isFinite(gpsDistance) ||
      Math.abs(distance - gpsDistance - stepDistance / 1000) > tolerance ||
      (stepOnly && (route != null || raw.distanceKm > 0)) ||
      (!stepOnly && (!route || raw.distanceKm <= 0 ||
        gpsDistance > raw.distanceKm + tolerance ||
        raw.segmentAudits.some((segment) => segment.status !== "valid") ||
        raw.routeMatchMetricsJson.dropped_segment_count !== 0 ||
        !routeCorroboratedByRaw(
          route,
          input.rawGpsPoints,
          raw.filteredRouteJson,
        )))
    ) {
      return mark("mixed_or_step_claim_not_corroborated_archive_preserved");
    }
    // Keep the reported total, not a sum of all server GPS observations
    // and estimated steps: their time coverage may overlap. There is no
    // per-step length input or source timeline in this contract.
    const selected = mark(
      "client_reported_segmented_distance_unverified",
      true,
    );
    const avgSpeedKmh = round2(distance / (raw.durationSec / 3600));
    const segmentedCoverageRes = resolveClientCoverageMetadata(claim);
    const segmentedWeight = resolveEffectiveWeightSnapshot(
      segmentedCoverageRes.status === "valid"
        ? segmentedCoverageRes.coverage
        : null,
      input.userProfile?.weight_kg ?? null,
    );
    const caloriesKcal = resolveCaloriesKcal({
      activityType: activity,
      weightKg: segmentedWeight.weightKg,
      distanceKm: distance,
      activeSeconds: raw.movingTimeSec,
      fallbackCalories: input.workout.calories_kcal,
    });
    return {
      ...selected,
      distanceKm: distance,
      avgSpeedKmh,
      caloriesKcal,
      // Keep server GPS audit geometry; client route stays archived.
      lapSplits: validClientLaps(record.lap_splits, distance, raw.durationSec),
      routeMatchStatus: "not_requested",
      routeMatchMetricsJson: {
        ...selected.routeMatchMetricsJson,
        distance_provenance: "client_reported_segmented_unverified",
        workout_validity_status: "unverified",
        step_distance_verified: false,
        source_interval_overlap_verified: false,
        lap_split_policy: "bounded_client_live_laps_not_replayed",
      },
      logSummary: {
        ...selected.logSummary,
        distanceKm: distance,
        avgSpeedKmh,
        caloriesKcal,
        workoutValidityStatus: "unverified",
      },
    };
  }
  if (
    audit.gps_algorithm !== "aekf_4state" ||
    policy !== "aekf_filtered_then_preprocessed_clean"
  ) {
    return mark("unsupported_client_contract");
  }
  if (
    input.rawGpsPoints.length < 2 ||
    audit.raw_gps_fix_count !== input.rawGpsPoints.length ||
    (audit.adaptive_step_count ?? 0) !== 0 ||
    (audit.step_distance_m ?? 0) !== 0
  ) {
    return mark("incomplete_or_mixed_runtime_observations");
  }
  if (
    raw.distanceKm <= 0 || raw.segmentAudits.length === 0 ||
    raw.segmentAudits.some((segment) => segment.status !== "valid") ||
    raw.routeMatchMetricsJson.dropped_segment_count !== 0
  ) {
    return mark("raw_audit_not_clean");
  }
  const route = strictDisplayRoute(record.filtered_route);
  const distance = record.distance_km;
  if (
    !route || typeof distance !== "number" || !Number.isFinite(distance) ||
    distance <= 0 || record.duration_sec !== raw.durationSec ||
    record.moving_time_sec !== raw.movingTimeSec ||
    record.steps !== raw.steps
  ) {
    return mark("inconsistent_client_metrics");
  }
  const routeDistance = routeDistanceKm(route);
  if (
    Math.abs(routeDistance - distance) > tolerance ||
    distance > raw.distanceKm + tolerance ||
    raw.movingTimeSec <= 0 ||
    distance * 1000 / raw.movingTimeSec >
      maxExpectedSpeedMs(input.workout.activity_type)
  ) {
    return mark("distance_not_corroborated");
  }
  if (
    !routeCorroboratedByRaw(route, input.rawGpsPoints, raw.filteredRouteJson)
  ) {
    return mark("filtered_geometry_not_corroborated");
  }
  const selected = mark("bounded_client_aekf_with_raw_audit", true);
  // Preserve valid completed client live laps, but mark their timing as
  // client estimates: corrected geometry has no independently replayable times.
  const lapSplits = validClientLaps(
    record.lap_splits,
    distance,
    raw.durationSec,
  );
  const aekfCoverageRes = resolveClientCoverageMetadata(claim);
  const aekfWeight = resolveEffectiveWeightSnapshot(
    aekfCoverageRes.status === "valid" ? aekfCoverageRes.coverage : null,
    input.userProfile?.weight_kg ?? null,
  );
  const caloriesKcal = resolveCaloriesKcal({
    activityType: input.workout.activity_type,
    weightKg: aekfWeight.weightKg,
    distanceKm: distance,
    activeSeconds: raw.movingTimeSec,
    fallbackCalories: input.workout.calories_kcal,
  });
  const avgSpeedKmh = raw.durationSec > 0
    ? round2(distance / (raw.durationSec / 3600))
    : 0;
  return {
    ...selected,
    distanceKm: distance,
    avgSpeedKmh,
    caloriesKcal,
    lapSplits,
    filteredRouteJson: route,
    reconstructedRouteJson: [],
    routeMatchStatus: "not_requested",
    routeDistanceSource: "filtered",
    routeMatchMetricsJson: {
      ...selected.routeMatchMetricsJson,
      route_source: "client_aekf_bounded",
      distance_provenance: "bounded_client_aekf_unreplayed",
      workout_validity_status: "partial",
      lap_split_policy: "bounded_client_live_laps_not_replayed",
      reconstruction_display_only: false,
      reconstruction_archived_only: true,
    },
    logSummary: {
      ...selected.logSummary,
      distanceKm: distance,
      avgSpeedKmh,
      caloriesKcal,
      workoutValidityStatus: "partial",
    },
  };
}

function resolveClientCoverageMetadata(
  claim: unknown,
  durationSec?: number | null,
  movingTimeSec?: number | null,
): MeasurementCoverageResolution {
  const top = extractMeasurementCoverage(claim);
  const audit = objectRecord(objectRecord(claim)?.audit);
  const nested = audit == null ? null : extractMeasurementCoverage(audit);
  const resolution = top.status === "legacy_absent" ? nested ?? top : top;
  if (resolution.status !== "valid") return resolution;
  if (
    top.status === "valid" && nested != null &&
    nested.status !== "legacy_absent" &&
    (nested.status !== "valid" ||
      JSON.stringify(nested.coverage) !== JSON.stringify(top.coverage))
  ) {
    return malformedCoverage("Coverage copies disagree.");
  }
  const { elapsed_active_ms, supported_moving_ms } = resolution.coverage;
  if (
    (durationSec !== undefined &&
      durationSec !== Math.floor(elapsed_active_ms / 1000)) ||
    (movingTimeSec !== undefined &&
      movingTimeSec !== Math.floor(supported_moving_ms / 1000))
  ) {
    return malformedCoverage("Coverage disagrees with compatibility seconds.");
  }
  return resolution;
}

function malformedCoverage(message: string): MeasurementCoverageResolution {
  return {
    status: "malformed",
    coverage: null,
    legacyView: null,
    errors: [{ code: "partition_sum_mismatch", field: "coverage", message }],
    isClaimValidationAllowed: false,
    canUpgradeToVerified: false,
  };
}

function speedKmhFromMilliseconds(
  distanceKm: number,
  durationMs: number,
): number {
  if (!finitePositive(distanceKm) || !finitePositive(durationMs)) return 0;
  const speed = distanceKm * 3_600_000 / durationMs;
  return Number.isFinite(speed) ? speed : 0;
}

function applyVersionedMetrics(
  input: Parameters<typeof computeCanonicalMetrics>[0],
  resolution: MeasurementCoverageResolution,
  selected: CanonicalMetrics,
): CanonicalMetrics {
  if (resolution.status === "legacy_absent") return selected;
  const coverage = resolution.coverage;
  const activity = input.workout.activity_type;
  if (compendiumDistanceMet(activity, 0) == null) return selected;

  if (coverage == null) {
    // Independent distance custody can survive bad coverage. It cannot support
    // a versioned calorie estimate or an exact rate.
    return {
      ...selected,
      avgSpeedKmh: 0,
      caloriesKcal: 0,
      logSummary: { ...selected.logSummary, avgSpeedKmh: 0, caloriesKcal: 0 },
    };
  }

  const metadata = selected.routeMatchMetricsJson;
  const reconciliation = objectRecord(
    metadata.client_scientific_reconciliation,
  );
  const audit = objectRecord(
    objectRecord(input.workout.client_research_result_json)?.audit,
  );
  const supportedSpeedKmh = speedKmhFromMilliseconds(
    selected.distanceKm,
    coverage.supported_moving_ms,
  );
  const alignment =
    reconciliation?.reason === "client_recording_distance_preserved" &&
    coverage.distance_time_alignment === "aligned_gps_edges" &&
    coverage.clock_basis.capture_clock_mapping === "compatible_utc_wall" &&
    !coverage.clock_basis.wall_clock_reversal_observed &&
    coverage.moving_support_sources.includes("gps_accepted_edge_ticks") &&
    audit?.step_distance_m === 0 &&
    typeof audit.gps_live_distance_m === "number" &&
    audit.gps_live_distance_m / 1000 === selected.distanceKm &&
    supportedSpeedKmh > 0 &&
    supportedSpeedKmh / 3.6 <= maxExpectedSpeedMs(activity);
  const confirmedZero = selected.distanceKm === 0 &&
    coverage.moving_availability === "confirmed_zero";
  const caloriesAvailable =
    coverage.metric_availability.calories === "available" ||
    coverage.metric_availability.calories === "partial_estimate";
  const weight = coverage.weight_kg_used;
  const qualified = caloriesAvailable && weight != null &&
    coverage.energy_basis === "gross_compendium_2024_1kcal_per_kg_h" &&
    (alignment || confirmedZero);
  const entry = qualified && alignment
    ? compendiumDistanceMet(activity, supportedSpeedKmh)
    : null;
  const caloriesKcal = entry != null && weight != null
    ? Math.round(entry.met * weight * coverage.supported_moving_ms / 3_600_000)
    : 0;
  const speedAvailable =
    coverage.metric_availability.avg_speed === "available" ||
    coverage.metric_availability.avg_speed === "partial_estimate";
  const avgSpeedKmh = speedAvailable
    ? round2(
      speedKmhFromMilliseconds(selected.distanceKm, coverage.elapsed_active_ms),
    )
    : 0;
  const canonicalCoverage: MeasurementCoverage = {
    ...coverage,
    distance_time_alignment: alignment
      ? "aligned_gps_edges"
      : selected.distanceKm > 0
      ? "unaligned_partial_or_aggregate"
      : "not_applicable",
    energy_basis: qualified ? coverage.energy_basis : "unavailable",
    met_code_used: entry?.code ?? null,
    met_value_used: entry?.met ?? null,
    metric_availability: {
      ...coverage.metric_availability,
      moving_speed: alignment
        ? coverage.metric_availability.moving_speed
        : "unavailable",
      moving_pace: alignment
        ? coverage.metric_availability.moving_pace
        : "unavailable",
      calories: qualified
        ? coverage.metric_availability.calories
        : "unavailable",
    },
  };
  return {
    ...selected,
    avgSpeedKmh,
    caloriesKcal,
    routeMatchMetricsJson: {
      ...metadata,
      coverage: canonicalCoverage,
      energy_provenance: entry != null
        ? "client_aligned_gps_support_unreplayed"
        : qualified
        ? "confirmed_zero_estimate_policy"
        : "unavailable",
    },
    logSummary: { ...selected.logSummary, avgSpeedKmh, caloriesKcal },
  };
}

function resolveEffectiveWeightSnapshot(
  coverage: MeasurementCoverage | null,
  profileWeightKg: number | null,
): { weightKg: number | null; provenance: string } {
  // Preserve historical client user_profile weight snapshots so later profile
  // edits do not silently rewrite archived workout kcal estimates.
  if (coverage != null) {
    return {
      weightKg: coverage.weight_kg_used,
      provenance: coverage.weight_provenance,
    };
  }
  if (
    profileWeightKg != null && Number.isFinite(profileWeightKg) &&
    profileWeightKg > 0
  ) {
    return {
      weightKg: profileWeightKg,
      provenance: "server_user_profile",
    };
  }
  return {
    weightKg: null,
    provenance: "unavailable",
  };
}

/**
 * Compares a JSONB float against a PostgreSQL `float8` scalar read through text
 * serialization. Stock PostgreSQL (`extra_float_digits = 0`) formats `float8`
 * to 15 significant digits (<= ~5.1e-15 relative rounding), whereas `0` always
 * round-trips exactly.
 */
function matchesPostgresFloat8RoundTrip(
  jsonbValue: number,
  dbValue: unknown,
): boolean {
  if (typeof dbValue !== "number" || !Number.isFinite(dbValue)) return false;
  if (jsonbValue === dbValue) return true;
  if (jsonbValue === 0 || dbValue === 0) return false;
  const maxAbs = Math.max(Math.abs(jsonbValue), Math.abs(dbValue));
  return Math.abs(jsonbValue - dbValue) <= maxAbs * 5e-14;
}

function finitePositive(value: unknown): value is number {
  return typeof value === "number" && Number.isFinite(value) && value > 0;
}

function routeDistanceKm(route: DisplayRoutePoint[][]): number {
  return route.reduce(
    (sum, segment) =>
      sum +
      segment.slice(1).reduce(
        (legs, point, i) => legs + haversineMeters(segment[i], point),
        0,
      ),
    0,
  ) / 1000;
}

// A missing upload is not evidence of an empty workout. Use the existing
// scientific count and explicit step total, if present, to defer publication.
export function incompleteRawEvidence(
  workout: WorkoutRow,
  gps: RawGpsPoint[],
  steps: RawStepInterval[],
): string | null {
  ({ rawGpsPoints: gps, rawStepIntervals: steps } = scopeCheckpointEvidence(workout, gps, steps));
  const boundary = checkpointEvidence(workout);
  if (boundary && (gps.length < boundary.gps.length || steps.length < boundary.steps.length)) {
    return 'awaiting_checkpoint_evidence_upload';
  }
  const claim = objectRecord(workout.client_research_result_json);
  const audit = objectRecord(claim?.audit);
  if (
    !claim || !audit || claim.version !== 1 ||
    claim.session_id !== workout.id
  ) return null;
  const expectedGps = audit.raw_gps_fix_count;
  if (
    typeof expectedGps === "number" && Number.isSafeInteger(expectedGps) &&
    expectedGps > gps.length
  ) return "awaiting_raw_gps_upload";
  const expectedSteps = claim.steps;
  if (
    workout.activity_type.toLowerCase() !== "cycling" &&
    typeof expectedSteps === "number" && Number.isSafeInteger(expectedSteps) &&
    expectedSteps > (audit.motion_validation ? steps.reduce((sum, interval) => {
      const count = Number(interval.steps_count);
      return sum + (Number.isFinite(count) && count > 0 &&
        interval.device_source !== "forestOak_stationary_observational" &&
        interval.device_source !== "xuRunning_observational" ? count : 0);
    }, 0) : resolveSteps(steps, 0))
  ) return "awaiting_raw_step_upload";
  return null;
}

function routeCorroboratedByRaw(
  route: DisplayRoutePoint[][],
  rawPoints: RawGpsPoint[],
  acceptedRoute: DisplayRoutePoint[][],
): boolean {
  const accuracyByTime = new Map(
    rawPoints.map((point) => [Date.parse(point.timestamp), point.accuracy]),
  );
  // Monotone consistency within each *accepted contiguous* raw segment.
  // No client segment may bridge gaps or rejected observations. A reported
  // accuracy radius is only a consistency check, not a confidence interval.
  let rawSegment = 0;
  let offset = 0;
  for (const segment of route) {
    let matched = false;
    for (; rawSegment < acceptedRoute.length; rawSegment++, offset = 0) {
      const raw = acceptedRoute[rawSegment];
      let index = offset;
      for (const point of segment) {
        while (index < raw.length) {
          const observed = raw[index];
          const accuracy = accuracyByTime.get(
            Date.parse(observed.timestamp ?? ""),
          );
          if (
            typeof accuracy === "number" && Number.isFinite(accuracy) &&
            accuracy > 0 && accuracy <= POOR_ACCURACY_METERS &&
            haversineMeters(point, observed) <= accuracy
          ) break;
          index++;
        }
        if (index >= raw.length) break;
      }
      if (index < raw.length) {
        matched = true;
        offset = index;
        break;
      }
    }
    if (!matched) return false;
  }
  return true;
}

function validClientLaps(
  value: unknown,
  distanceKm: number,
  durationSec: number,
): CanonicalMetrics["lapSplits"] {
  if (!Array.isArray(value)) return [];
  const result: CanonicalMetrics["lapSplits"] = [];
  let elapsed = 0;
  let totalDistance = 0;
  for (const item of value) {
    const lap = objectRecord(item);
    if (
      !lap || lap.index !== result.length + 1 ||
      typeof lap.distanceKm !== "number" || !Number.isFinite(lap.distanceKm) ||
      lap.distanceKm <= 0 || lap.distanceKm > 1 ||
      typeof lap.durationSeconds !== "number" ||
      !Number.isInteger(lap.durationSeconds) ||
      lap.durationSeconds <= 0
    ) break;
    if (
      totalDistance + lap.distanceKm > distanceKm + 1e-9 ||
      elapsed + lap.durationSeconds > durationSec
    ) break;
    elapsed += lap.durationSeconds;
    totalDistance += lap.distanceKm;
    result.push({
      index: result.length + 1,
      distanceKm: lap.distanceKm,
      durationSeconds: lap.durationSeconds,
      paceMinPerKm: lap.durationSeconds / 60 / lap.distanceKm,
    });
  }
  return result;
}

function objectRecord(value: unknown): Record<string, unknown> | null {
  return typeof value === "object" && value !== null && !Array.isArray(value)
    ? value as Record<string, unknown>
    : null;
}

function strictDisplayRoute(value: unknown): DisplayRoutePoint[][] | null {
  if (
    !Array.isArray(value) || value.length === 0 ||
    value.some((segment) => !Array.isArray(segment) || segment.length === 0)
  ) {
    return null;
  }
  const parsed = parseClientRoute(value);
  if (
    parsed.length !== value.length ||
    parsed.some((segment, index) => segment.length !== value[index].length) ||
    !parsed.some((segment) => segment.length >= 2)
  ) return null;
  return parsed;
}

function resolveDurationSec(
  workout: WorkoutRow,
  rawGpsPoints: RawGpsPoint[],
): number {
  if (typeof workout.duration_sec === "number" && workout.duration_sec >= 0) {
    return Math.round(workout.duration_sec);
  }

  if (workout.started_at && workout.ended_at) {
    const diffSec =
      (Date.parse(workout.ended_at) - Date.parse(workout.started_at)) / 1000;
    if (Number.isFinite(diffSec) && diffSec >= 0) {
      return Math.round(diffSec);
    }
  }

  if (rawGpsPoints.length >= 2) {
    const diffSec = (Date.parse(rawGpsPoints.at(-1)!.timestamp) -
      Date.parse(rawGpsPoints[0].timestamp)) / 1000;
    if (Number.isFinite(diffSec) && diffSec >= 0) {
      return Math.round(diffSec);
    }
  }

  return 0;
}

function resolveSteps(
  rawStepIntervals: RawStepInterval[],
  fallbackSteps: number | null,
): number {
  const rawSteps = rawStepIntervals.reduce((sum, interval) => {
    if (
      interval.device_source?.endsWith("_observational")
    ) return sum;
    const safeSteps = Number(interval.steps_count);
    return sum + (Number.isFinite(safeSteps) && safeSteps > 0 ? safeSteps : 0);
  }, 0);
  if (rawSteps > 0) return rawSteps;
  return Math.max(0, Math.round(Number(fallbackSteps ?? 0)));
}

function resolveMovingTimeSec(input: {
  persistedMovingTimeSec: number | null;
  durationSec: number;
  mode: string;
  restDurationSec: number;
}): number {
  const persisted = Number(input.persistedMovingTimeSec ?? 0);
  if (
    input.persistedMovingTimeSec != null &&
    Number.isFinite(persisted) && persisted >= 0
  ) {
    return Math.max(0, Math.min(input.durationSec, Math.round(persisted)));
  }

  if (input.mode === "indoor") {
    return input.durationSec;
  }

  return Math.max(
    0,
    Math.min(
      input.durationSec,
      Math.round(input.durationSec - input.restDurationSec),
    ),
  );
}

function isFutureAtReceiptSource(
  deviceSource: string | null | undefined,
): boolean {
  const source = (deviceSource ?? "").toLowerCase();
  return source.endsWith("_future_at_receipt") ||
    source.includes("future_at_receipt");
}

function processRawGpsPoints(rawPoints: RawGpsPoint[], activityType: string, eligibilityOnly = false) {
  // D2 Option 2B ordering:
  // 1. Classify and count _future_at_receipt rows before coordinate
  //    normalization and equal-instant deduplication. Raw archive count
  //    (raw_gps_point_count) stays intact while future captures are excluded
  //    from admissible audit anchors and legs.
  // 2. Preserve recovery markers from all raw rows and record excluded future
  //    timestamps so adjacent admissible points never bridge a cross-gap chord
  //    across an excluded future capture.
  let futureAtReceiptGpsCount = 0;
  const excludedFutureTimeSet = new Set<number>();
  const excludedFutureRecoveryTimeSet = new Set<number>();
  const eligibleRawPoints: RawGpsPoint[] = [];
  for (const point of rawPoints) {
    if (
      point.has_future_at_receipt ||
      isFutureAtReceiptSource(point.device_source)
    ) {
      futureAtReceiptGpsCount += 1;
      const parsedMs = Date.parse(point.timestamp);
      if (Number.isFinite(parsedMs)) {
        excludedFutureTimeSet.add(parsedMs);
        if (
          point.has_future_recovery_at_receipt ||
          (point.device_source ?? "").toLowerCase().includes("recovery")
        ) {
          excludedFutureRecoveryTimeSet.add(parsedMs);
        }
      }
      continue;
    }
    eligibleRawPoints.push(point);
  }
  const excludedFutureTimes = Array.from(excludedFutureTimeSet).sort(
    (a, b) => a - b,
  );
  const interveningExcludedFuture = (prevMs: number, nextMs: number) => {
    let any = false;
    let hadRecovery = false;
    for (const ts of excludedFutureTimes) {
      if (ts <= prevMs) continue;
      if (ts >= nextMs) break;
      any = true;
      if (excludedFutureRecoveryTimeSet.has(ts)) {
        hadRecovery = true;
      }
    }
    return { any, hadRecovery };
  };

  const normalized = eligibleRawPoints
    .map((point) => ({
      timestamp: point.timestamp,
      lat: Number(point.latitude),
      lng: Number(point.longitude),
      accuracy: point.accuracy == null ? null : Number(point.accuracy),
    }))
    .filter((point) =>
      Number.isFinite(Date.parse(point.timestamp)) &&
      Number.isFinite(point.lat) &&
      Number.isFinite(point.lng) &&
      Math.abs(point.lat) <= 90 &&
      Math.abs(point.lng) <= 180
    )
    .sort((a, b) => Date.parse(a.timestamp) - Date.parse(b.timestamp));

  // The database offers timestamp/id order. Preserve the first valid
  // normalized position at each instant, without claiming device arrival order.
  // A recovery flag survives even when its position cannot supply an anchor.
  const recoveryInstants = new Set(
    rawPoints.filter((point) =>
      (point.device_source ?? "").toLowerCase().includes("recovery")
    )
      .map((point) => Date.parse(point.timestamp)).filter(Number.isFinite),
  );
  const unique: typeof normalized = [];
  let equalTimeDuplicateCount = 0;
  let equalTimeConflictCount = 0;
  for (const point of normalized) {
    const first = unique.at(-1);
    if (!first || Date.parse(first.timestamp) !== Date.parse(point.timestamp)) {
      unique.push(point);
    } else if (first.lat === point.lat && first.lng === point.lng) {
      equalTimeDuplicateCount++;
    } else {
      equalTimeConflictCount++;
    }
  }
  const recoveryMarked = (point: typeof normalized[number]) =>
    recoveryInstants.has(Date.parse(point.timestamp));

  const maxSpeedMs = maxExpectedSpeedMs(activityType);
  // Screen the two legs around a cycling fix before auditing whole segments.
  // https://doi.org/10.1111/1365-2656.13610 (point outliers)
  const points = activityType.toLowerCase() === "cycling"
    ? unique.filter((point, index) => {
      const before = unique[index - 1];
      const after = unique[index + 1];
      if (
        !before || !after ||
        [before, point, after].some(recoveryMarked)
      ) return true;

      const beforeMs = Date.parse(before.timestamp);
      const time = Date.parse(point.timestamp);
      const afterMs = Date.parse(after.timestamp);
      if (
        interveningExcludedFuture(beforeMs, time).any ||
        interveningExcludedFuture(time, afterMs).any
      ) return true;

      const incomingSec = (time - beforeMs) / 1000;
      const outgoingSec = (afterMs - time) / 1000;
      const spanSec = incomingSec + outgoingSec;
      if (
        incomingSec <= 0 || outgoingSec <= 0 || spanSec > GAP_THRESHOLD_SEC ||
        averageNullable(before.accuracy, after.accuracy) > MAX_ACCURACY_METERS
      ) return true;

      return haversineMeters(before, point) / incomingSec <= maxSpeedMs ||
        haversineMeters(point, after) / outgoingSec <= maxSpeedMs ||
        haversineMeters(before, after) / spanSec > maxSpeedMs;
    })
    : unique;
  const validLegs: MovementLeg[] = [];
  const filteredRoute: RoutePoint[][] = [];
  let acceptedPointCount = points.length > 0 ? 1 : 0;
  let suspiciousSegmentCount = 0;
  let invalidSegmentCount = 0;
  let droppedSegmentCount = 0;
  let poorAccuracyPointCount = 0;
  let gpsGapCount = 0;
  let gpsGapDurationSec = 0;
  let recoveryBreakCount = 0;
  let futureAtReceiptBreakCount = 0;
  let restDurationSec = 0;
  let validDistanceM = 0;
  let suspiciousDistanceM = 0;
  let invalidDistanceM = 0;
  let restAfterFastDurationSec = 0;
  let lastAuditWasFast = false;

  const rawLegs: MovementLeg[] = [];

  for (let i = 0; i < points.length; i += 1) {
    const point = points[i];
    if ((point.accuracy ?? 0) > POOR_ACCURACY_METERS) {
      poorAccuracyPointCount += 1;
    }

    const routePoint: RoutePoint = {
      lat: point.lat,
      lng: point.lng,
      timestamp: new Date(point.timestamp).toISOString(),
    };

    if (i === 0) continue;

    const prev = points[i - 1];
    const prevRoutePoint = {
      lat: prev.lat,
      lng: prev.lng,
      timestamp: new Date(prev.timestamp).toISOString(),
    };
    const prevMs = Date.parse(prev.timestamp);
    const pointMs = Date.parse(point.timestamp);
    const durationSec = (pointMs - prevMs) / 1000;
    const distanceM = haversineMeters(prev, point);
    const avgAccuracy = averageNullable(prev.accuracy, point.accuracy);
    const speedMs = durationSec > 0
      ? distanceM / durationSec
      : Number.POSITIVE_INFINITY;
    const deviceRequestedBreak = recoveryMarked(point) || recoveryMarked(prev);
    const futureBetween = interveningExcludedFuture(prevMs, pointMs);

    if (!Number.isFinite(durationSec) || durationSec <= 0) {
      droppedSegmentCount += 1;
      continue;
    }

    if (deviceRequestedBreak) {
      recoveryBreakCount += 1;
      if (futureBetween.any) {
        futureAtReceiptBreakCount += 1;
      }
      acceptedPointCount += 1;
      continue;
    }

    if (futureBetween.any) {
      futureAtReceiptBreakCount += 1;
      if (futureBetween.hadRecovery) {
        recoveryBreakCount += 1;
      }
      acceptedPointCount += 1;
      continue;
    }

    if (durationSec > GAP_THRESHOLD_SEC) {
      gpsGapCount += 1;
      gpsGapDurationSec += Math.round(durationSec);
      acceptedPointCount += 1;
      continue;
    }

    if (distanceM < MIN_SEGMENT_DISTANCE_M && speedMs < 0.3) {
      restDurationSec += durationSec;
      acceptedPointCount += 1;
      rawLegs.push({
        from: prevRoutePoint,
        to: routePoint,
        durationSec,
        distanceM: 0,
        avgAccuracy,
        speedMs: 0,
      });
      continue;
    }

    if (
      durationSec > HARD_GAP_THRESHOLD_SEC ||
      avgAccuracy > MAX_ACCURACY_METERS ||
      distanceM < MIN_SEGMENT_DISTANCE_M ||
      speedMs > maxSpeedMs * 1.35
    ) {
      droppedSegmentCount += 1;
      acceptedPointCount += 1;
      continue;
    }

    if (distanceM < 1.0 || speedMs < 0.3) {
      restDurationSec += durationSec;
    }

    acceptedPointCount += 1;
    rawLegs.push({
      from: prevRoutePoint,
      to: routePoint,
      durationSec,
      distanceM,
      avgAccuracy,
      speedMs,
    });
  }

  const segmentAudits = buildSegmentAudits(rawLegs, activityType);
  if (eligibilityOnly) {
    // Pace bands classify intensity, not authenticity. Eligibility uses the
    // existing physical speed screen while canonical measurement is unchanged.
    for (const audit of segmentAudits) {
      if (["pace_too_slow", "pace_too_fast", "speed_too_fast", "suspicious_fast_for_cycling"].includes(audit.reason) &&
          audit.distanceM > 0 && audit.maxSpeedKmh <= maxSpeedMs * 3.6) {
        audit.status = "valid";
        audit.reason = "valid";
      }
    }
  }
  for (const audit of segmentAudits) {
    const isIdleAudit = audit.avgSpeedKmh < 1 ||
      audit.reason === "stationary_or_too_short" ||
      audit.reason === "pace_too_slow";
    if (lastAuditWasFast && isIdleAudit) {
      restAfterFastDurationSec += audit.durationSec;
    }

    if (audit.status === "valid") {
      const segmentLegs = rawLegs.slice(
        Number(audit.features.start_leg_index ?? 0),
        Number(audit.features.end_leg_index ?? -1) + 1,
      );
      validLegs.push(...segmentLegs);
      validDistanceM += audit.distanceM;
      appendValidRouteSegment(filteredRoute, segmentLegs);
      lastAuditWasFast = false;
    } else if (audit.status === "suspicious") {
      suspiciousSegmentCount += 1;
      suspiciousDistanceM += audit.distanceM;
      lastAuditWasFast = audit.reason.includes("fast");
    } else {
      invalidSegmentCount += 1;
      invalidDistanceM += audit.distanceM;
      lastAuditWasFast = lastAuditWasFast && isIdleAudit;
    }
  }

  const speedSamplesKmh = segmentAudits
    .map((audit) => audit.avgSpeedKmh)
    .filter((value) => Number.isFinite(value) && value > 0)
    .sort((a, b) => a - b);
  const totalClassifiedDistanceM = validDistanceM + suspiciousDistanceM +
    invalidDistanceM;
  return {
    acceptedSegments: validLegs,
    stationaryLegs: rawLegs.filter((leg) => leg.distanceM === 0),
    filteredRoute,
    segmentAudits,
    distanceKm: round3(validDistanceM / 1000),
    suspiciousDistanceKm: round3(suspiciousDistanceM / 1000),
    invalidDistanceKm: round3(invalidDistanceM / 1000),
    suspiciousDistanceRatio: totalClassifiedDistanceM > 0
      ? round3(suspiciousDistanceM / totalClassifiedDistanceM)
      : 0,
    restDurationSec: Math.round(restDurationSec >= 60 ? restDurationSec : 0),
    restAfterFastDurationSec,
    acceptedPointCount,
    cyclingSpikePointCount: unique.length - points.length,
    equalTimeDuplicateCount,
    equalTimeConflictCount,
    suspiciousSegmentCount,
    invalidSegmentCount,
    droppedSegmentCount,
    poorAccuracyPointCount,
    gpsGapCount,
    gpsGapDurationSec,
    recoveryBreakCount,
    futureAtReceiptGpsCount,
    futureAtReceiptBreakCount,
    maxSegmentSpeedKmh: speedSamplesKmh.length > 0
      ? round2(Math.max(...speedSamplesKmh))
      : 0,
    medianSegmentSpeedKmh: median(speedSamplesKmh),
  };
}

/**
 * Read-only eligibility evidence: re-use the existing accepted-leg audit.
 * Its geometry is never substituted into canonical recorded metrics. Recover
 * exact capture instants from the raw rows only when the millisecond audit
 * endpoint identifies a single unambiguous stored observation.
 */
function eligibilityReplay(
  points: RawGpsPoint[],
  accepted: MovementLeg[],
  stationary: MovementLeg[],
): ReplayEvidence {
  const byMs = new Map<number, { us: number; point: RawGpsPoint } | null>();
  for (const point of points) {
    const us = utcMicroseconds(point.timestamp);
    if (us === null) return { edges: null };
    const ms = Date.parse(point.timestamp);
    // A real table row is uniquely identified by its primary key. Two
    // distinct rows at the same millisecond must not be collapsed even if
    // PostgREST's float rendering happens to make their coordinates equal.
    if (!Number.isSafeInteger(point.id) || point.id! <= 0) {
      byMs.set(ms, null);
      continue;
    }
    const prior = byMs.get(ms);
    if (prior === null) continue;
    if (prior && (prior.us !== us || prior.point.id !== point.id ||
        prior.point.latitude !== point.latitude ||
        prior.point.longitude !== point.longitude ||
        prior.point.accuracy !== point.accuracy ||
        prior.point.is_mocked !== point.is_mocked ||
        prior.point.has_future_at_receipt !== point.has_future_at_receipt ||
        prior.point.has_future_recovery_at_receipt !== point.has_future_recovery_at_receipt ||
        prior.point.device_source !== point.device_source ||
        prior.point.received_at !== point.received_at)) {
      byMs.set(ms, null);
    } else if (!prior) {
      byMs.set(ms, { us, point });
    }
  }
  const endpoint = (point: RoutePoint) => {
    const value = byMs.get(Date.parse(point.timestamp));
    if (!value || Number(value.point.latitude) !== point.lat ||
        Number(value.point.longitude) !== point.lng) return null;
    const raw = value.point;
    const receipt = utcMicroseconds(raw.received_at);
    if (raw.is_mocked !== false || receipt === null || receipt < value.us ||
        raw.has_future_at_receipt || raw.has_future_recovery_at_receipt ||
        raw.accuracy === null || !Number.isFinite(raw.accuracy) ||
        raw.accuracy <= 0 || raw.accuracy > MAX_ACCURACY_METERS) return null;
    return value.us;
  };
  const edges: NonNullable<ReplayEvidence["edges"]> = [];
  for (const leg of accepted) {
    if (leg.distanceM <= 0) continue;
    const startUs = endpoint(leg.from);
    const endUs = endpoint(leg.to);
    if (startUs === null || endUs === null || endUs <= startUs ||
        endUs - startUs > GAP_THRESHOLD_SEC * 1_000_000) {
      return { edges: null };
    }
    edges.push({ startUs, endUs, distanceM: leg.distanceM });
  }
  const stationarySpans = [];
  for (const leg of stationary) {
    const startUs = endpoint(leg.from);
    const endUs = endpoint(leg.to);
    if (startUs !== null && endUs !== null && endUs > startUs &&
        endUs - startUs <= GAP_THRESHOLD_SEC * 1_000_000) {
      stationarySpans.push({ startUs, endUs });
    }
  }
  return { edges, stationarySpans };
}

/** The same pure eligibility entry point is used in the worker and tests. */
export function evaluateWorkoutCredit(
  workout: WorkoutRow,
  rawGpsPoints: RawGpsPoint[],
  rawStepIntervals: RawStepInterval[],
  metrics: CanonicalMetrics,
) {
  ({ rawGpsPoints, rawStepIntervals } = scopeCheckpointEvidence(workout, rawGpsPoints, rawStepIntervals));
  const claim = objectRecord(workout.client_research_result_json);
  const claimAudit = objectRecord(claim?.audit);
  const coverage = objectRecord(metrics.routeMatchMetricsJson.coverage);
  const reconciliation = objectRecord(
    metrics.routeMatchMetricsJson.client_scientific_reconciliation,
  );
  const independent = rawGpsPoints.length >= 2 && workout.mode === "outdoor"
    ? processRawGpsPoints(rawGpsPoints, workout.activity_type, true)
    : null;
  // A retained client snapshot is not itself evidence of physical movement.
  // Only the already-validated adaptive canonical branch exposes this ledger;
  // the raw replay must independently match each positive edge.
  const snapshot = reconciliation?.reason ===
      "adaptive_canonical_integrity_preserved_physical_unverified"
    ? metrics.routeMatchMetricsJson.adaptive_tracking
    : null;
  const expected = claimAudit?.raw_gps_fix_count;
  const complete = typeof expected === "number" &&
    Number.isSafeInteger(expected) && expected === rawGpsPoints.length;
  const recorded = claim?.distance_km;
  const sameRecorded = typeof recorded === "number" &&
    matchesPostgresFloat8RoundTrip(recorded, metrics.distanceKm);
  const eligibilityInput: Parameters<typeof assessAchievementEligibility>[0] = {
    activityType: workout.activity_type,
    mode: workout.mode,
    startedAt: workout.started_at,
    endedAt: workout.ended_at,
    recordedDistanceKm: metrics.distanceKm,
    recordedDurationSec: metrics.durationSec,
    recordedSteps: metrics.steps,
    canonicalCaloriesKcal: metrics.caloriesKcal,
    rawGpsCount: rawGpsPoints.length,
    rawSteps: rawStepIntervals,
    segments: independent?.segmentAudits ?? [],
    measurementCoverage: coverage,
    droppedSegmentCount: independent?.droppedSegmentCount,
    rawGpsExpectedCount: typeof expected === "number" ? expected : null,
    rawStepExpectedCount: typeof claim?.steps === "number" ? claim.steps : null,
    scientificReconciliation: reconciliation,
    adaptiveSnapshot: complete && sameRecorded ? snapshot : null,
  };
  if (independent && claimAudit?.gps_algorithm === GPS_LEDGER_ALGORITHM) {
    const attempts = [];
    let lastDecision;
    let discrepancyDecision;
    for (const candidate of replayGpsEligibilityModes(rawGpsPoints,
      workout.activity_type, workout.started_at, workout.ended_at)) {
      const decision = assessAchievementEligibility({ ...eligibilityInput, replay: candidate.replay });
      if (decision.status === "valid") {
        decision.evidence.replay_mode = candidate.mode;
        return decision;
      }
      attempts.push({ mode: candidate.mode, reasons: decision.reasons });
      if (decision.reasons.includes("aligned_gps_distance_discrepancy")) discrepancyDecision ??= decision;
      lastDecision = decision;
    }
    // Prefer a complete-identity distance forgery diagnostic over a different
    // build's missing edges. This affects rejection reasons only, never credit.
    lastDecision = discrepancyDecision ?? lastDecision;
    lastDecision!.evidence.replay_mode = null;
    lastDecision!.evidence.replay_attempts = attempts;
    return lastDecision!;
  }
  return assessAchievementEligibility({ ...eligibilityInput,
    replay: independent ? eligibilityReplay(rawGpsPoints, independent.acceptedSegments,
      independent.stationaryLegs) : undefined });
}

function buildSegmentAudits(
  legs: MovementLeg[],
  activityType: string,
): SegmentAuditRow[] {
  const audits: SegmentAuditRow[] = [];
  let bucket: MovementLeg[] = [];
  let bucketDistanceM = 0;
  let bucketDurationSec = 0;
  let bucketStartLegIndex = 0;

  for (let i = 0; i < legs.length; i += 1) {
    const leg = legs[i];
    if (
      bucket.length > 0 && bucket.at(-1)!.to.timestamp !== leg.from.timestamp
    ) {
      audits.push(classifySegmentAudit({
        legs: bucket,
        activityType,
        segmentIndex: audits.length,
        startLegIndex: bucketStartLegIndex,
        endLegIndex: i - 1,
      }));
      bucket = [];
      bucketDistanceM = 0;
      bucketDurationSec = 0;
    }
    if (bucket.length === 0) bucketStartLegIndex = i;

    bucket.push(leg);
    bucketDistanceM += leg.distanceM;
    bucketDurationSec += leg.durationSec;

    if (bucketDistanceM >= 100 || bucketDurationSec >= 30) {
      audits.push(classifySegmentAudit({
        legs: bucket,
        activityType,
        segmentIndex: audits.length,
        startLegIndex: bucketStartLegIndex,
        endLegIndex: i,
      }));
      bucket = [];
      bucketDistanceM = 0;
      bucketDurationSec = 0;
    }
  }

  if (bucket.length > 0) {
    audits.push(classifySegmentAudit({
      legs: bucket,
      activityType,
      segmentIndex: audits.length,
      startLegIndex: bucketStartLegIndex,
      endLegIndex: legs.length - 1,
    }));
  }

  return audits;
}

function classifySegmentAudit(input: {
  legs: MovementLeg[];
  activityType: string;
  segmentIndex: number;
  startLegIndex: number;
  endLegIndex: number;
}): SegmentAuditRow {
  const distanceM = input.legs.reduce((sum, leg) => sum + leg.distanceM, 0);
  const durationSec = input.legs.reduce((sum, leg) => sum + leg.durationSec, 0);
  const avgSpeedKmh = durationSec > 0 ? (distanceM / durationSec) * 3.6 : 0;
  const maxSpeedKmh = input.legs.reduce(
    (max, leg) => Math.max(max, leg.speedMs * 3.6),
    0,
  );
  const avgAccuracyM = averageNumbers(input.legs.map((leg) => leg.avgAccuracy));
  const paceSecPerKm = distanceM > 0 ? durationSec / (distanceM / 1000) : null;
  const thresholds = segmentThresholdForActivity(input.activityType);
  let status: "valid" | "suspicious" | "invalid" = "valid";
  let reason = "valid";

  if (distanceM < MIN_SEGMENT_DISTANCE_M) {
    status = "invalid";
    reason = "stationary_or_too_short";
  } else if ((avgAccuracyM ?? 0) > MAX_ACCURACY_METERS) {
    status = "invalid";
    reason = "low_gps_accuracy";
  } else if (
    paceSecPerKm != null && paceSecPerKm < thresholds.minPaceSecPerKm
  ) {
    status = "suspicious";
    reason = input.activityType.toLowerCase() === "cycling"
      ? "suspicious_fast_for_cycling"
      : "pace_too_fast";
  } else if (maxSpeedKmh > thresholds.maxSpeedKmh) {
    status = "suspicious";
    reason = input.activityType.toLowerCase() === "cycling"
      ? "suspicious_fast_for_cycling"
      : "speed_too_fast";
  } else if (
    paceSecPerKm != null && paceSecPerKm > thresholds.maxPaceSecPerKm
  ) {
    status = "invalid";
    reason = "pace_too_slow";
  }

  const first = input.legs[0];
  const last = input.legs.at(-1)!;
  return {
    segmentIndex: input.segmentIndex,
    startedAt: first.from.timestamp,
    endedAt: last.to.timestamp,
    durationSec: Math.max(0, Math.round(durationSec)),
    distanceM: round2(distanceM),
    paceSecPerKm: paceSecPerKm == null ? null : round2(paceSecPerKm),
    avgSpeedKmh: round2(avgSpeedKmh),
    maxSpeedKmh: round2(maxSpeedKmh),
    avgAccuracyM: avgAccuracyM == null ? null : round2(avgAccuracyM),
    status,
    reason,
    features: {
      activity_type: input.activityType,
      start_leg_index: input.startLegIndex,
      end_leg_index: input.endLegIndex,
      leg_count: input.legs.length,
      min_pace_sec_per_km: thresholds.minPaceSecPerKm,
      max_pace_sec_per_km: thresholds.maxPaceSecPerKm,
      max_speed_kmh_threshold: thresholds.maxSpeedKmh,
    },
  };
}

function segmentThresholdForActivity(activityType: string) {
  switch (activityType.toLowerCase()) {
    case "cycling":
      return {
        minPaceSecPerKm: 180,
        maxPaceSecPerKm: 900,
        // The 20 m/s cycling GPS screening threshold is documented in
        // Bergman and Oksanen, section 2.1 (doi:10.1111/tgis.12192).
        maxSpeedKmh: maxExpectedSpeedMs(activityType) * 3.6,
      };
    case "walking":
      return {
        minPaceSecPerKm: 300,
        maxPaceSecPerKm: 1800,
        maxSpeedKmh: 9,
      };
    case "hiking":
      return {
        minPaceSecPerKm: 240,
        maxPaceSecPerKm: 2400,
        maxSpeedKmh: 12,
      };
    case "running":
    default:
      return {
        minPaceSecPerKm: 150,
        maxPaceSecPerKm: 720,
        maxSpeedKmh: 24,
      };
  }
}

function appendValidRouteSegment(
  filteredRoute: RoutePoint[][],
  legs: MovementLeg[],
) {
  if (legs.length === 0) return;
  const route = [legs[0].from, ...legs.map((leg) => leg.to)];
  const previous = filteredRoute.at(-1);
  if (previous?.at(-1)?.timestamp === route[0].timestamp) {
    previous!.push(...route.slice(1));
  } else if (route.length >= 2) filteredRoute.push(route);
}

function buildLapSplits(segments: CandidateSegment[]) {
  const splits: Array<{
    index: number;
    distanceKm: number;
    durationSeconds: number;
    paceMinPerKm: number;
  }> = [];
  let cumulativeDistanceM = 0;
  let cumulativeDurationSec = 0;
  let splitStartDistanceM = 0;
  let splitStartDurationSec = 0;
  let nextLapBoundaryM = 1000;
  let lapIndex = 1;

  for (const segment of segments) {
    cumulativeDistanceM += segment.distanceM;
    cumulativeDurationSec += segment.durationSec;

    while (cumulativeDistanceM >= nextLapBoundaryM) {
      const lapDurationSec = Math.max(
        1,
        Math.round(cumulativeDurationSec - splitStartDurationSec),
      );
      splits.push({
        index: lapIndex,
        distanceKm: 1,
        durationSeconds: lapDurationSec,
        paceMinPerKm: round2(lapDurationSec / 60),
      });
      splitStartDistanceM = nextLapBoundaryM;
      splitStartDurationSec = cumulativeDurationSec;
      nextLapBoundaryM += 1000;
      lapIndex += 1;
    }
  }

  const trailingDistanceKm = (cumulativeDistanceM - splitStartDistanceM) / 1000;
  const trailingDurationSec = cumulativeDurationSec - splitStartDurationSec;
  if (trailingDistanceKm >= 0.25 && trailingDurationSec > 0) {
    splits.push({
      index: lapIndex,
      distanceKm: round2(trailingDistanceKm),
      durationSeconds: Math.round(trailingDurationSec),
      paceMinPerKm: round2((trailingDurationSec / 60) / trailingDistanceKm),
    });
  }

  return splits;
}

function computeDataQualityScore(input: {
  rawPointCount: number;
  acceptedPointCount: number;
  suspiciousSegmentCount: number;
  droppedSegmentCount: number;
  invalidSegmentCount: number;
  gpsGapCount: number;
  poorAccuracyPointCount: number;
}): number {
  if (input.rawPointCount === 0) return 35;

  const acceptanceRatio = input.acceptedPointCount / input.rawPointCount;
  let score = 100;
  score -= (1 - acceptanceRatio) * 35;
  score -= input.suspiciousSegmentCount * 3.5;
  score -= input.droppedSegmentCount * 4.5;
  score -= input.invalidSegmentCount * 6.5;
  score -= input.gpsGapCount * 6;
  score -= (input.poorAccuracyPointCount / input.rawPointCount) * 15;
  return round2(Math.max(0, Math.min(100, score)));
}

function resolveCaloriesKcal(input: {
  activityType: string;
  weightKg: number | null;
  distanceKm: number;
  activeSeconds: number;
  fallbackCalories: number | null;
}): number {
  const distanceKm = sanitizeNonNegative(input.distanceKm);
  const speedKmh = input.activeSeconds > 0
    ? distanceKm / (input.activeSeconds / 3600)
    : 0;
  const entry = compendiumDistanceMet(input.activityType, speedKmh);
  if (!entry) return Math.round(sanitizeNonNegative(input.fallbackCalories));
  if (distanceKm <= 0 || input.activeSeconds <= 0) return 0;
  if (
    !input.weightKg || !Number.isFinite(input.weightKg) || input.weightKg <= 0
  ) {
    return Math.round(sanitizeNonNegative(input.fallbackCalories));
  }
  return Math.round(entry.met * input.weightKg * input.activeSeconds / 3600);
}

function maxExpectedSpeedMs(activityType: string): number {
  switch (activityType.toLowerCase()) {
    case "walking":
      return 3.0;
    case "hiking":
      return 2.7;
    case "running":
      return 7.2;
    case "cycling":
      return 20;
    default:
      return 8;
  }
}

function averageNullable(a: number | null, b: number | null): number {
  if (a == null && b == null) return 0;
  if (a == null) return b ?? 0;
  if (b == null) return a;
  return (a + b) / 2;
}

function averageNumbers(values: number[]): number | null {
  const safe = values.filter((value) => Number.isFinite(value));
  if (safe.length === 0) return null;
  return safe.reduce((sum, value) => sum + value, 0) / safe.length;
}

function median(values: number[]): number {
  if (values.length === 0) return 0;
  const middle = Math.floor(values.length / 2);
  if (values.length % 2 === 1) return round2(values[middle]);
  return round2((values[middle - 1] + values[middle]) / 2);
}

function sanitizeNonNegative(value: number | null | undefined): number {
  const safe = Number(value ?? 0);
  if (!Number.isFinite(safe) || safe < 0) return 0;
  return safe;
}

export function haversineMeters(
  a: { lat: number; lng: number },
  b: { lat: number; lng: number },
): number {
  const toRadians = (degrees: number) => (degrees * Math.PI) / 180;
  // Same spherical convention as geolocator_platform_interface 4.2.8 on Dart.
  // This is WGS84's semi-major radius used as a sphere, not ellipsoidal distance.
  const earthRadiusMeters = 6378137;
  const dLat = toRadians(b.lat - a.lat);
  const dLng = toRadians(b.lng - a.lng);
  const lat1 = toRadians(a.lat);
  const lat2 = toRadians(b.lat);
  const hav = Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.sin(dLng / 2) * Math.sin(dLng / 2) * Math.cos(lat1) * Math.cos(lat2);
  const boundedHav = Math.max(0, Math.min(1, hav));
  const c = 2 * Math.atan2(Math.sqrt(boundedHav), Math.sqrt(1 - boundedHav));
  return earthRadiusMeters * c;
}

function round2(value: number): number {
  return Math.round(value * 100) / 100;
}

function round3(value: number): number {
  return Math.round(value * 1000) / 1000;
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: corsHeaders,
  });
}
