// Production streaming trajectory admission (quality gate disabled), not batch median/stay-point
// processing. Mirrors trajectory_outlier_detector.dart and kinematic_limits.dart.
import { bearing, type Point, preciseMetres } from "./eligibility_gps_filter.ts";

export type Capture = Point & {
  us: number;
  accuracy: number;
  speed: number;
  heading: number | null;
};
type Processed = Capture & {
  seconds: number;
  distance: number;
  impliedSpeed: number;
  bearing: number | null;
  gap: boolean;
};
export function limitsFor(activity: string) {
  return activity === "walking"
    ? {
      speed: 3.5,
      acceleration: 2.5,
      accuracy: 25,
      reversal: 140,
      minimum: 0.35,
      initial: 18,
      jump: 24,
      weak: 34,
      plausible: 3.2,
    }
    : activity === "running"
    ? {
      speed: 8,
      acceleration: 4.5,
      accuracy: 25,
      reversal: 140,
      minimum: 0.3,
      initial: 16,
      jump: 34,
      weak: 32,
      plausible: 7,
    }
    : {
      speed: 22,
      acceleration: 6,
      accuracy: 30,
      reversal: 130,
      minimum: 1.5,
      initial: 20,
      jump: 70,
      weak: 28,
      plausible: 15,
    };
}
export class TrajectoryAdmission {
  private previous: Processed | null = null;
  private twoAgo: Processed | null = null;
  private lastRawUs: number | null = null;
  constructor(private limits: ReturnType<typeof limitsFor>) {}
  process(p: Capture): { accepted: boolean; gap: boolean } {
    const prev = this.previous, two = this.twoAgo, l = this.limits;
    const rawSeconds = this.lastRawUs === null
      ? null
      : Math.trunc((p.us - this.lastRawUs) / 1000) / 1000;
    if (rawSeconds === null || rawSeconds > 0) this.lastRawUs = p.us;
    let bad = p.accuracy <= 0 || p.accuracy > l.accuracy || p.speed > l.speed;
    const seconds = prev === null ? 0 : (p.us - prev.us) / 1e6;
    const gap = prev !== null && ((rawSeconds ?? seconds) > 5 || seconds > 5);
    const distance = prev === null ? 0 : preciseMetres(prev, p);
    const forward = prev === null
      ? p.heading
      : distance > 0.1
      ? bearing(prev, p)
      : prev.bearing;
    let impliedSpeed = Math.max(0, p.speed);
    if (prev) {
      if (seconds <= 0) return { accepted: false, gap: false };
      const uncertainty = Math.sqrt(prev.accuracy ** 2 + p.accuracy ** 2);
      if (!gap) {
        impliedSpeed = distance / seconds;
        if (Math.max(0, distance - uncertainty) / seconds > l.speed) bad = true;
      }
      if (!gap && (!prev.gap || prev.impliedSpeed > 0) && seconds > 0.1) {
        const priorUncertainty = two && prev.seconds > 0
          ? Math.sqrt(two.accuracy ** 2 + prev.accuracy ** 2) / prev.seconds
          : 0;
        const acceleration = Math.max(
          0,
          Math.abs(impliedSpeed - prev.impliedSpeed) - uncertainty / seconds -
            priorUncertainty,
        ) / seconds;
        if (acceleration > l.acceleration) bad = true;
      }
      if (
        two && !gap && !prev.gap && seconds <= 4 && prev.bearing !== null &&
        forward !== null
      ) {
        const diff = Math.abs(prev.bearing - forward) % 360;
        if (
          Math.min(diff, 360 - diff) >= l.reversal && distance > 10 &&
          distance > uncertainty &&
          prev.distance > prev.accuracy + two.accuracy &&
          impliedSpeed > l.speed * 0.75
        ) bad = true;
      }
    }
    if (!bad) {
      this.twoAgo = prev;
      this.previous = {
        ...p,
        seconds,
        distance,
        impliedSpeed,
        bearing: forward,
        gap,
      };
    }
    return { accepted: !bad, gap: !bad && gap };
  }
}
