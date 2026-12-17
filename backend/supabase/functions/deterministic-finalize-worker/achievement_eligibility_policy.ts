/**
 * Achievement eligibility v1. This evaluates *corroboration*, not transport-mode
 * identification. Raw step rows are client-uploaded and are not cryptographically
 * attested; a determined adversary can still fabricate sensor telemetry.
 *
 * Cadence describes intensity, not authenticity. Native batches may contain
 * slow walking or stopping; they are bounded by the existing 4.5 steps/s
 * capture policy, not a moderate-intensity minimum. CoreMotion is asynchronous:
 * https://developer.apple.com/documentation/coremotion/cmpedometer/startupdates(from:withhandler:)
 * The 30-second, 100-metre support window is an explicit conservative product
 * policy aligned with existing 30 s / 100 m segment-audit bucketing.
 */
import {
  alignRecordedDistance,
  type ReplayEvidence,
  utcMicroseconds,
} from "./eligibility_evidence_alignment.ts";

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
  "iosCoreMotion_observational",
  "androidStepCounter_observational",
  "pedometerPlugin_observational",
  "pedometer_step_count_stream_observational",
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
  adaptiveSnapshot?: unknown;
  replay?: ReplayEvidence;
  recordedDurationSec?: number;
  recordedSteps?: number;
  canonicalCaloriesKcal?: number;
}): Decision {
  const activity = input.activityType.toLowerCase();
  const mode = input.mode.toLowerCase();
  const support = {
    policy_revision: 2,
    policy: mode === "indoor"
      ? "platform_step_intervals_v1"
      : "aligned_accepted_edges_v1",
    activity_type: activity,
    mode,
    raw_gps_count: input.rawGpsCount,
    raw_step_interval_count: input.rawSteps.length,
    segment_audit_count: input.segments.length,
    recorded_distance_m: input.recordedDistanceKm == null
      ? null
      : input.recordedDistanceKm * 1000,
    recorded_elapsed_sec: input.recordedDurationSec ?? null,
    unknown_active_ms: input.measurementCoverage?.unknown_active_ms ?? null,
    reported_stationary_ms:
      input.measurementCoverage?.confirmed_stationary_ms ?? null,
  };
  const unverified = (
    reason: string,
    more: Record<string, unknown> = {},
  ): Decision => ({
    version: ELIGIBILITY_POLICY_VERSION,
    status: "unverified",
    reasons: [reason],
    evidence: {
      ...support,
      ...more,
      credit_contract: {
        version: 1,
        distance: false,
        duration: false,
        steps: false,
        calories: false,
        workout: false,
        personal_records: false,
        distance_km: null,
        duration_sec: null,
        steps_count: null,
        calories_kcal: null,
      },
    },
  });

  const cycling = activity === "cycling";
  if (cycling && mode === "indoor") {
    return unverified("cycling_pedal_evidence_unavailable");
  }
  if (!cycling && activity !== "walking" && activity !== "running") {
    return unverified("unsupported_activity_eligibility_policy");
  }
  if (mode !== "indoor" && mode !== "outdoor") {
    return unverified("unknown_recording_environment");
  }
  if (
    mode === "outdoor" && (!Number.isFinite(input.recordedDistanceKm) ||
      (input.recordedDistanceKm ?? 0) <= 0)
  ) {
    return unverified("no_credited_distance_evidence");
  }
  const coverage = input.measurementCoverage;
  const clock = coverage?.clock_basis as Record<string, unknown> | undefined;
  if (
    !coverage ||
    clock?.wall_clock_reversal_observed !== false
  ) {
    return unverified("measurement_coverage_or_clock_uncertain");
  }
  const start = utcMicroseconds(input.startedAt);
  const end = utcMicroseconds(input.endedAt);
  if (start === null || end === null || end <= start) {
    return unverified("session_timestamps_unreliable");
  }
  const msFields = [
    "elapsed_active_ms",
    "manual_paused_ms",
    "supported_moving_ms",
    "confirmed_stationary_ms",
    "unknown_active_ms",
  ] as const;
  if (
    msFields.some((key) =>
      !Number.isSafeInteger(coverage[key]) || Number(coverage[key]) < 0
    ) ||
    Number(coverage.elapsed_active_ms) !==
      Number(coverage.supported_moving_ms) +
        Number(coverage.confirmed_stationary_ms) +
        Number(coverage.unknown_active_ms) ||
    // Active and paused components are quantized separately by the phone.
    Math.abs(
        Number(coverage.elapsed_active_ms) + Number(coverage.manual_paused_ms) -
          Math.floor((end - start) / 1000),
      ) > 1 ||
    clock?.capture_clock_mapping !== "compatible_utc_wall"
  ) {
    return unverified("measurement_coverage_or_clock_uncertain");
  }
  const activeMs = Number(coverage.elapsed_active_ms);
  const movingMs = Number(coverage.supported_moving_ms);
  const sources = coverage.moving_support_sources;
  const stepSources = [
    "oak_estimated_positive_intervals",
    "legacy_step_ticker_heuristic",
    "native_pedometer_gait",
  ];
  if (
    !Array.isArray(sources) || sources.length === 0 ||
    sources.some((source) =>
      ![...stepSources, "gps_accepted_edge_ticks"].includes(source)
    )
  ) {
    return unverified("movement_support_source_unavailable");
  }
  const snapshot = input.adaptiveSnapshot as
    | Record<string, unknown>
    | null
    | undefined;
  const epochs = snapshot?.epochs;
  const captureEpochs = Array.isArray(epochs)
    ? epochs.filter((epoch) =>
      epoch && typeof epoch === "object" && epoch.paused === false &&
      (epoch.source === "gps" || epoch.source === "motion")
    ).length
    : 1;
  // Product allowance: up to 5 s at either boundary of a capture epoch, per
  // the phone startup/stop requirement. Not a sensor accuracy guarantee.
  const durationUnknownAllowanceMs = Math.max(1, captureEpochs) * 2 * 5000;
  // Elapsed credit includes ordinary stops, excludes manual pauses, and needs
  // majority movement. Long unknown windows never become elapsed/PR credit.
  const duration = Number.isSafeInteger(input.recordedDurationSec) &&
    input.recordedDurationSec! >= 30 &&
    input.recordedDurationSec === Math.floor(activeMs / 1000) &&
    movingMs > activeMs - movingMs &&
    Number(coverage.unknown_active_ms) <= durationUnknownAllowanceMs;
  if (
    input.rawGpsExpectedCount != null &&
    input.rawGpsExpectedCount > input.rawGpsCount
  ) {
    return unverified("incomplete_raw_gps_evidence");
  }

  const availability = coverage.metric_availability as
    | Record<string, unknown>
    | undefined;
  const distanceAvailable = Number.isFinite(input.recordedDistanceKm) &&
    (input.recordedDistanceKm ?? 0) > 0 &&
    (availability?.distance === "available" ||
      availability?.distance === "partial_estimate");
  // Energy is the canonical estimate, not calorimetry or proof of exertion.
  // Partial/unavailable estimates never become fitness credit.
  const calories = availability?.calories === "available" &&
    Number.isFinite(input.canonicalCaloriesKcal) &&
    (input.canonicalCaloriesKcal ?? 0) > 0;
  const valid = (
    reason: string,
    evidence: Record<string, unknown>,
    flags: { distance: boolean; duration: boolean; steps: boolean },
  ): Decision => ({
    version: ELIGIBILITY_POLICY_VERSION,
    status: "valid",
    reasons: [reason],
    evidence: {
      ...support,
      ...evidence,
      credit_contract: {
        version: 1,
        ...flags,
        workout: true,
        calories,
        personal_records: flags.duration,
        distance_km: flags.distance ? input.recordedDistanceKm : null,
        duration_sec: flags.duration ? input.recordedDurationSec : null,
        steps_count: flags.steps ? input.recordedSteps : null,
        calories_kcal: calories ? input.canonicalCaloriesKcal : null,
      },
    },
  });

  // Source is used only to decide whether the interval was collected from a
  // platform step-counter adapter; it is NOT an authenticated device attestation.
  let countedSteps = 0;
  let rawPlatformSteps = 0;
  let burstSteps = 0;
  let supportedSeconds = 0;
  let lastEnd = -Infinity;
  const diagnosticSources = new Set([
    "xuRunning_observational",
    "forestOak_stationary_observational",
    "forestOak_future_capture_observational",
  ]);
  const ordered = input.rawSteps.filter((step) =>
    !diagnosticSources.has(step.device_source ?? "")
  ).sort((a, b) =>
    (utcMicroseconds(a.interval_start) ?? Infinity) -
    (utcMicroseconds(b.interval_start) ?? Infinity)
  );
  for (const step of cycling ? [] : ordered) {
    if (
      !platformStepSources.has(step.device_source ?? "") ||
      !Number.isSafeInteger(step.steps_count) || step.steps_count <= 0
    ) {
      return unverified("platform_step_source_not_supported");
    }
    const begin = utcMicroseconds(step.interval_start);
    const finish = utcMicroseconds(step.interval_end);
    if (
      begin === null || finish === null ||
      begin < start || finish > end || finish <= begin || begin < lastEnd
    ) {
      return unverified("step_interval_timestamps_unreliable");
    }
    lastEnd = finish;
    rawPlatformSteps += step.steps_count;
    if (!Number.isSafeInteger(rawPlatformSteps)) {
      return unverified("step_count_overflow");
    }
    if (step.steps_count / ((finish - begin) / 1_000_000) > 4.5) {
      burstSteps += step.steps_count;
      continue;
    }
    countedSteps += step.steps_count;
    supportedSeconds += (finish - begin) / 1_000_000;
  }
  // Owner policy: tolerate only excluded raw bursts <=5% and <=10
  // steps. Plausible raw intervals must independently back all credited steps
  // and movement; burst time/steps never contribute to either evidence total.
  if (
    burstSteps > 0 && (
      burstSteps > 10 || burstSteps / rawPlatformSteps > 0.05 ||
      !Number.isSafeInteger(input.recordedSteps) ||
      input.recordedSteps! > countedSteps ||
      (input.rawStepExpectedCount != null &&
        input.rawStepExpectedCount > countedSteps) ||
      supportedSeconds < 30 || movingMs < 30000 ||
      movingMs > Math.ceil(supportedSeconds * 1000)
    )
  ) {
    return unverified("platform_step_rate_implausible", {
      raw_platform_steps: rawPlatformSteps,
      excluded_burst_steps: burstSteps,
      counted_steps: countedSteps,
      supported_step_seconds: supportedSeconds,
    });
  }
  if (
    !cycling && input.rawStepExpectedCount != null &&
    countedSteps < input.rawStepExpectedCount
  ) {
    return unverified("incomplete_raw_step_evidence");
  }
  const cadence = supportedSeconds > 0
    ? countedSteps * 60 / supportedSeconds
    : 0;
  const cadenceThreshold = null;
  const evidence = {
    raw_platform_steps: rawPlatformSteps,
    excluded_burst_steps: burstSteps,
    counted_steps: countedSteps,
    supported_step_seconds: supportedSeconds,
    observed_cadence_spm: Math.round(cadence * 100) / 100,
    minimum_cadence_spm: cycling ? null : cadenceThreshold,
    maximum_step_rate_spm: cycling ? null : 270,
    duration_unknown_allowance_ms: durationUnknownAllowanceMs,
  };
  if (
    !cycling &&
    (supportedSeconds < 30 || movingMs < 30000 || countedSteps === 0)
  ) {
    return unverified("sustained_step_activity_not_corroborated", evidence);
  }
  const acceptedSteps = Number.isSafeInteger(input.recordedSteps) &&
    input.recordedSteps! > 0 && input.recordedSteps! <= countedSteps &&
    (input.rawStepExpectedCount == null ||
      input.rawStepExpectedCount === input.recordedSteps);
  const observational = ordered.some((step) =>
    step.device_source?.endsWith("_observational")
  );
  // Raw observational rows precede motion rejection. Only the smaller canonical
  // accepted total may be credited; rejected raw steps are never reinstated.
  const steps = !cycling && acceptedSteps &&
    (observational || (input.recordedSteps === countedSteps &&
      supportedSeconds * 1000 <=
        movingMs + Number(coverage.unknown_active_ms) + 1));
  if (mode === "indoor") {
    if (
      !steps || !Number.isSafeInteger(input.rawStepExpectedCount) ||
      !sources.some((source) => stepSources.includes(source)) ||
      movingMs > Math.ceil(supportedSeconds * 1000)
    ) {
      return unverified("indoor_platform_step_coverage_inconsistent", evidence);
    }
    return valid("indoor_platform_steps_corroborated", {
      ...evidence,
      assurance:
        "platform_step_intervals_not_independent_distance_or_gait_attestation",
    }, { distance: distanceAvailable, duration, steps: true });
  }
  if (
    !Number.isSafeInteger(input.rawGpsExpectedCount) ||
    input.rawGpsExpectedCount !== input.rawGpsCount
  ) {
    return unverified("raw_gps_identity_count_unconfirmed", evidence);
  }

  // A recognized ambulatory pattern must ALSO be independently consistent
  // with the server-replayed GPS path. Segment status 'valid' is merely a
  // measurement gate; it is not enough by itself to award eligibility.
  const movingAudits = input.segments.filter((s) => s.distanceM > 0);
  const validSeconds = movingAudits.filter((s) => s.status === "valid")
    .reduce((sum, s) => sum + s.durationSec, 0);
  const badSeconds = movingAudits.filter((s) => s.status !== "valid")
    .reduce((sum, s) => sum + s.durationSec, 0);
  // A minority of excluded GPS glitches must not erase good evidence. Invalid
  // or implausible edges can never contribute to the credited archive itself.
  if (
    input.rawGpsCount < 2 || !Number.isSafeInteger(input.droppedSegmentCount) ||
    input.droppedSegmentCount! < 0 ||
    input.droppedSegmentCount! * 2 >= input.rawGpsCount - 1 ||
    input.segments.some((s) =>
      !Number.isFinite(s.durationSec) || s.durationSec < 0 ||
      !Number.isFinite(s.distanceM) || s.distanceM < 0
    ) ||
    validSeconds <= badSeconds
  ) {
    return unverified("outdoor_gps_segments_not_corroborated", evidence);
  }
  const speedLimitMs = cycling ? 20 : activity === "walking" ? 3 : 7.2;
  if (
    input.replay?.edges?.some((edge) =>
      edge.distanceM / ((edge.endUs - edge.startUs) / 1_000_000) > speedLimitMs
    )
  ) {
    return unverified("outdoor_gps_speed_implausible", evidence);
  }
  if (input.scientificReconciliation?.selected !== true) {
    return unverified("client_measurement_not_corroborated", evidence);
  }
  if (!sources.includes("gps_accepted_edge_ticks")) {
    return unverified("recorded_gps_clock_or_alignment_unavailable", evidence);
  }
  const alignment = alignRecordedDistance({
    snapshot: input.adaptiveSnapshot,
    recordedDistanceKm: input.recordedDistanceKm!,
    sessionStartUs: start,
    sessionEndUs: end,
    replay: input.replay,
    // Step and GPS callbacks have independent batch boundaries. Native count
    // evidence is checked above; GPS distance is checked edge-for-edge here.
    stepSpans: [{ startUs: start, endUs: end }],
  });
  if (!alignment.ok) {
    // Mixed source sessions can qualify as pedestrian workouts without claiming
    // independent GPS corroboration of their motion-derived distance.
    if (
      !cycling && steps &&
      alignment.reason === "non_gps_or_unreplayable_distance_source" &&
      input.adaptiveSnapshot != null && sources.some((source) =>
        stepSources.includes(source)
      ) &&
      input.replay?.edges &&
      input.replay.edges.reduce((sum, edge) => sum + edge.distanceM, 0) >=
        100 &&
      input.replay.edges.reduce(
          (sum, edge) => sum + edge.endUs - edge.startUs,
          0,
        ) >= 30_000_000
    ) {
      return valid("mixed_platform_steps_corroborated", {
        ...evidence,
        ...alignment.evidence,
        assurance:
          "platform_steps_only_mixed_distance_not_independently_replayed",
      }, { distance: false, duration, steps: true });
    }
    return unverified(alignment.reason, {
      ...evidence,
      ...alignment.evidence,
    });
  }
  const gpsSeconds = alignment.supportedUs / 1_000_000;
  const gpsMeters = Number(alignment.evidence.independently_aligned_distance_m);
  // The existing coverage partition quantizes once using largest remainders.
  // A component can be floor(us/1000) or ceil(us/1000), never another value.
  if (
    movingMs > Math.ceil(alignment.supportedUs / 1000)
  ) {
    return unverified("recorded_moving_time_not_aligned", {
      ...evidence,
      ...alignment.evidence,
    });
  }
  if (gpsSeconds < 30 || gpsMeters < 100) {
    return unverified("insufficient_sustained_gps_movement", {
      ...evidence,
      ...alignment.evidence,
    });
  }
  if (!distanceAvailable) {
    return unverified("recorded_distance_measurement_unavailable", {
      ...evidence,
      ...alignment.evidence,
    });
  }
  return valid(
    cycling
      ? "outdoor_gps_cycling_corroborated"
      : "outdoor_recorded_gps_edges_fully_aligned",
    {
      ...evidence,
      ...alignment.evidence,
      gps_seconds: gpsSeconds,
      gps_metres: gpsMeters,
      assurance: cycling
        ? "replayed_gps_edges_not_pedal_or_transport_mode_attestation"
        : "aligned_platform_steps_and_replayed_gps_edges",
    },
    { distance: true, duration, steps },
  );
}
