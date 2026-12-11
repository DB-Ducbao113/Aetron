import {
  computeCanonicalMetrics,
  createWorkerHandler,
  handleRequest,
} from "./index.ts";
import { validateAdaptiveCanonical } from "./adaptive_canonical_contract.ts";
import { extractMeasurementCoverage } from "../_shared/measurement_coverage_contract.ts";
import { AdaptiveCanonicalInvalid } from "./adaptive_canonical_invalid.ts";

Deno.test("all three canonical rejection sites produce the trusted type", async () => {
  const fixtures = JSON.parse(
    await Deno.readTextFile(
      new URL(
        "../../../../test/fixtures/adaptive_canonical_dart.json",
        import.meta.url,
      ),
    ),
  );
  for (
    const site of ["validator", "malformed coverage", "coverage disagreement"]
  ) {
    const workout = structuredClone(fixtures[0].workout);
    const claim = workout.client_research_result_json;
    if (site === "validator") {
      claim.audit.adaptive_tracking.session_id = "other";
    }
    if (site === "malformed coverage") claim.coverage = "invalid";
    if (site === "coverage disagreement") {
      claim.coverage.manual_paused_ms += 1;
      claim.audit.coverage = structuredClone(claim.coverage);
    }
    if (site !== "validator" && !validateAdaptiveCanonical(workout)) {
      throw new Error("adaptive prerequisite");
    }
    if (
      site === "coverage disagreement" &&
      (extractMeasurementCoverage(claim).status !== "valid" ||
        extractMeasurementCoverage(claim.audit).status !== "valid")
    ) throw new Error("coverage prerequisite");
    if (site === "validator") {
      try {
        validateAdaptiveCanonical(workout);
        throw new Error("validator accepted");
      } catch (error) {
        if (!(error instanceof AdaptiveCanonicalInvalid)) throw error;
      }
    }
    try {
      computeCanonicalMetrics({
        workout,
        rawGpsPoints: [],
        rawStepIntervals: [],
        userProfile: null,
      });
      throw new Error(`site did not reject: ${site}`);
    } catch (error) {
      if (
        !(error instanceof AdaptiveCanonicalInvalid) ||
        error.message !== "ADAPTIVE_CANONICAL_INVALID"
      ) throw error;
    }
  }
  if (
    new Error("ADAPTIVE_CANONICAL_INVALID") instanceof AdaptiveCanonicalInvalid
  ) throw new Error("forged type accepted");
});

const jobId = "00000000-0000-0000-0000-000000000001";
const workoutId = "00000000-0000-0000-0000-000000000002";
const nonce = "00000000-0000-0000-0000-000000000003";
const secret = "synthetic-dispatch-secret-for-testing-only";

async function request() {
  const timestamp = String(Math.floor(Date.now() / 1000));
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const message = [
    "deterministic-finalize-worker",
    jobId,
    workoutId,
    nonce,
    timestamp,
  ].join("\n");
  const signature = [
    ...new Uint8Array(
      await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(message)),
    ),
  ].map((v) => v.toString(16).padStart(2, "0")).join("");
  return new Request("http://worker/", {
    method: "POST",
    headers: {
      "X-Aetron-Worker-Timestamp": timestamp,
      "X-Aetron-Worker-Signature": signature,
    },
    body: JSON.stringify({
      job_id: jobId,
      workout_id: workoutId,
      dispatch_nonce: nonce,
    }),
  });
}

for (
  const scenario of [
    {
      name: "typed invalid",
      failure: "typed",
      attempt: 0,
      outcome: "failed",
      status: 200,
      reason: "ADAPTIVE_CANONICAL_INVALID",
      exhausted: true,
    },
    {
      name: "incomplete evidence",
      failure: "incomplete",
      attempt: 0,
      outcome: "deferred",
      status: 200,
      reason: "awaiting_raw_gps_upload",
      exhausted: false,
    },
    {
      name: "legacy success",
      failure: "success",
      attempt: 0,
      outcome: "completed",
      status: 200,
      reason: "completed",
      exhausted: false,
    },
    {
      name: "GPS first attempt",
      failure: "raw_gps_points_for_audit",
      attempt: 0,
      outcome: "deferred",
      status: 200,
      reason: "processing_error",
      exhausted: false,
    },
    {
      name: "forged invalid text",
      failure: "raw_gps_points_for_audit",
      attempt: 0,
      outcome: "deferred",
      status: 200,
      reason: "processing_error",
      exhausted: false,
    },
    {
      name: "steps second attempt",
      failure: "raw_step_intervals",
      attempt: 1,
      outcome: "deferred",
      status: 200,
      reason: "processing_error",
      exhausted: false,
    },
    {
      name: "profile third attempt",
      failure: "user_profiles",
      attempt: 2,
      outcome: "failed",
      status: 200,
      reason: "processing_error",
      exhausted: true,
    },
    ...["stale_claim", "not_running", "not_found", "stale_requeued"].map((
      outcome,
    ) => ({
      name: outcome,
      failure: "raw_gps_points_for_audit",
      attempt: 0,
      outcome,
      status: 200,
      reason: outcome === "stale_requeued"
        ? "new_raw_evidence_requires_replay"
        : outcome,
      exhausted: false,
    })),
    {
      name: "unexpected finish",
      failure: "raw_gps_points_for_audit",
      attempt: 0,
      outcome: "surprise",
      status: 500,
      reason: "processing_unavailable",
      exhausted: false,
    },
    {
      name: "finish error",
      failure: "raw_gps_points_for_audit",
      attempt: 0,
      outcome: "error",
      status: 500,
      reason: "processing_unavailable",
      exhausted: false,
    },
    {
      name: "finish timeout",
      failure: "raw_gps_points_for_audit",
      attempt: 0,
      outcome: "timeout",
      status: 500,
      reason: "processing_unavailable",
      exhausted: false,
    },
    ...["success", "incomplete"].flatMap((failure) =>
      ["error", "timeout", "surprise"].map((outcome) => ({
        name: `${failure} ${outcome}`,
        failure,
        attempt: 0,
        outcome,
        status: 500,
        reason: "processing_unavailable",
        exhausted: false,
      }))
    ),
    ...["compute", "evaluate", "prepare", "forged"].flatMap((stage) =>
      [0, 1, 2].map((attempt) => ({
        name: `${stage} attempt ${attempt + 1}`,
        failure: `stage_${stage}`,
        attempt,
        outcome: attempt === 2 ? "failed" : "deferred",
        status: 200,
        reason: "processing_error",
        exhausted: attempt === 2,
      }))
    ),
    {
      name: "response serialization",
      failure: "response",
      attempt: 0,
      outcome: "completed",
      status: 500,
      reason: "processing_unavailable",
      exhausted: false,
    },
    {
      name: "claim uncertain after modeled write",
      failure: "claim_after",
      attempt: 0,
      outcome: "deferred",
      status: 500,
      reason: "processing_unavailable",
      exhausted: false,
    },
    {
      name: "claim uncertain",
      failure: "claim",
      attempt: 0,
      outcome: "deferred",
      status: 500,
      reason: "processing_unavailable",
      exhausted: false,
    },
  ]
) {
  Deno.test(`fenced lifecycle: ${scenario.name}`, async () => {
    const oldFetch = globalThis.fetch;
    const oldError = console.error;
    const oldStringify = JSON.stringify;
    let modeledCommitted = false;
    let modeledClaimed = false;
    let patches = 0;
    const events: unknown[] = [];
    console.error = (...args: unknown[]) => {
      events.push(args);
    };
    const previous = [
      "SUPABASE_URL",
      "SUPABASE_SERVICE_ROLE_KEY",
      "AETRON_WORKER_DISPATCH_SECRET",
    ].map((name) => Deno.env.get(name));
    Deno.env.set("SUPABASE_URL", "http://synthetic.invalid");
    Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "synthetic-key");
    Deno.env.set("AETRON_WORKER_DISPATCH_SECRET", secret);
    const finishes: unknown[] = [];
    globalThis.fetch = async (input, init) => {
      const url = new URL(input instanceof Request ? input.url : String(input));
      const method = init?.method ??
        (input instanceof Request ? input.method : "GET");
      let result: unknown;
      if (url.pathname.endsWith("/workout_processing_jobs")) {
        if (method === "PATCH") patches++;
        if (method === "PATCH" && scenario.failure === "claim_after") {
          modeledClaimed = true;
        }
        if (
          method === "PATCH" &&
          (scenario.failure === "claim" || scenario.failure === "claim_after")
        ) throw new Error("SENSITIVE_MARKER");
        result = method === "PATCH" ? { id: jobId } : {
          id: jobId,
          workout_id: workoutId,
          attempt_count: scenario.attempt,
          dispatch_nonce: nonce,
        };
      } else if (url.pathname.endsWith("/workout_sessions")) {
        result = {
          id: workoutId,
          user_id: "synthetic",
          activity_type: "walking",
          mode: "outdoor",
          started_at: "2026-01-01T00:00:00Z",
          ended_at: "2026-01-01T00:01:00Z",
          achievement_raw_revision: 7,
          client_research_result_json: scenario.failure === "typed"
            ? {
              version: 1,
              session_id: workoutId,
              audit: { adaptive_tracking: {} },
            }
            : scenario.failure === "incomplete"
            ? {
              version: 1,
              session_id: workoutId,
              audit: { raw_gps_fix_count: 1 },
            }
            : null,
        };
      } else if (url.pathname.endsWith(`/${scenario.failure}`)) {
        return new Response(
          JSON.stringify({
            message: scenario.name === "forged invalid text"
              ? "ADAPTIVE_CANONICAL_INVALID"
              : "SENSITIVE_MARKER",
          }),
          {
            status: 500,
            headers: { "Content-Type": "application/json" },
          },
        );
      } else if (
        url.pathname.endsWith("/rpc/finish_workout_eligibility_processing")
      ) {
        finishes.push(JSON.parse(String(init?.body)));
        if (scenario.outcome === "error") {
          return new Response(JSON.stringify({ message: "SENSITIVE_MARKER" }), {
            status: 500,
            headers: { "Content-Type": "application/json" },
          });
        }
        if (scenario.outcome === "timeout") throw new Error("SENSITIVE_MARKER");
        result = scenario.outcome;
        if (scenario.outcome === "completed") modeledCommitted = true;
      } else {
        result = url.pathname.endsWith("/user_profiles") ? null : [];
      }
      return new Response(JSON.stringify(result), {
        status: 200,
        headers: { "Content-Type": "application/json" },
      });
    };
    try {
      const signed = await request();
      if (scenario.failure === "response") {
        JSON.stringify = ((value: unknown, ...rest: unknown[]) => {
          if (
            value && typeof value === "object" &&
            (value as Record<string, unknown>).status === "completed" &&
            (value as Record<string, unknown>).workout_id === workoutId
          ) throw new Error("SENSITIVE_MARKER");
          return (oldStringify as (...args: unknown[]) => string)(
            value,
            ...rest,
          );
        }) as typeof JSON.stringify;
      }
      const throwingStage = () => {
        throw new Error(
          scenario.failure === "stage_forged"
            ? "ADAPTIVE_CANONICAL_INVALID"
            : "SENSITIVE_MARKER",
        );
      };
      const stage = scenario.failure.replace("stage_", "");
      const handler = scenario.failure.startsWith("stage_")
        ? createWorkerHandler({
          [stage === "forged" ? "compute" : stage]: throwingStage,
        })
        : handleRequest;
      const response = await handler(signed);
      JSON.stringify = oldStringify;
      if (scenario.failure === "response" && !modeledCommitted) {
        throw new Error("finish not modeled committed");
      }
      const body = await response.text();
      const decoded = JSON.parse(body);
      if (
        response.status !== scenario.status ||
        (decoded.reason ?? decoded.error ?? decoded.status) !== scenario.reason
      ) throw new Error(`unexpected response ${response.status} ${body}`);
      if (
        body.includes("SENSITIVE_MARKER") ||
        JSON.stringify(events).includes("SENSITIVE_MARKER")
      ) throw new Error("sensitive output");
      if (patches !== 1) throw new Error("unexpected unfenced job update");
      if (scenario.failure === "claim" || scenario.failure === "claim_after") {
        if (modeledClaimed !== (scenario.failure === "claim_after")) {
          throw new Error("wrong modeled claim state");
        }
        if (finishes.length !== 0) {
          throw new Error("uncertain claim attempted finish");
        }
      } else {
        const finish = finishes[0] as Record<string, unknown>;
        const expectedReason = scenario.failure === "typed"
          ? "ADAPTIVE_CANONICAL_INVALID"
          : scenario.failure === "incomplete"
          ? "awaiting_raw_gps_upload"
          : scenario.failure === "success" || scenario.failure === "response"
          ? null
          : "processing_error";
        const expectsResult = scenario.failure === "incomplete" ||
          scenario.failure === "success" || scenario.failure === "response";
        if (
          finishes.length !== 1 || finish.p_job_id !== jobId ||
          finish.p_claim_nonce !== nonce ||
          finish.p_expected_raw_revision !== 7 ||
          (finish.p_result !== null) !== expectsResult ||
          finish.p_failure_reason !== expectedReason ||
          finish.p_exhausted !== scenario.exhausted
        ) {
          throw new Error("wrong fenced failure transition");
        }
      }
    } finally {
      JSON.stringify = oldStringify;
      globalThis.fetch = oldFetch;
      console.error = oldError;
      [
        "SUPABASE_URL",
        "SUPABASE_SERVICE_ROLE_KEY",
        "AETRON_WORKER_DISPATCH_SECRET",
      ].forEach((name, i) =>
        previous[i] === undefined
          ? Deno.env.delete(name)
          : Deno.env.set(name, previous[i]!)
      );
    }
  });
}
