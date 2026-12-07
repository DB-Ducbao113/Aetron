/**
 * Achievement eligibility v1. This evaluates *corroboration*, not transport-mode
 * identification. Raw step rows are client-uploaded and are not cryptographically
 * attested; a determined adversary can still fabricate sensor telemetry.
 *
 * Walking cadence acceptance (100 steps/min) follows CADENCE-Adults, 2019:
 * https://doi.org/10.1186/s12966-019-0769-6 . Running uses the 140 steps/min
 * walk-to-run transition predictor studied in Gait & Posture, 2023:
 * https://pubmed.ncbi.nlm.nih.gov/37336086/ . Neither is proof of gait or
 * identity, and the published accuracy does not transfer to smartphone data.
 * The 30-second, 100-metre support window is an explicit conservative product
 * policy aligned with existing 30 s / 100 m segment-audit bucketing.
 */
export const ELIGIBILITY_POLICY_VERSION = 1;

type Status = "valid" | "unverified" | "invalid";
type StepRow = {
  interval_start: string;
  interval_end: string;
  steps_count: number;
  device_source?: string | null;
};
type SegmentRow = {
  durationSec: number;
  distanceM: number;
  status: "valid" | "suspicious" | "invalid";
  reason: string;
};

type Decision = {
  version: number;
  status: Status;
  reasons: string[];
  evidence: Record<string, unknown>;
};

const platformStepSources = new Set([
  "androidStepCounter",
  "iosCoreMotion",
  "pedometerPlugin",
  "pedometer_step_count_stream",
]);

export function assessAchievementEligibility(input: {
  activityType: string;
  mode: string;
  startedAt: string;
  endedAt: string | null;
  recordedDistanceKm: number | null;
  rawGpsCount: number;
  rawSteps: StepRow[];
  segments: SegmentRow[];
  measurementCoverage?: Record<string, unknown> | null;
  droppedSegmentCount?: number;
  rawGpsExpectedCount?: number | null;
  rawStepExpectedCount?: number | null;
  scientificReconciliation?: Record<string, unknown> | null;
}): Decision {
  const activity = input.activityType.toLowerCase();
  const mode = input.mode.toLowerCase();
  const support = {
    policy: "sustained_platform_steps_v1",
    activity_type: activity,
    mode,
    raw_gps_count: input.rawGpsCount,
    raw_step_interval_count: input.rawSteps.length,
    segment_audit_count: input.segments.length,
  };
  const unverified = (
    reason: string,
    more: Record<string, unknown> = {},
  ): Decision => ({
    version: ELIGIBILITY_POLICY_VERSION,
    status: "unverified",
    reasons: [reason],
    evidence: { ...support, ...more },
  });

  // The current smartphone-only contract has no independently measured pedal
  // revolutions. Speed/heading alone can describe bicycles AND motorcycles,
  // including legitimate downhill or high-performance cycling.
  if (activity === "cycling") {
    return unverified("cycling_pedal_evidence_unavailable");
  }
  if (activity !== "walking" && activity !== "running") {
    return unverified("unsupported_activity_eligibility_policy");
  }
  if (mode !== "indoor" && mode !== "outdoor") {
    return unverified("unknown_recording_environment");
  }
  if (
    !Number.isFinite(input.recordedDistanceKm) ||
    (input.recordedDistanceKm ?? 0) <= 0
  ) {
    return unverified("no_credited_distance_evidence");
  }
  const coverage = input.measurementCoverage;
  const clock = coverage?.clock_basis as Record<string, unknown> | undefined;
  if (
    !coverage || coverage.unknown_active_ms !== 0 ||
    clock?.wall_clock_reversal_observed !== false
  ) {
    return unverified("measurement_coverage_or_clock_uncertain");
  }
  const start = Date.parse(input.startedAt);
  const end = Date.parse(input.endedAt ?? "");
  if (!Number.isFinite(start) || !Number.isFinite(end) || end <= start) {
    return unverified("session_timestamps_unreliable");
  }
  if (
    input.rawGpsExpectedCount != null &&
    input.rawGpsExpectedCount > input.rawGpsCount
  ) {
    return unverified("incomplete_raw_gps_evidence");
  }

  // Source is used only to decide whether the interval was collected from a
  // platform step-counter adapter; it is NOT an authenticated device attestation.
  let countedSteps = 0;
  let supportedSeconds = 0;
  let lastEnd = -Infinity;
  const ordered = [...input.rawSteps].sort((a, b) =>
    Date.parse(a.interval_start) - Date.parse(b.interval_start)
  );
  for (const step of ordered) {
    if (
      !platformStepSources.has(step.device_source ?? "") ||
      !Number.isSafeInteger(step.steps_count) || step.steps_count <= 0
    ) {
      return unverified("platform_step_source_not_supported");
    }
    const begin = Date.parse(step.interval_start);
    const finish = Date.parse(step.interval_end);
    if (
      !Number.isFinite(begin) || !Number.isFinite(finish) ||
      begin < start || finish > end || finish <= begin || begin < lastEnd
    ) {
      return unverified("step_interval_timestamps_unreliable");
    }
    lastEnd = finish;
    countedSteps += step.steps_count;
    supportedSeconds += (finish - begin) / 1000;
  }
  if (
    input.rawStepExpectedCount != null &&
    countedSteps < input.rawStepExpectedCount
  ) {
    return unverified("incomplete_raw_step_evidence");
  }
  const cadence = supportedSeconds > 0
    ? countedSteps * 60 / supportedSeconds
    : 0;
  const cadenceThreshold = activity === "walking" ? 100 : 140;
  const evidence = {
    counted_steps: countedSteps,
    supported_step_seconds: supportedSeconds,
    observed_cadence_spm: Math.round(cadence * 100) / 100,
    minimum_cadence_spm: cadenceThreshold,
  };
  if (supportedSeconds < 30 || cadence < cadenceThreshold) {
    return unverified("sustained_step_activity_not_corroborated", evidence);
  }
  if (mode === "indoor") {
    return {
      version: ELIGIBILITY_POLICY_VERSION,
      status: "valid",
      reasons: ["indoor_platform_steps_supported"],
      evidence: { ...support, ...evidence, assurance: "platform_step_proxy" },
    };
  }

  // A recognized ambulatory pattern must ALSO be independently consistent
  // with the server-replayed GPS path. Segment status 'valid' is merely a
  // measurement gate; it is not enough by itself to award eligibility.
  if (
    input.rawGpsCount < 2 || input.droppedSegmentCount !== 0 ||
    input.segments.length === 0 ||
    input.segments.some((s) => s.status !== "valid")
  ) {
    return unverified("outdoor_gps_segments_not_corroborated", evidence);
  }
  const gpsSeconds = input.segments.reduce((sum, s) => sum + s.durationSec, 0);
  const gpsMeters = input.segments.reduce((sum, s) => sum + s.distanceM, 0);
  if (gpsSeconds < 30 || gpsMeters < 100) {
    return unverified("insufficient_sustained_gps_movement", {
      ...evidence,
      gps_seconds: gpsSeconds,
      gps_metres: gpsMeters,
    });
  }
  if (input.scientificReconciliation?.selected === false) {
    return unverified("client_measurement_not_corroborated", evidence);
  }
  return {
    version: ELIGIBILITY_POLICY_VERSION,
    status: "valid",
    reasons: ["outdoor_steps_and_gps_supported"],
    evidence: {
      ...support,
      ...evidence,
      gps_seconds: gpsSeconds,
      gps_metres: gpsMeters,
      assurance: "platform_steps_plus_replayed_gps",
    },
  };
}
