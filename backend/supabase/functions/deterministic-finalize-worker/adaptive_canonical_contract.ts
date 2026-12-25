import { AdaptiveCanonicalInvalid } from "./adaptive_canonical_invalid.ts";
import { compendiumDistanceMet } from "../_shared/compendium_met.ts";

// Additive custody validation. This does not authenticate physical measurements.
// See docs/research/ADAPTIVE_CANONICAL_CONTRACT.md and ADAPTIVE_CANONICAL_SECURITY.md.
type Row = Record<string, unknown>;
export type AdaptiveCanonical = {
  snapshot: Row;
  durationSec: number;
  movingTimeSec: number;
  distanceKm: number;
  avgSpeedKmh: number;
  steps: number;
  caloriesKcal: number;
  measurementVerification: string | null;
};
const invalid = (): never => {
  throw new AdaptiveCanonicalInvalid();
};
const row = (v: unknown): Row =>
  v !== null && typeof v === "object" && !Array.isArray(v)
    ? v as Row
    : invalid();
const amount = (v: unknown, max = Number.MAX_SAFE_INTEGER): number =>
  typeof v === "number" && Number.isFinite(v) && v >= 0 && v <= max
    ? v
    : invalid();
const integer = (v: unknown, max = Number.MAX_SAFE_INTEGER): number => {
  const n = amount(v, max);
  return Number.isSafeInteger(n) ? n : invalid();
};
const equal = (v: unknown, expected: number): void => {
  const n = amount(v);
  if (Math.abs(n - expected) > 1e-10 * Math.max(1, expected)) invalid();
};
const utcUs = (v: unknown): number => {
  if (typeof v !== "string" || !/(Z|[+-]\d\d:\d\d)$/.test(v)) invalid();
  const text = v as string;
  const tail = /\.(\d+)(?:Z|[+-]\d\d:\d\d)$/.exec(text)?.[1] ?? "";
  const time = Date.parse(text) * 1000 +
    Number(tail.padEnd(6, "0").slice(3, 6));
  return Number.isSafeInteger(time) ? time : invalid();
};

/** Returns null only for legacy records without the additive key. */
export function validateAdaptiveCanonical(
  workout: Row,
): AdaptiveCanonical | null {
  const claimValue = workout.client_research_result_json;
  if (claimValue === null || claimValue === undefined) return null;
  if (typeof claimValue !== "object" || Array.isArray(claimValue)) return null;
  const claim = row(claimValue);
  const auditValue = claim.audit;
  if (
    !auditValue || typeof auditValue !== "object" || Array.isArray(auditValue)
  ) return null;
  const audit = row(auditValue);
  if (!Object.hasOwn(audit, "adaptive_tracking")) return null;
  const s = row(audit.adaptive_tracking);
  const activity = String(workout.activity_type).toLowerCase();
  if (
    claim.version !== 1 || audit.scientific_result_version !== 1 ||
    audit.distance_selection_policy !== "adaptive_exclusive_intervals_v1" ||
    claim.session_id !== workout.id || s.session_id !== workout.id ||
    claim.activity_type !== activity || s.activity_type !== activity ||
    !["walking", "running", "cycling"].includes(activity) ||
    claim.mode !== workout.mode || s.version !== 1 ||
    !["indoor", "outdoor", "uncertain"].includes(String(s.environment))
  ) invalid();
  const activeMs = integer(s.elapsed_active_ms, 7 * 24 * 60 * 60 * 1000);
  const endUs = integer(s.end_us);
  const manualPausedMs = integer(s.manual_paused_ms);
  const wallUs = utcUs(workout.ended_at) - utcUs(workout.started_at);
  if (wallUs < 0 || endUs !== wallUs || activeMs > Math.floor(endUs / 1000)) {
    invalid();
  }
  if (manualPausedMs + activeMs > Math.floor(endUs / 1000)) invalid();
  const epochs = s.epochs;
  const intervals = s.intervals;
  if (
    !Array.isArray(epochs) || !Array.isArray(intervals) ||
    epochs.length === 0 ||
    epochs.length > 100000 || intervals.length > 100000
  ) invalid();
  const checkedEpochs: Row[] = [];
  let epochEnd = 0, pausedUs = 0;
  for (const value of epochs as unknown[]) {
    const e = row(value);
    const start = integer(e.start_us), end = integer(e.end_us);
    if (
      start !== epochEnd || end < start || end > endUs ||
      typeof e.paused !== "boolean" ||
      !["gps", "motion", "unavailable"].includes(String(e.source)) ||
      (e.paused && e.source !== "unavailable") ||
      (activity === "cycling" && e.source === "motion")
    ) invalid();
    if (e.paused) pausedUs += end - start;
    epochEnd = end;
    checkedEpochs.push(e);
  }
  if (epochEnd !== endUs || activeMs > Math.floor((endUs - pausedUs) / 1000)) {
    invalid();
  }
  let previousEnd = 0,
    measuredUs = 0,
    meters = 0,
    gpsMeters = 0,
    nativeMeters = 0;
  for (const value of intervals as unknown[]) {
    const i = row(value);
    const start = integer(i.start_us), end = integer(i.end_us);
    const received = integer(i.received_at_us), index = integer(i.epoch);
    const m = amount(i.meters, 2000000);
    const e = checkedEpochs[index];
    if (
      !e || e.paused || i.source !== e.source || i.source === "unavailable" ||
      start < (e.start_us as number) || end > (e.end_us as number) ||
      end <= start || start < previousEnd || end > received || received > endUs
    ) invalid();
    previousEnd = end;
    measuredUs += end - start;
    meters += m;
    if (i.source === "gps") gpsMeters += m;
    else nativeMeters += m;
  }
  const measuredMs = Math.floor(measuredUs / 1000);
  if (
    !Number.isFinite(meters) || meters > 2000000 || measuredMs > activeMs ||
    (activeMs === 0 && meters > 0)
  ) invalid();
  equal(s.measured_ms, measuredMs);
  equal(s.distance_m, meters);
  equal(s.distance_km, meters / 1000);
  equal(audit.gps_live_distance_m, gpsMeters);
  equal(audit.step_distance_m, nativeMeters);
  // Neither client declares an owner for metres it did not credit.
  if (
    nativeMeters === 0 &&
    (Object.hasOwn(audit, "step_distance_source") ||
      Object.hasOwn(audit, "step_distance_sources_m"))
  ) invalid();
  if (nativeMeters > 0) {
    if (
      audit.distance_authority_version !== 1 &&
      audit.distance_authority_version !== 2
    ) invalid();
    if (
      audit.distance_authority_version === 1 &&
      audit.step_distance_source !== "ios_core_motion_device_estimate"
    ) invalid();
  }
  if (
    nativeMeters > 0 && (audit.distance_authority_version === 2 ||
      Object.hasOwn(audit, "step_distance_sources_m"))
  ) {
    const sources = row(audit.step_distance_sources_m);
    const names = Object.keys(sources);
    if (!names.length) invalid();
    let declaredMeters = 0;
    for (const name of names) {
      if (
        name !== "ios_core_motion_device_estimate" &&
        !([
          "android_pratama_population_estimate",
          "ios_pratama_population_estimate",
        ].includes(name) &&
          activity === "walking") &&
        !([
          "android_rbds_height_cadence_running_development_estimate",
          "ios_rbds_height_cadence_running_development_estimate",
          "android_guided_walk_pratama_population_estimate",
          "ios_guided_walk_pratama_population_estimate",
        ].includes(name) &&
          activity === "running") &&
        !(name === "android_personally_calibrated_running_estimate" &&
          activity === "running")
      ) invalid();
      declaredMeters += amount(sources[name], 2000000);
    }
    equal(declaredMeters, nativeMeters);
    if (
      audit.step_distance_source !==
        (names.length === 1 ? names[0] : "mixed_motion_estimates")
    ) invalid();
    if (
      names.includes("android_personally_calibrated_running_estimate") &&
      (typeof audit.running_calibration_reference !== "string" ||
        !audit.running_calibration_reference.trim())
    ) invalid();
  }
  const availability = measuredMs === 0
    ? "unavailable"
    : measuredMs === activeMs
    ? "available"
    : "partial_estimate";
  if (s.distance_availability !== availability) invalid();
  const speed = measuredMs > 0 && activeMs > 0
    ? meters * 3600 / activeMs
    : null;
  const pace = meters > 0 ? activeMs / (60 * meters) : null;
  if (speed === null ? s.avg_speed_kmh !== null : false) invalid();
  if (speed !== null) {
    equal(s.avg_speed_kmh, speed);
    amount(speed, 200);
  }
  if (pace === null ? s.avg_pace_min_per_km !== null : false) invalid();
  if (pace !== null) equal(s.avg_pace_min_per_km, pace);
  // trajectory admission physical limits, matching Dart KinematicLimits. Legacy snapshots retain
  // their existing custody contract; v1 validation adds measurement checks.
  let measurementVerification: string | null = null;
  if (s.validation_version !== undefined) {
    if (s.validation_version !== 1) invalid();
    const maxSpeed = activity === "walking"
      ? 3.5
      : activity === "running"
      ? 8
      : 22;
    for (const value of intervals as unknown[]) {
      const i = row(value);
      if (
        amount(i.meters) * 1000000 / (integer(i.end_us) - integer(i.start_us)) >
          maxSpeed
      ) invalid();
    }
    const supportedMs = integer(s.supported_ms, measuredMs);
    const rejected = integer(s.rejected_intervals, 1000000);
    const unsupported = integer(s.unsupported_intervals, 1000000);
    if (s.max_validated_speed_ms !== null) {
      amount(s.max_validated_speed_ms, maxSpeed);
    }
    const motion = audit.motion_validation === undefined
      ? null
      : row(audit.motion_validation);
    const uncertainSteps = motion
      ? integer(motion.uncertain_steps, 1000000)
      : 0;
    const rejectedSteps = motion ? integer(motion.rejected_steps, 1000000) : 0;
    if (motion) {
      equal(motion.accepted_steps, integer(s.steps, 1000000));
      if (motion.supported_cadence_spm !== null) {
        amount(motion.supported_cadence_spm, 4.5 * 60);
      }
    }
    const base = supportedMs === 0
      ? "unverified"
      : rejected > 0 || unsupported > 0 || activeMs - measuredMs > 5000
      ? "partial"
      : "validated";
    if (s.measurement_verification !== base) invalid();
    measurementVerification =
      base === "validated" && (uncertainSteps > 0 || rejectedSteps > 0)
        ? "partial"
        : base;
    if (
      audit.measurement_verification !== measurementVerification ||
      audit.physical_activity_verified !== false
    ) invalid();
    const maximum = s.max_validated_speed_ms;
    if (maximum === null ? audit.max_validated_speed_kmh !== null : false) {
      invalid();
    }
    if (maximum !== null) {
      equal(audit.max_validated_speed_kmh, (maximum as number) * 3.6);
    }
  }
  const steps = integer(s.steps, 1000000);
  if (activity === "cycling" && steps !== 0) invalid();
  const calories = integer(s.calories_kcal, 100000);
  if (
    typeof s.calories_available !== "boolean" ||
    (!s.calories_available && calories !== 0)
  ) invalid();
  const durationSec = Math.floor(activeMs / 1000);
  const movingTimeSec = integer(s.moving_time_sec, durationSec);
  for (
    const [key, value] of Object.entries({
      distance_km: meters / 1000,
      duration_sec: durationSec,
      moving_time_sec: movingTimeSec,
      steps,
      avg_speed_kmh: speed ?? 0,
      calories_kcal: calories,
    })
  ) {
    equal(claim[key], value);
    equal(workout[key], value);
  }
  // Capture-edge estimates disclose an aggregate budget, not proof of motion.
  if (audit.calorie_scope === "supported_step_intervals_only") {
    const coverage = row(audit.coverage);
    const clock = row(coverage.clock_basis);
    const metrics = row(coverage.metric_availability);
    const distance = amount(audit.calorie_supported_step_distance_m);
    const movingMs = integer(audit.calorie_supported_step_moving_ms);
    const weight = amount(coverage.weight_kg_used, 500);
    const nativeUs = (intervals as Row[]).filter(i => i.source === "motion")
      .reduce((sum, i) => sum + Number(i.end_us) - Number(i.start_us), 0);
    const entry = compendiumDistanceMet(activity, distance * 3600 / movingMs);
    if (activity === "cycling" || distance <= 0 || movingMs <= 0 || weight <= 0 ||
      distance - nativeMeters > 1e-9 || movingMs > Math.floor(nativeUs / 1000) ||
      movingMs > integer(coverage.supported_moving_ms, activeMs) ||
      !Array.isArray(coverage.moving_support_sources) ||
      !coverage.moving_support_sources.includes("native_pedometer_gait") ||
      clock.capture_clock_mapping !== "compatible_utc_wall" || clock.wall_clock_reversal_observed !== false ||
      !["available", "partial_estimate"].includes(String(metrics.calories)) ||
      coverage.energy_basis !== "gross_compendium_2024_1kcal_per_kg_h" ||
      !["user_profile", "default_fallback_60kg"].includes(String(coverage.weight_provenance)) ||
      (coverage.weight_provenance === "default_fallback_60kg" && weight !== 60) ||
      !s.calories_available || !entry || coverage.met_code_used !== entry.code || coverage.met_value_used !== entry.met ||
      calories !== Math.round(entry.met * weight * movingMs / 3600000)) invalid();
  }
  // Legacy archives with neither discriminator nor evidence retain their rules.
  if (
    audit.calorie_scope === "accepted_capture_edges_under_tick_budget_v1" ||
    Object.hasOwn(audit, "calorie_evidence")
  ) {
    const evidence = row(audit.calorie_evidence);
    const coverage = row(audit.coverage);
    const metricAvailability = row(coverage.metric_availability);
    const clock = row(coverage.clock_basis);
    const durationUs = integer(evidence.capture_duration_us);
    const count = integer(evidence.selected_edge_count);
    const movingMs = integer(audit.calorie_supported_gps_moving_ms);
    const supportedMs = integer(coverage.supported_moving_ms, activeMs);
    const distance = amount(audit.calorie_supported_gps_distance_m);
    const weight = amount(coverage.weight_kg_used, 500);
    if (
      audit.calorie_scope !== "accepted_capture_edges_under_tick_budget_v1" ||
      evidence.version !== 1 ||
      evidence.basis !==
        "accepted_capture_edges_corroborated_by_positive_timer_events" ||
      evidence.selection !==
        "chronological_whole_edge_under_supported_moving_budget" ||
      count === 0 || durationUs < 1000 || movingMs === 0 ||
      Math.floor(durationUs / 1000) !== movingMs ||
      durationUs > supportedMs * 1000 || distance === 0 ||
      distance - meters > 5e-14 * Math.max(distance, meters) ||
      metricAvailability.calories !== "partial_estimate" ||
      s.calories_available !== true ||
      coverage.energy_basis !== "gross_compendium_2024_1kcal_per_kg_h" ||
      coverage.weight_provenance !== "user_profile" || weight === 0 ||
      clock.capture_clock_mapping !== "compatible_utc_wall" ||
      clock.wall_clock_reversal_observed !== false || nativeMeters !== 0 ||
      !Array.isArray(coverage.moving_support_sources) ||
      coverage.moving_support_sources.length !== 1 ||
      coverage.moving_support_sources[0] !== "gps_accepted_edge_ticks"
    ) invalid();
  }
  return {
    snapshot: s,
    measurementVerification,
    durationSec,
    movingTimeSec,
    distanceKm: meters / 1000,
    avgSpeedKmh: speed ?? 0,
    caloriesKcal: calories,
    steps,
  };
}
