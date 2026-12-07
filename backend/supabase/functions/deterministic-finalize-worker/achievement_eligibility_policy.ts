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
import {
  alignRecordedDistance,
  covers,
  mergeSpans,
  type ReplayEvidence,
  type TimeSpan,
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
}): Decision {
  const activity = input.activityType.toLowerCase();
  const mode = input.mode.toLowerCase();
  const support = {
    policy: "aligned_accepted_edges_v1",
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
  const start = utcMicroseconds(input.startedAt);
  const end = utcMicroseconds(input.endedAt);
  if (start === null || end === null || end <= start) {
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
  const stepSpans: TimeSpan[] = [];
  const ordered = [...input.rawSteps].sort((a, b) =>
    (utcMicroseconds(a.interval_start) ?? Infinity) -
    (utcMicroseconds(b.interval_start) ?? Infinity)
  );
  for (const step of ordered) {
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
    countedSteps += step.steps_count;
    if (!Number.isSafeInteger(countedSteps)) {
      return unverified("step_count_overflow");
    }
    supportedSeconds += (finish - begin) / 1_000_000;
    stepSpans.push({ startUs: begin, endUs: finish });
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
    return unverified("indoor_distance_evidence_unavailable", evidence);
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
  if (
    input.rawGpsCount < 2 || input.droppedSegmentCount !== 0 ||
    input.segments.length === 0 ||
    input.segments.some((s) =>
      s.status !== "valid" &&
      !(s.status === "invalid" && s.reason === "stationary_or_too_short" &&
        s.distanceM === 0)
    )
  ) {
    return unverified("outdoor_gps_segments_not_corroborated", evidence);
  }
  if (input.scientificReconciliation?.selected !== true) {
    return unverified("client_measurement_not_corroborated", evidence);
  }
  if (
    clock?.capture_clock_mapping !== "compatible_utc_wall" ||
    coverage.distance_time_alignment !== "aligned_gps_edges" ||
    !Array.isArray(coverage.moving_support_sources) ||
    coverage.moving_support_sources.length !== 1 ||
    coverage.moving_support_sources[0] !== "gps_accepted_edge_ticks"
  ) {
    return unverified("recorded_gps_clock_or_alignment_unavailable", evidence);
  }
  const alignment = alignRecordedDistance({
    snapshot: input.adaptiveSnapshot,
    recordedDistanceKm: input.recordedDistanceKm!,
    sessionStartUs: start,
    sessionEndUs: end,
    replay: input.replay,
    stepSpans: mergeSpans(stepSpans),
  });
  if (!alignment.ok) {
    return unverified(alignment.reason, {
      ...evidence,
      ...alignment.evidence,
    });
  }
  const movingSpans = mergeSpans(alignment.matchedSpans);
  const gpsSeconds = alignment.supportedUs / 1_000_000;
  const gpsMeters = Number(alignment.evidence.independently_aligned_distance_m);
  // The existing coverage partition quantizes once using largest remainders.
  // A component can be floor(us/1000) or ceil(us/1000), never another value.
  if (
    coverage.supported_moving_ms !== Math.floor(alignment.supportedUs / 1000) &&
    coverage.supported_moving_ms !== Math.ceil(alignment.supportedUs / 1000)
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
  // Step totals from a broad time window cannot be redistributed into a
  // smaller GPS-supported span. Both positive evidence timelines must align.
  if (
    !stepSpans.every((span) => covers(movingSpans, span.startUs, span.endUs))
  ) {
    return unverified("platform_steps_not_aligned_with_gps_movement", {
      ...evidence,
      ...alignment.evidence,
    });
  }
  const availability = coverage.metric_availability as
    | Record<string, unknown>
    | undefined;
  if (
    availability?.distance !== "available" &&
    availability?.distance !== "partial_estimate"
  ) {
    return unverified("recorded_distance_measurement_unavailable", {
      ...evidence,
      ...alignment.evidence,
    });
  }
  // Elapsed-time credit is intentionally narrower than distance credit:
  // no inferred pauses or unobserved stationary time. Step count is bound
  // to independently aligned moving spans, never prorated.
  const duration = Number.isSafeInteger(input.recordedDurationSec) &&
    input.recordedDurationSec! > 0 &&
    coverage.manual_paused_ms === 0 &&
    coverage.elapsed_active_ms === Math.floor((end - start) / 1000) &&
    coverage.supported_moving_ms === Math.floor(alignment.supportedUs / 1000) &&
    input.recordedDurationSec === Math.floor((end - start) / 1_000_000) &&
    covers(movingSpans, start, end);
  const steps = Number.isSafeInteger(input.recordedSteps) &&
    input.recordedSteps === countedSteps &&
    stepSpans.every((span) => covers(movingSpans, span.startUs, span.endUs));
  return {
    version: ELIGIBILITY_POLICY_VERSION,
    status: "valid",
    reasons: ["outdoor_recorded_gps_edges_fully_aligned"],
    evidence: {
      ...support,
      ...evidence,
      gps_seconds: gpsSeconds,
      gps_metres: gpsMeters,
      ...alignment.evidence,
      recorded_elapsed_sec: input.recordedDurationSec ?? null,
      unknown_active_ms: coverage.unknown_active_ms,
      assurance: "aligned_platform_steps_and_replayed_gps_edges",
      credit_contract: {
        version: 1,
        distance: true,
        duration,
        steps,
        calories: false,
        workout: true,
        personal_records: duration,
        distance_km: input.recordedDistanceKm,
        duration_sec: duration ? input.recordedDurationSec : null,
        steps_count: steps ? input.recordedSteps : null,
        calories_kcal: null,
      },
    },
  };
}
