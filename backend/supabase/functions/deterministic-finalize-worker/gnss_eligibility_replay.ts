import {
  type EvidenceEdge,
  type ReplayEvidence,
  utcMicroseconds,
} from "./eligibility_evidence_alignment.ts";
import { bearing, metres, EligibilityGpsFilter, type Point } from "./eligibility_gps_filter.ts";
import { limitsFor, TrajectoryAdmission } from "./trajectory_admission.ts";

export const GPS_LEDGER_ALGORITHM = "aekf_4state_p02_bearing_ledger_v1";
export type ReplayGpsPoint = Point & {
  id?: number;
  timestamp: string;
  received_at?: string | null;
  accuracy: number | null;
  speed: number | null;
  speed_accuracy?: number | null;
  heading: number | null;
  device_source: string | null;
  is_mocked?: boolean | null;
  has_future_at_receipt?: boolean;
  has_future_recovery_at_receipt?: boolean;
};

/** Independent geometry only: no client routes, claimed metres, source epochs
 * or ledger edges are inputs. The caller retains raw audit/kinematic policy.
 * Replay may contain extra uncredited edges; alignment checks client custody.
 */
export function replayGpsEligibility(
  raw: readonly ReplayGpsPoint[],
  activityType: string,
  startedAt: string,
  endedAt: string | null,
): ReplayEvidence {
  return replay(raw, activityType, startedAt, endedAt, false);
}

// Approved compatibility set: existing release and default debug builds share
// the algorithm ID. Each candidate runs from scratch; never union their edges.
export function* replayGpsEligibilityModes(
  raw: readonly ReplayGpsPoint[],
  activityType: string,
  startedAt: string,
  endedAt: string | null,
) {
  yield {
    mode: "production" as const,
    replay: replayGpsEligibility(raw, activityType, startedAt, endedAt),
  };
  yield {
    mode: "debug" as const,
    replay: replay(raw, activityType, startedAt, endedAt, true),
  };
}

function replay(
  raw: readonly ReplayGpsPoint[],
  activityType: string,
  startedAt: string,
  endedAt: string | null,
  debug: boolean,
): ReplayEvidence {
  const start = utcMicroseconds(startedAt), end = utcMicroseconds(endedAt);
  const activity = activityType.toLowerCase();
  if (
    start === null || end === null || end <= start ||
    !["walking", "running", "cycling"].includes(activity) || raw.length > 100000
  ) return { edges: null };
  const limits = limitsFor(activity);
  const admission = new TrajectoryAdmission(debug ? { ...limits, accuracy: 100 } : limits),
    filter = new EligibilityGpsFilter();
  const edges: EvidenceEdge[] = [],
    stationarySpans: NonNullable<ReplayEvidence["stationarySpans"]> = [];
  let accepted: ReplayGpsPoint | null = null, acceptedUs = 0;
  let displayed: Point | null = null, priorRoute: Point | null = null;
  let rawUs = -Infinity, receiptUs = -Infinity, pendingGap = 0;
  let resetAnchor = false;
  let rejected = false, weak = false, priorStationary: number | null = null;
  let priorSpeed: { end: number; midpoint: number; speed: number } | null =
    null;
  const ids = new Set<number>();
  let previousRaw: ReplayGpsPoint | null = null;
  try {
    // Preserve archive order: sorting captures would conceal clock reversal.
    for (const p of raw) {
      const us = utcMicroseconds(p.timestamp),
        receipt = utcMicroseconds(p.received_at);
      if (
        us === null || receipt === null || !Number.isSafeInteger(p.id) ||
        p.id! <= 0 || ids.has(p.id!) ||
        us < rawUs || receipt < us || receipt < receiptUs ||
        p.is_mocked !== false ||
        p.has_future_at_receipt || p.has_future_recovery_at_receipt ||
        (p.device_source ?? "").includes("future_at_receipt")
      ) return { edges: null };
      ids.add(p.id!);
      if (us > end) continue;
      const rawGap = (us - rawUs) / 1e6;
      const validCoordinates = Number.isFinite(p.latitude) &&
        Math.abs(p.latitude) <= 90 &&
        Number.isFinite(p.longitude) && Math.abs(p.longitude) <= 180;
      const validSensor = validCoordinates && typeof p.accuracy === "number" &&
        Number.isFinite(p.accuracy) && p.accuracy > 0 &&
        typeof p.speed === "number" && Number.isFinite(p.speed);
      if (!validSensor) {
        // Invalid coordinates reset the client filter. Reject uncertain replay
        // rather than guessing the subsequent lifecycle/source state.
        return { edges: null };
      }
      const accuracy = p.accuracy!, speed = p.speed!;
      const speedAccuracy = p.speed_accuracy;
      // Missing uncertainty cannot silently select a different freeze branch.
      if (
        typeof speedAccuracy !== "number" || !Number.isFinite(speedAccuracy)
      ) return { edges: null };
      if (us === rawUs) {
        // Recovery and stream can report one capture with different geometry.
        // Audit both receipts; the duplicate cannot feed trajectory admission/adaptive GNSS correction or earn credit.
        if (
          previousRaw?.device_source !==
            "geolocator_position_stream_recovery" ||
          p.device_source !== "geolocator_position_stream"
        ) return { edges: null };
        receiptUs = receipt;
        previousRaw = p;
        continue;
      }
      rawUs = us;
      receiptUs = receipt;
      previousRaw = p;
      if (accepted && rawGap > 5) {
        pendingGap = Math.max(pendingGap, (us - acceptedUs) / 1e6);
      }
      const hardReject = speed > 80 ||
        (activity === "cycling" && (accuracy > 50 || speed > 25));
      const processed = hardReject
        ? { accepted: false, gap: false }
        : admission.process({ ...p, us, accuracy, speed });
      if (hardReject || !processed.accepted) {
        rejected = true;
        priorSpeed = null;
        if (accuracy > limits.accuracy) weak = true;
        continue;
      }
      if (!accepted) {
        if (accuracy > limits.initial || receipt - us > 5e6) continue;
        // Only an explicitly archived startup lock can initialize pre-Start state.
        if (us < start && p.device_source !== "startup_gps_lock") continue;
        accepted = p;
        acceptedUs = us;
        displayed = p;
        filter.seed(p);
        pendingGap = 0;
        rejected = false;
        resetAnchor = p.device_source === "startup_gps_lock";
        continue;
      }
      if (resetAnchor || rawGap > 5) {
        priorRoute = accepted;
        accepted = p;
        acceptedUs = us;
        displayed = p;
        filter.seed(p);
        pendingGap = 0;
        resetAnchor = false;
        rejected = false;
        priorStationary = null;
        priorSpeed = null;
        weak = false;
        continue;
      }
      const seconds = Math.trunc((us - acceptedUs) / 1000) / 1000;
      const distance = metres(accepted, p);
      const isGap = pendingGap > 5;
      if (!isGap && distance < (debug ? 0.25 : limits.minimum)) {
        // Tiny-segment skips never feed the EKF; they may suppress a later
        // unsupported chord but do not advance the accepted capture anchor.
        if (speed === 0 && speedAccuracy > 0) priorStationary = us;
        else priorStationary = null;
        weak = false;
        continue;
      }
      let breakRoute = isGap || (!debug && (
        (accuracy >= limits.weak && distance >= limits.jump) ||
        (seconds > 0 && distance >= limits.jump &&
          distance / seconds > limits.plausible) ||
        (weak && distance >= limits.jump * 0.65 && seconds > 0 &&
          distance / seconds > limits.plausible)
      ));
      if (!breakRoute && seconds > 0 && distance / seconds > 96) {
        rejected = true;
        priorSpeed = null;
        continue;
      }
      if (!breakRoute && priorRoute) {
        const diff = Math.abs(
          bearing(priorRoute, accepted) - bearing(accepted, p),
        );
        const resolvedPedestrian = activity !== "cycling" &&
          distance > 2 * accuracy;
        const cyclingResolved = activity !== "cycling" ||
          (distance > 2 * accuracy &&
            metres(priorRoute, accepted) > 2 * accuracy);
        if (
          Math.min(diff, 360 - diff) > 120 && distance < 20 &&
          !resolvedPedestrian && cyclingResolved
        ) {
          rejected = true;
          priorSpeed = null;
          continue;
        }
      }
      const gap = isGap
        ? Math.max(pendingGap, seconds)
        : breakRoute
        ? seconds
        : 0;
      const result = filter.smooth({
        point: p,
        previous: accepted,
        displayed: displayed!,
        accuracy,
        speed,
        speedAccuracy,
        seconds: gap > 0 ? gap : seconds,
        gap,
        reset: breakRoute || (gap === 0 && seconds > 5),
        activity,
      });
      if (!result.applied) {
        rejected = true;
        priorSpeed = null;
        priorStationary = null;
        weak = true;
        continue;
      }
      const reanchor = rejected;
      if (reanchor) breakRoute = true;
      const precedingStationary = priorStationary;
      const freezeMetrics = speed === 0 && speedAccuracy > 0 &&
        result.stationary;
      priorStationary = freezeMetrics ? us : null;
      let addDistance = !breakRoute && !freezeMetrics && !result.stationary;
      if (
        seconds > 5 && distance / seconds < 0.3 && speed <= 0 &&
        (speed === 0 && speedAccuracy > 0 || result.stationary)
      ) addDistance = false;
      const nextDisplayed: Point = reanchor
        ? result.point
        : breakRoute
        ? p
        : !addDistance
        ? displayed!
        : result.point;
      const proposal = addDistance ? metres(displayed!, nextDisplayed) : 0;
      const supported = proposal === 0 || precedingStationary === null ||
        precedingStationary <= acceptedUs;
      const span = (us - acceptedUs) / 1e6;
      const currentSpeed = proposal / span,
        midpoint = acceptedUs + Math.trunc((us - acceptedUs) / 2);
      const acceleration =
        priorSpeed?.end === acceptedUs && midpoint > priorSpeed.midpoint
          ? Math.abs(currentSpeed - priorSpeed.speed) * 1e6 /
            (midpoint - priorSpeed.midpoint)
          : 0;
      const kinematic = currentSpeed <= limits.speed &&
        acceleration <= limits.acceleration && span <= 5;
      if (
        !breakRoute && kinematic && acceptedUs >= start && us <= end &&
        supported
      ) {
        if (proposal > 0) {
          edges.push({ startUs: acceptedUs, endUs: us, distanceM: proposal });
        } else if (freezeMetrics) {
          stationarySpans.push({ startUs: acceptedUs, endUs: us });
        }
        priorSpeed = { end: us, midpoint, speed: currentSpeed };
      } else priorSpeed = null;
      priorRoute = accepted;
      accepted = p;
      acceptedUs = us;
      displayed = nextDisplayed;
      pendingGap = 0;
      rejected = false;
      weak = false;
    }
    return { edges, stationarySpans };
  } catch {
    // Numerical failure never falls back to raw/client metres for this version.
    return { edges: null };
  }
}
