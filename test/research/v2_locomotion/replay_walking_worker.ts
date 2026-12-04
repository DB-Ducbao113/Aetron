import { computeCanonicalMetrics } from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";

const [input, output] = Deno.args;
if (!input || !output) {
  throw new Error("Specify the Isar-exported worker input and receipt paths.");
}

type Workout = Parameters<typeof computeCanonicalMetrics>[0]["workout"];
const rows: { fixture: string; workout: Workout }[] = JSON.parse(
  await Deno.readTextFile(input),
);
if (rows.length !== 7) {
  throw new Error("Expected the seven saved Walking replay cases.");
}

const results = rows.map(({ fixture, workout }) => {
  const metrics = computeCanonicalMetrics({
    workout,
    rawGpsPoints: [],
    rawStepIntervals: [],
    userProfile: null,
  });
  return {
    fixture,
    local: {
      steps: workout.steps,
      distance_km: workout.distance_km,
      moving_s: workout.moving_time_sec,
      calories_kcal: workout.calories_kcal,
    },
    worker: {
      steps: metrics.steps,
      distance_km: metrics.distanceKm,
      moving_s: metrics.movingTimeSec,
      calories_kcal: metrics.caloriesKcal,
      route_status: metrics.routeMatchStatus,
      distance_source: metrics.routeDistanceSource,
    },
  };
});
await Deno.writeTextFile(output, JSON.stringify(results, null, 2) + "\n");
