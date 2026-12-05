// Synthetic behavioral witnesses for retained WP-16 rules, not scientific labels.
import { computeCanonicalMetrics } from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";

function trace(activity: string, speed: number, dt = 1, accuracy = 8) {
  const start = Date.parse("2026-12-05T00:00:00Z");
  const intervals = Math.max(1, Math.floor(60 / dt));
  const points = Array.from({ length: intervals + 1 }, (_, i) => ({
    timestamp: new Date(start + i * dt * 1000).toISOString(),
    // Exact worker-sphere meridian arc; no empirical speed calibration.
    latitude: i * dt * speed / 6_371_000 * 180 / Math.PI,
    longitude: 0,
    altitude: null,
    speed,
    accuracy,
    heading: null,
    device_source: "synthetic_group_d_witness",
  }));
  return computeCanonicalMetrics({
    workout: {
      id: "00000000-0000-0000-0000-000000000001",
      user_id: "00000000-0000-0000-0000-000000000002",
      activity_type: activity,
      mode: "outdoor",
      started_at: points[0].timestamp,
      ended_at: points.at(-1)!.timestamp,
      duration_sec: intervals * dt,
      moving_time_sec: null,
      distance_km: null,
      avg_speed_kmh: null,
      calories_kcal: null,
      steps: null,
    },
    rawGpsPoints: points,
    rawStepIntervals: [],
    userProfile: null,
  });
}

const witnesses = [
  ["walking", 1.2, 1, 8, "valid"],
  ["walking", 0.6, 1, 8, "no_segment"],
  ["walking", 0.6, 2, 8, "valid"],
  ["running", 3, 1, 8, "valid"],
  ["running", 1.2, 1, 8, "pace_too_slow"],
  ["cycling", 4, 1, 8, "valid"],
  ["cycling", 30 / 3.6, 1, 8, "suspicious_fast_for_cycling"],
  ["walking", 1.2, 5, 8, "valid"],
  ["walking", 1.2, 6, 8, "no_segment"],
  ["walking", 1.2, 91, 8, "no_segment"],
  ["walking", 1.2, 1, 60, "valid"],
  ["walking", 1.2, 1, 101, "no_segment"],
] as const;
const output = witnesses.map(([activity, speed, dt, accuracy, expected]) => {
  const result = trace(activity, speed, dt, accuracy);
  const reasons = [...new Set(result.segmentAudits.map((row) => row.reason))];
  if (
    expected === "no_segment"
      ? reasons.length !== 0
      : reasons.some((r) => r !== expected) || reasons.length !== 1
  ) {
    throw new Error(
      `Unexpected retained behavior: ${activity}/${speed}/${dt}/${accuracy}: ${reasons}`,
    );
  }
  if ((expected === "valid") !== (result.distanceKm > 0)) {
    throw new Error("Canonical raw-distance witness differs");
  }
  return {
    activity,
    speed_mps: speed,
    interval_s: dt,
    accuracy_m: accuracy,
    reasons,
    raw_canonical_distance_km: result.distanceKm,
    raw_validity: result.routeMatchMetricsJson.workout_validity_status,
    gap_count: result.routeMatchMetricsJson.gps_gap_count,
  };
});
console.log(JSON.stringify(
  {
    scope:
      "12 synthetic raw-worker controls; no claims, no ground-truth classification or product changes",
    witnesses: output,
    checks_passed: output.length,
  },
  null,
  2,
));
