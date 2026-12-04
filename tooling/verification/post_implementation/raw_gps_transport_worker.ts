import {
  computeCanonicalMetrics,
  incompleteRawEvidence,
} from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";

type WorkoutInput = Parameters<typeof computeCanonicalMetrics>[0];

for (
  const input of JSON.parse(
    await new Response(Deno.stdin.readable).text(),
  ) as WorkoutInput[]
) {
  const pending = incompleteRawEvidence(
    input.workout,
    input.rawGpsPoints,
    input.rawStepIntervals,
  );
  const metrics = pending === null ? computeCanonicalMetrics(input) : null;
  console.log(JSON.stringify({ pending, metrics }));
}
