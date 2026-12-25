import {
  computeCanonicalMetrics,
  createWorkerHandler,
  evaluateWorkoutCredit,
} from "./index.ts";
import { utcMicroseconds } from "./eligibility_evidence_alignment.ts";

const workoutId = "00000000-0000-0000-0000-000000000002";
const jobId = "00000000-0000-0000-0000-000000000001";
const nonce = "00000000-0000-0000-0000-000000000003";
const secret = "synthetic-checkpoint-test-secret-only";
const start = "2026-01-01T00:00:00.000000Z";
const stamp = (s: number) =>
  new Date(Date.parse(start) + s * 1000).toISOString();
const point = (s: number) => ({
  timestamp: stamp(s),
  latitude: 10 + s / 100000,
  longitude: 106,
  altitude: null,
  speed: 1,
  accuracy: 5,
  heading: null,
  device_source: "test",
});
const gps = [point(0), point(5), point(10)];
const steps = [{
  interval_start: start,
  interval_end: stamp(6),
  steps_count: 2,
  device_source: "test",
}];
const workout = {
  id: workoutId,
  user_id: "synthetic",
  activity_type: "walking",
  mode: "outdoor",
  started_at: start,
  ended_at: stamp(10),
  duration_sec: 10,
  moving_time_sec: 10,
  distance_km: 0.01,
  steps: 2,
  calories_kcal: 0,
  avg_speed_kmh: 3.6,
  achievement_raw_revision: 8,
  client_research_result_json: {
    version: 1,
    session_id: workoutId,
    audit: {
      recording_recovered: true,
      raw_gps_fix_count: 3,
      checkpoint_evidence: {
        version: 1,
        gps_max_local_id: 3,
        step_max_local_id: 1,
        gps: gps.map(
          (p) => [utcMicroseconds(p.timestamp), p.latitude, p.longitude],
        ),
        steps: steps.map(
          (s) => [
            utcMicroseconds(s.interval_start),
            utcMicroseconds(s.interval_end),
            s.steps_count,
            s.device_source,
          ],
        ),
      },
    },
  },
};

async function signedRequest() {
  const timestamp = String(Math.floor(Date.now() / 1000));
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = [
    ...new Uint8Array(
      await crypto.subtle.sign(
        "HMAC",
        key,
        new TextEncoder().encode(
          ["deterministic-finalize-worker", jobId, workoutId, nonce, timestamp]
            .join("\n"),
        ),
      ),
    ),
  ]
    .map((v) => v.toString(16).padStart(2, "0")).join("");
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

Deno.test("R2 A1-09 recovered checkpoint ignores already uploaded extra GPS and late step rows before every stage", async () => {
  const oldFetch = globalThis.fetch;
  const names = [
    "SUPABASE_URL",
    "SUPABASE_SERVICE_ROLE_KEY",
    "AETRON_WORKER_DISPATCH_SECRET",
  ];
  const prior = names.map((n) => Deno.env.get(n));
  Deno.env.set(names[0], "http://synthetic.invalid");
  Deno.env.set(names[1], "synthetic-key");
  Deno.env.set(names[2], secret);
  try {
    const results: unknown[] = [];
    for (const extra of [false, true]) {
      let seen: unknown;
      let verdict: unknown;
      let publication: unknown;
      let counts: unknown;
      globalThis.fetch = async (input, init) => {
        const url = new URL(
          input instanceof Request ? input.url : String(input),
        );
        const method = init?.method ??
          (input instanceof Request ? input.method : "GET");
        let result: unknown;
        if (url.pathname.endsWith("/workout_processing_jobs")) {
          result = {
            id: jobId,
            workout_id: workoutId,
            attempt_count: 0,
            dispatch_nonce: nonce,
          };
        } else if (url.pathname.endsWith("/workout_sessions")) result = workout;
        else if (url.pathname.endsWith("/raw_gps_points_for_audit")) {
          result = extra ? [...gps, point(10.8)] : gps;
        } else if (url.pathname.endsWith("/raw_step_intervals")) {
          result = extra
            ? [...steps, {
              interval_start: stamp(6),
              interval_end: stamp(9),
              steps_count: 3,
              device_source: "test",
            }]
            : steps;
        } else if (url.pathname.endsWith("/user_profiles")) result = null;
        else if (
          url.pathname.endsWith("/rpc/finish_workout_eligibility_processing")
        ) {
          publication = JSON.parse(String(init?.body));
          result = "completed";
        } else throw new Error(`Unexpected URL ${url.pathname}`);
        if (
          method === "DELETE" ||
          (method !== "GET" &&
            !url.pathname.endsWith("/workout_processing_jobs") &&
            !url.pathname.includes("/rpc/"))
        ) {
          throw new Error("Raw archive mutation attempted");
        }
        return new Response(JSON.stringify(result), {
          status: 200,
          headers: { "content-type": "application/json" },
        });
      };
      const handler = createWorkerHandler({
        compute: (input) => {
          counts = [input.rawGpsPoints.length, input.rawStepIntervals.length];
          const metrics = computeCanonicalMetrics(input);
          seen = metrics;
          return metrics;
        },
        evaluate: (...args) => {
          const result = evaluateWorkoutCredit(...args);
          verdict = result;
          return result;
        },
      });
      const response = await handler(await signedRequest());
      const body = await response.json();
      if (response.status !== 200 || body.status !== "completed") {
        throw new Error(JSON.stringify(body));
      }
      if (!publication) throw new Error("No publication");
      if (JSON.stringify(counts) !== "[3,1]") {
        throw new Error(`Checkpoint custody leaked: ${JSON.stringify(counts)}`);
      }
      results.push({ seen, verdict });
    }
    if (JSON.stringify(results[0]) !== JSON.stringify(results[1])) {
      throw new Error(
        "Finalization or eligibility changed with post-checkpoint archive",
      );
    }
  } finally {
    globalThis.fetch = oldFetch;
    names.forEach((n, i) =>
      prior[i] === undefined ? Deno.env.delete(n) : Deno.env.set(n, prior[i]!)
    );
  }
});

Deno.test("R2 checkpoint evidence membership preserves future captures and microseconds", async () => {
  const { scopeCheckpointEvidence, incompleteRawEvidence } = await import(
    "./index.ts"
  );
  const future = { ...point(12), timestamp: "2026-01-01T00:00:12.000123Z" };
  const recovered = structuredClone(workout);
  recovered.client_research_result_json.audit.checkpoint_evidence.gps = [
    [utcMicroseconds(future.timestamp)!, future.latitude, future.longitude],
  ];
  recovered.client_research_result_json.audit.raw_gps_fix_count = 1;
  const result = scopeCheckpointEvidence(recovered, [future, {
    ...future,
    timestamp: "2026-01-01T00:00:12.000124Z",
  }], steps);
  if (result.rawGpsPoints.length !== 1 || result.rawGpsPoints[0] !== future) {
    throw new Error("Capture identity did not preserve microsecond custody");
  }
  if (
    incompleteRawEvidence(recovered, [], steps) !==
      "awaiting_checkpoint_evidence_upload"
  ) {
    throw new Error("Missing checkpoint evidence must defer");
  }
});

Deno.test("R2 malformed checkpoint boundary cannot silently finalize an empty archive", async () => {
  const { scopeCheckpointEvidence } = await import("./index.ts");
  const recovered = structuredClone(workout);
  (recovered.client_research_result_json.audit.checkpoint_evidence as Record<
    string,
    unknown
  >).gps = "bad";
  let rejected = false;
  try {
    scopeCheckpointEvidence(recovered, gps, steps);
  } catch (_) {
    rejected = true;
  }
  if (!rejected) throw new Error("Invalid checkpoint boundary accepted");
});
