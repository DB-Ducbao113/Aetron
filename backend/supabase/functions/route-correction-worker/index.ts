// @deno-types="https://esm.sh/@supabase/supabase-js@2.105.1"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.105.1";
import { authorizedWorkoutDispatcher } from "../_shared/workout_dispatch_auth.ts";

type RouteMatchResult = {
  matchedRoute: never[];
  status: "match_failed_fallback_filtered";
  confidence: number;
  distanceSource: "filtered";
  matchedDistanceKm: null;
  metrics: Record<string, unknown>;
};

type ProcessingJobRow = {
  id: string;
  workout_id: string;
  attempt_count: number | null;
  dispatch_nonce: string;
};

type WorkoutRouteRow = {
  processing_status: string;
  metrics_version: number;
  client_research_result_json?: unknown;
  filtered_route_json: unknown;
  distance_km: number | null;
  route_match_metrics_json: Record<string, unknown> | null;
};

type SupabaseAdminClient = any;

const ROUTE_CORRECTION_JOB_TYPE = "route_correction_finalize";
const MAX_ATTEMPTS = 3;

const corsHeaders = {
  "Content-Type": "application/json",
};

if (import.meta.main) Deno.serve(handleRequest);

async function handleRequest(req: Request): Promise<Response> {
  try {
    if (req.method !== "POST") {
      return json({ error: "Method not allowed" }, 405);
    }

    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ??
      Deno.env.get("AETRON_SERVICE_ROLE_KEY");
    const payload = await authorizedWorkoutDispatcher(
      req, "route-correction-worker", Deno.env.get("AETRON_WORKER_DISPATCH_SECRET"),
    );
    if (!payload) {
      return json({ error: "Unauthorized" }, 401);
    }
    if (!serviceRoleKey) return json({ error: "Worker unavailable" }, 503);

    const { workout_id: workoutId, job_id: jobId, dispatch_nonce: dispatchNonce } = payload;

    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      serviceRoleKey,
    );

    const job = await fetchQueuedJob(supabase, { workoutId, jobId, dispatchNonce });
    if (!job) {
      return json({ status: "noop", reason: "job_not_found" });
    }

    const workout = await fetchWorkout(supabase, job.workout_id);
    if (!workout) {
      await failJob(supabase, job.id, "workout_not_found");
      return json({ status: "failed", reason: "workout_not_found" }, 404);
    }
    // The dispatcher is not the only caller. Check dependency even for
    // direct requests and a deterministic job that exhausted its retries.
    const { data: finalizeJob, error: finalizeError } = await supabase
      .from("workout_processing_jobs").select("id, status")
      .eq("workout_id", job.workout_id)
      .eq("job_type", "deterministic_finalize")
      .order("created_at", { ascending: false })
      .order("id", { ascending: false })
      .limit(1).maybeSingle();
    if (finalizeError) throw finalizeError;
    if (!routeCorrectionReady(workout, finalizeJob?.status)) {
      return json({
        status: "deferred",
        reason: "deterministic_finalize_not_completed",
      });
    }
    if (!await markJobStarted(supabase, job)) {
      return json({ status: "noop", reason: "job_already_claimed" });
    }

    const reconciliation = workout.route_match_metrics_json
      ?.client_scientific_reconciliation;
    if (
      workout.client_research_result_json != null ||
      reconciliation != null
    ) {
      await completeJob(supabase, job.id);
      return json({
        status: "completed",
        reason: "scientific_server_audit_preserved",
      });
    }

    // No verified map-matching adapter exists. Keep filtered geometry and
    // measured distance; an identity stub cannot provide matching evidence.
    const result = fallbackResult("no_verified_route_matching_adapter");
    await persistRouteMatchResult(
      supabase,
      job.workout_id,
      result,
      workout.route_match_metrics_json,
    );
    await completeJob(supabase, job.id);
    return json({
      status: "completed",
      workout_id: job.workout_id,
      job_id: job.id,
      result,
    });
  } catch (error) {
    console.error("[route-correction-worker] fatal error", error);
    return json(
      {
        error: error instanceof Error ? error.message : "Internal error",
      },
      500,
    );
  }
}

export function routeCorrectionReady(
  workout: Pick<WorkoutRouteRow, "processing_status" | "metrics_version">,
  latestFinalizeStatus: string | undefined,
): boolean {
  return workout.processing_status === "client_finalized" &&
    workout.metrics_version >= 2 && latestFinalizeStatus === "completed";
}

export function routeMatchingAvailable(_provider: string): boolean {
  // Compatibility capability query: no verified adapter is implemented.
  return false;
}

async function fetchQueuedJob(
  supabase: SupabaseAdminClient,
  input: { workoutId: string; jobId: string; dispatchNonce: string },
): Promise<ProcessingJobRow | null> {
  const query = supabase
    .from("workout_processing_jobs")
    .select("*")
    .eq("job_type", ROUTE_CORRECTION_JOB_TYPE)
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
): Promise<WorkoutRouteRow | null> {
  const { data, error } = await supabase
    .from("workout_sessions")
    .select("*")
    .eq("id", workoutId)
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
      dispatch_nonce: null,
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

async function completeJob(
  supabase: SupabaseAdminClient,
  jobId: string,
) {
  const { error } = await supabase
    .from("workout_processing_jobs")
    .update({
      status: "completed",
      finished_at: new Date().toISOString(),
      error_message: null,
    })
    .eq("id", jobId);
  if (error) throw error;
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

async function persistRouteMatchResult(
  supabase: SupabaseAdminClient,
  workoutId: string,
  result: RouteMatchResult,
  existingMetrics: Record<string, unknown> | null,
) {
  const { error } = await supabase
    .from("workout_sessions")
    .update({
      matched_route_json: result.matchedRoute,
      route_match_status: result.status,
      route_match_confidence: result.confidence,
      route_distance_source: result.distanceSource,
      matched_distance_km: result.matchedDistanceKm,
      route_match_metrics_json: { ...existingMetrics, ...result.metrics },
    })
    .eq("id", workoutId);
  if (error) throw error;
}

function fallbackResult(
  reason: string,
  extraMetrics: Record<string, unknown> = {},
): RouteMatchResult {
  return {
    matchedRoute: [],
    status: "match_failed_fallback_filtered",
    confidence: 0,
    distanceSource: "filtered",
    matchedDistanceKm: null,
    metrics: {
      reason,
      ...extraMetrics,
    },
  };
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: corsHeaders,
  });
}
