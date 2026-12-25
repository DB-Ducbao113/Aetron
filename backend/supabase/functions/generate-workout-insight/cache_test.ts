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
  cache_provenance: "server",
  cache_key: "hash",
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
          if (JSON.parse(String(init?.body)).cache_provenance !== "server") {
            throw new Error("Missing explicit server provenance");
          }
          return response([]);
        }
        for (
          const [key, value] of Object.entries({
            user_id: "owner",
            workout_id: "workout",
            cache_key: "hash",
            cache_provenance: "server",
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

for (const missing of ["cache_key", "cache_provenance"]) {
  for (const code of ["42703", "PGRST204"]) {
    Deno.test(`missing ${missing} (${code}) never falls back to legacy hash`, async () => {
      let reads = 0;
      const client = createClient("http://example.invalid", "test-only-key", {
        auth: { persistSession: false, autoRefreshToken: false },
        global: {
          fetch: (input) => {
            const url = new URL(String(input));
            reads++;
            if (url.searchParams.has(missing)) {
              return Promise.resolve(response({
                code,
                message: `column workout_ai_insights.${missing} does not exist`,
              }, 400));
            }
            return Promise.resolve(response([{
              ...winner,
              cache_provenance: "legacy_unverified",
            }]));
          },
        },
      });
      const result = await findCachedInsight(
        client,
        "owner",
        "workout",
        "hash",
      );
      if (result.error?.code !== code || result.data !== null || reads !== 1) {
        throw new Error("Missing schema bypassed trusted cache lookup");
      }
    });
  }
}

Deno.test("trusted lookup filters provenance and identity before returning a hit", async () => {
  const client = createClient("http://example.invalid", "test-only-key", {
    auth: { persistSession: false, autoRefreshToken: false },
    global: {
      fetch: (input) => {
        const url = new URL(String(input));
        for (
          const [key, value] of Object.entries({
            user_id: "owner",
            workout_id: "workout",
            cache_key: "hash",
            cache_provenance: "server",
          })
        ) {
          if (url.searchParams.get(key) !== "eq." + value) {
            return Promise.resolve(response([{
              ...winner,
              cache_provenance: "legacy_unverified",
            }]));
          }
        }
        return Promise.resolve(response([winner]));
      },
    },
  });
  const result = await findCachedInsight(client, "owner", "workout", "hash");
  if (result.error || result.data?.cache_provenance !== "server") {
    throw new Error("Trusted cache filter missing");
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
