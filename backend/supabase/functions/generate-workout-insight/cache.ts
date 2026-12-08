import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.105.1";

export interface InsightCachePayload {
  user_id: string;
  workout_id: string;
  payload_hash: string;
  [key: string]: unknown;
}

export async function findCachedInsight(
  client: SupabaseClient,
  owner: string,
  workout: string,
  hash: string,
) {
  const result = await client.from("workout_ai_insights").select("*")
    .eq("user_id", owner).eq("workout_id", workout).eq("cache_key", hash)
    .maybeSingle();
  if (
    result.error && ["42703", "PGRST204"].includes(result.error.code) &&
    result.error.message.includes("cache_key")
  ) {
    // Existing deployments may precede the additive migration. Deterministic
    // lookup tolerates historical duplicates without returning another owner.
    return await client.from("workout_ai_insights").select("*")
      .eq("user_id", owner).eq("workout_id", workout).eq("payload_hash", hash)
      .order("created_at").order("id").limit(1).maybeSingle();
  }
  return result;
}

export async function persistCachedInsight(
  client: SupabaseClient,
  payload: InsightCachePayload,
) {
  const result = await client.from("workout_ai_insights").upsert(payload, {
    onConflict: "user_id,workout_id,cache_key",
    ignoreDuplicates: true,
  }).select().maybeSingle();
  if (result.error || result.data) return result;
  // A competing request won. Never overwrite its generated content; read the
  // committed canonical row in a new statement after DO NOTHING completed.
  return await findCachedInsight(
    client,
    payload.user_id,
    payload.workout_id,
    payload.payload_hash,
  );
}
