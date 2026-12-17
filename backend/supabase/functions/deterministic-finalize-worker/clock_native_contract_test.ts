import {
  assertEquals,
  assertThrows,
} from "https://deno.land/std@0.224.0/assert/mod.ts";
import { computeCanonicalMetrics } from "./index.ts";
import { validateAdaptiveCanonical } from "./adaptive_canonical_contract.ts";
import { assessAchievementEligibility } from "./achievement_eligibility_policy.ts";

// Synthetic payloads exported by the real Dart finalizer and remote serializer.
function fixture(name: string) {
  const generated = Deno.env.get("AETRON_F3_FIXTURE_DIR");
  return JSON.parse(
    Deno.readTextFileSync(
      generated ? `${generated}/f3-${name}.json` : new URL(
        `../../../../test/fixtures/f3_contract/f3-${name}.json`,
        import.meta.url,
      ),
    ),
  );
}

for (
  const name of [
    "walking",
    "running",
    "partial-walking",
    "gps-capture-anchor",
    "cycling-pause-false",
    "cycling-pause-true",
  ]
) {
  Deno.test(`Dart ${name} survives canonical custody and worker computation`, () => {
    const workout = fixture(name);
    const validated = validateAdaptiveCanonical(workout)!;
    const metrics = computeCanonicalMetrics({
      workout,
      rawGpsPoints: [],
      rawStepIntervals: [],
      userProfile: null,
    });
    assertEquals(metrics.caloriesKcal, workout.calories_kcal);
    assertEquals(metrics.distanceKm, workout.distance_km);
    assertEquals(metrics.durationSec, workout.duration_sec);
    const s = validated.snapshot;
    const pausedUs = (s.epochs as Record<string, number | boolean>[]).filter(
      (e) => e.paused,
    ).reduce((n, e) => n + Number(e.end_us) - Number(e.start_us), 0);
    assertEquals(
      Number(s.elapsed_active_ms) <=
        Math.floor((Number(s.end_us) - pausedUs) / 1000),
      true,
    );
  });
}

Deno.test("native walking contract carries exact Compendium provenance and eligibility", () => {
  const workout = fixture("walking");
  const c = workout.client_research_result_json.audit.coverage;
  assertEquals(c.moving_support_sources, ["native_pedometer_gait"]);
  assertEquals(c.distance_time_alignment, "aligned_supported_step_intervals");
  assertEquals(c.weight_kg_used, 74);
  assertEquals(c.weight_provenance, "user_profile");
  assertEquals(c.met_code_used, "17200");
  assertEquals(c.met_value_used, 4.8);
  assertEquals(workout.calories_kcal, 6);
  const decision = assessAchievementEligibility({
    activityType: "walking",
    mode: "indoor",
    startedAt: workout.started_at,
    endedAt: workout.ended_at,
    recordedDurationSec: 60,
    recordedDistanceKm: .1,
    rawGpsCount: 0,
    rawSteps: [{
      interval_start: workout.started_at,
      interval_end: workout.ended_at,
      steps_count: workout.steps,
      device_source: "iosCoreMotion",
    }],
    segments: [],
    rawStepExpectedCount: workout.steps,
    recordedSteps: workout.steps,
    canonicalCaloriesKcal: workout.calories_kcal,
    measurementCoverage: c,
  });
  assertEquals(decision.status, "valid");
});

Deno.test("partial native energy cannot borrow full distance or earn full coverage credit", () => {
  const workout = fixture("partial-walking");
  const audit = workout.client_research_result_json.audit;
  assertEquals(audit.calorie_supported_step_distance_m, 50);
  assertEquals(audit.calorie_supported_step_moving_ms, 30000);
  assertEquals(audit.coverage.metric_availability.calories, "partial_estimate");
  assertEquals(workout.calories_kcal, 3);
  const decision = assessAchievementEligibility({
    activityType: "walking",
    mode: "indoor",
    startedAt: workout.started_at,
    endedAt: workout.ended_at,
    recordedDurationSec: 60,
    recordedDistanceKm: .1,
    rawGpsCount: 0,
    rawSteps: [],
    segments: [],
    rawStepExpectedCount: workout.steps,
    recordedSteps: workout.steps,
    canonicalCaloriesKcal: workout.calories_kcal,
    measurementCoverage: audit.coverage,
  });
  assertEquals(decision.status, "unverified");
});

Deno.test("native support cannot claim extra time distance or energy", () => {
  for (
    const field of [
      "calorie_supported_step_distance_m",
      "calorie_supported_step_moving_ms",
    ]
  ) {
    const workout = fixture("walking");
    workout.client_research_result_json.audit[field] *= 2;
    assertThrows(() => validateAdaptiveCanonical(workout));
  }
  const workout = fixture("walking");
  workout.calories_kcal++;
  workout.client_research_result_json.calories_kcal++;
  workout.client_research_result_json.audit.adaptive_tracking.calories_kcal++;
  assertThrows(() => validateAdaptiveCanonical(workout));
});

Deno.test("original six millisecond paused epoch mismatch is still rejected", () => {
  const workout = fixture("cycling-pause-false");
  const s = workout.client_research_result_json.audit.adaptive_tracking;
  const epochs = s.epochs;
  const pausedUs = epochs.filter((e: { paused: boolean }) => e.paused).reduce(
    (n: number, e: { end_us: number; start_us: number }) =>
      n + e.end_us - e.start_us,
    0,
  );
  s.elapsed_active_ms = Math.floor((s.end_us - pausedUs) / 1000) + 6;
  assertThrows(() => validateAdaptiveCanonical(workout));
});
