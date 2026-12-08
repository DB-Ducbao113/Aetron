import { createClient } from "https://esm.sh/@supabase/supabase-js@2.105.1";
import { findCachedInsight, persistCachedInsight } from "./cache.ts";

const payload = {
  user_id: "owner",
  workout_id: "workout",
  payload_hash: "hash",
  insight_json: { headline: "new result" },
};
const winner = {
  ...payload,
  id: "stored-winner",
  insight_json: { headline: "first result" },
};

function response(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}

Deno.test("cache conflict uses DO NOTHING and returns owner/workout winner without overwrite", async () => {
  const methods: string[] = [];
  const client = createClient("http://example.invalid", "test-only-key", {
    auth: { persistSession: false, autoRefreshToken: false },
    global: {
      fetch: async (input, init) => {
        const url = new URL(String(input));
        const method = init?.method ?? "GET";
        methods.push(method);
        if (method === "POST") {
          if (
            url.searchParams.get("on_conflict") !==
              "user_id,workout_id,cache_key"
          ) {
            throw new Error("Wrong uniqueness target");
          }
          if (
            !new Headers(init?.headers).get("prefer")?.includes(
              "resolution=ignore-duplicates",
            )
          ) {
            throw new Error("Cache winner could be overwritten");
          }
          return response([]);
        }
        for (
          const [key, value] of Object.entries({
            user_id: "owner",
            workout_id: "workout",
            cache_key: "hash",
          })
        ) {
          if (url.searchParams.get(key) !== "eq." + value) {
            throw new Error("Missing cache owner/identity filter");
          }
        }
        return response([winner]);
      },
    },
  });
  const result = await persistCachedInsight(client, payload);
  if (
    result.error || result.data?.id !== "stored-winner" ||
    result.data.insight_json.headline !== "first result"
  ) {
    throw new Error(
      "Concurrent request did not return stored canonical content",
    );
  }
  if (methods.join(",") !== "POST,GET") {
    throw new Error("Unexpected persistence requests");
  }
});

Deno.test("legacy cache lookup is deterministic and scoped when additive column is absent", async () => {
  let reads = 0;
  const client = createClient("http://example.invalid", "test-only-key", {
    auth: { persistSession: false, autoRefreshToken: false },
    global: {
      fetch: async (input) => {
        const url = new URL(String(input));
        reads++;
        if (url.searchParams.has("cache_key")) {
          return response({
            code: "42703",
            message: "column workout_ai_insights.cache_key does not exist",
          }, 400);
        }
        if (
          url.searchParams.get("user_id") !== "eq.owner" ||
          url.searchParams.get("workout_id") !== "eq.workout" ||
          url.searchParams.get("payload_hash") !== "eq.hash" ||
          url.searchParams.get("order") !== "created_at.asc,id.asc" ||
          url.searchParams.get("limit") !== "1"
        ) throw new Error("Unsafe legacy cache lookup");
        return response([winner]);
      },
    },
  });
  const result = await findCachedInsight(client, "owner", "workout", "hash");
  if (result.error || result.data?.id !== winner.id || reads !== 2) {
    throw new Error("Legacy cache fallback failed");
  }
});

Deno.test("cache database errors remain errors rather than fabricated cached success", async () => {
  let requests = 0;
  const client = createClient("http://example.invalid", "test-only-key", {
    auth: { persistSession: false, autoRefreshToken: false },
    global: {
      fetch: () => {
        requests++;
        return Promise.resolve(
          response({ code: "42501", message: "permission denied" }, 403),
        );
      },
    },
  });
  const result = await persistCachedInsight(client, payload);
  if (
    result.error?.code !== "42501" || result.data !== null || requests !== 1
  ) {
    throw new Error("Unexpected cache error fallback");
  }
});
