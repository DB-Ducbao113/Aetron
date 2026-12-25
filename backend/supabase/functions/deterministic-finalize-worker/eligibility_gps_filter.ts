// Eligibility-only port of gps_smoothing_service.dart, extended_kalman_filter.dart,
// matrix_math_4x4.dart and adaptive_gnss_correction_engine.dart. Keep v1 constants
// and causal update order synchronized; this is not the Cartesian IAE filter.
export type Point = { latitude: number; longitude: number };
const rad = Math.PI / 180;
const radius = 6378137;
export const clamp = (v: number, lo: number, hi: number) =>
  Math.min(hi, Math.max(lo, v));
const degrees = (v: number) => ((v % 360) + 360) % 360;
const angle = (v: number) => {
  let a = v % (2 * Math.PI);
  if (a > Math.PI) a -= 2 * Math.PI;
  if (a < -Math.PI) a += 2 * Math.PI;
  return a;
};
export function bearing(a: Point, b: Point): number {
  const lat1 = a.latitude * rad, lat2 = b.latitude * rad;
  const dl = (b.longitude - a.longitude) * rad;
  return degrees(
    Math.atan2(
      Math.sin(dl) * Math.cos(lat2),
      Math.cos(lat1) * Math.sin(lat2) -
        Math.sin(lat1) * Math.cos(lat2) * Math.cos(dl),
    ) / rad,
  );
}
// Geolocator's distanceBetween uses this radius and asin convention.
export function metres(a: Point, b: Point): number {
  const dlat = (b.latitude - a.latitude) * rad;
  const dlon = (b.longitude - a.longitude) * rad;
  const h = Math.sin(dlat / 2) ** 2 + Math.sin(dlon / 2) ** 2 *
      Math.cos(a.latitude * rad) * Math.cos(b.latitude * rad);
  return radius * 2 * Math.asin(Math.sqrt(h));
}

// latlong2 0.9.1 Distance(roundResult:false) uses WGS84 Vincenty,
// whereas the distance proposal uses Geolocator Haversine above.
export function preciseMetres(a: Point, b: Point): number {
  const polar = 6356752.314245, f = 1 / 298.257223563;
  const l = b.longitude * rad - a.longitude * rad;
  const u1 = Math.atan((1 - f) * Math.tan(a.latitude * rad));
  const u2 = Math.atan((1 - f) * Math.tan(b.latitude * rad));
  const s1 = Math.sin(u1),
    c1 = Math.cos(u1),
    s2 = Math.sin(u2),
    c2 = Math.cos(u2);
  let lambda = l,
    sinSigma = 0,
    cosSigma = 0,
    sigma = 0,
    cosSqAlpha = 0,
    c2m = 0;
  let converged = false;
  for (let i = 0; i < 200; i++) {
    const sl = Math.sin(lambda), cl = Math.cos(lambda);
    sinSigma = Math.sqrt((c2 * sl) ** 2 + (c1 * s2 - s1 * c2 * cl) ** 2);
    if (sinSigma === 0) return 0;
    cosSigma = s1 * s2 + c1 * c2 * cl;
    sigma = Math.atan2(sinSigma, cosSigma);
    const sa = c1 * c2 * sl / sinSigma;
    cosSqAlpha = 1 - sa * sa;
    c2m = cosSigma - 2 * s1 * s2 / cosSqAlpha;
    if (Number.isNaN(c2m)) c2m = 0;
    const c = f / 16 * cosSqAlpha * (4 + f * (4 - 3 * cosSqAlpha));
    const prior = lambda;
    lambda = l + (1 - c) * f * sa * (sigma + c * sinSigma *
            (c2m + c * cosSigma * (-1 + 2 * c2m * c2m)));
    if (Math.abs(lambda - prior) <= 1e-12) {
      converged = true;
      break;
    }
  }
  if (!converged) throw new Error("Vincenty did not converge");
  const us = cosSqAlpha * (radius * radius - polar * polar) / (polar * polar);
  const aa = 1 + us / 16384 * (4096 + us * (-768 + us * (320 - 175 * us)));
  const bb = us / 1024 * (256 + us * (-128 + us * (74 - 47 * us)));
  const ds = bb * sinSigma * (c2m + bb / 4 * (cosSigma * (-1 + 2 * c2m * c2m) -
        bb / 6 * c2m * (-3 + 4 * sinSigma * sinSigma) * (-3 + 4 * c2m * c2m)));
  return polar * aa * (sigma - ds);
}

type Matrix = number[];
const diag = (...d: number[]): Matrix =>
  Array.from({ length: 16 }, (_, i) => i % 5 === 0 ? d[i / 5] : 0);
const identity = () => diag(1, 1, 1, 1);
const transpose = (m: Matrix) =>
  m.map((_, i) => m[(i % 4) * 4 + Math.floor(i / 4)]);
const add = (a: Matrix, b: Matrix) => a.map((v, i) => v + b[i]);
function mul(a: Matrix, b: Matrix): Matrix {
  const out = Array(16).fill(0);
  for (let r = 0; r < 4; r++) {
    for (let c = 0; c < 4; c++) {
      for (let k = 0; k < 4; k++) out[r * 4 + c] += a[r * 4 + k] * b[k * 4 + c];
    }
  }
  return out;
}
function stabilize(p: Matrix) {
  for (let r = 0; r < 4; r++) {
    for (let c = r + 1; c < 4; c++) {
      const a = (p[r * 4 + c] + p[c * 4 + r]) * 0.5;
      p[r * 4 + c] = p[c * 4 + r] = Number.isFinite(a) ? a : 0;
    }
  }
  for (let i = 0; i < 4; i++) {
    if (!Number.isFinite(p[i * 5]) || p[i * 5] < 1e-4) p[i * 5] = 1e-4;
  }
  for (let r = 0; r < 4; r++) {
    for (let c = r + 1; c < 4; c++) {
      const bound = 0.999 * Math.sqrt(p[r * 5] * p[c * 5]);
      p[r * 4 + c] = p[c * 4 + r] = clamp(p[r * 4 + c], -bound, bound);
    }
  }
}
function inverse(m: number[], n: number): number[] {
  const a = [...m],
    b: number[] = Array.from(
      { length: n * n },
      (_, i) => Math.floor(i / n) === i % n ? 1 : 0,
    );
  for (let col = 0; col < n; col++) {
    let pivotRow = col, maxVal = Math.abs(a[col * n + col]);
    for (let row = col + 1; row < n; row++) {
      if (Math.abs(a[row * n + col]) > maxVal) {
        maxVal = Math.abs(a[row * n + col]);
        pivotRow = row;
      }
    }
    if (!Number.isFinite(maxVal) || maxVal < 1e-12) {
      throw new Error("Singular covariance");
    }
    if (pivotRow !== col) {
      for (let c = 0; c < n; c++) {
        [a[col * n + c], a[pivotRow * n + c]] = [
          a[pivotRow * n + c],
          a[col * n + c],
        ];
        [b[col * n + c], b[pivotRow * n + c]] = [
          b[pivotRow * n + c],
          b[col * n + c],
        ];
      }
    }
    const inv = 1 / a[col * n + col];
    for (let c = 0; c < n; c++) {
      a[col * n + c] *= inv;
      b[col * n + c] *= inv;
    }
    for (let row = 0; row < n; row++) {
      if (row !== col) {
        const factor = a[row * n + col];
        if (Math.abs(factor) > 1e-15) {
          for (let c = 0; c < n; c++) {
            a[row * n + c] -= factor * a[col * n + c];
            b[row * n + c] -= factor * b[col * n + c];
          }
        }
      }
    }
  }
  return b;
}

class Ekf {
  private origin: Point | null = null;
  private x = [0, 0, 0, 0];
  private p = identity();
  private outliers = 0;
  reset() {
    this.origin = null;
    this.outliers = 0;
  }
  private init(
    pt: Point,
    accuracy: number,
    speed: number,
    heading: number | null,
    reset = true,
  ) {
    this.origin = pt;
    this.x = [
      0,
      0,
      heading === null ? 0 : Math.max(0, speed),
      heading === null ? 0 : angle(heading * rad),
    ];
    const v = Math.max(2.25, clamp(accuracy, 1, 500) ** 2);
    this.p = diag(v, v, 4, heading === null ? Math.PI * Math.PI : 1);
    if (reset) this.outliers = 0;
  }
  private position(): Point {
    const o = this.origin!, cos = Math.cos(o.latitude * rad);
    return {
      latitude: o.latitude + this.x[1] / radius / rad,
      longitude: o.longitude +
        (Math.abs(cos) > 1e-7 ? this.x[0] / (radius * cos) / rad : 0),
    };
  }
  update(
    pt: Point,
    acc: number,
    speed: number,
    heading: number | null,
    seconds: number,
    activity: string,
  ) {
    if (!this.origin) {
      this.init(pt, acc, speed, heading);
      return { point: pt, applied: true };
    }
    const dt = Number.isFinite(seconds) && seconds > 0
      ? clamp(seconds, 0.05, 5)
      : 1;
    const v = this.x[2], sn = Math.sin(this.x[3]), cs = Math.cos(this.x[3]);
    this.x[0] += v * sn * dt;
    this.x[1] += v * cs * dt;
    const f = identity();
    f[2] = sn * dt;
    f[3] = v * cs * dt;
    f[6] = cs * dt;
    f[7] = -v * sn * dt;
    this.p = add(
      mul(mul(f, this.p), transpose(f)),
      diag(0.36 * dt, 0.36 * dt, 1.44 * dt, 0.25 * dt),
    );
    stabilize(this.p);

    const pred = this.position(),
      safeAcc = clamp(acc, 1, 500),
      safeSpeed = speed >= 0 ? speed : Math.max(0, this.x[2]);
    const yn = (pt.latitude - pred.latitude) * rad * radius;
    const ye = (pt.longitude - pred.longitude) * rad *
      Math.cos((pt.latitude + pred.latitude) * 0.5 * rad) * radius;
    const pe = clamp(this.p[0] > 0 ? this.p[0] : 4, 0.5, 10000);
    const pn = clamp(this.p[5] > 0 ? this.p[5] : 4, 0.5, 10000);
    const pc = clamp(
      this.p[1],
      -0.99 * Math.sqrt(pe * pn),
      0.99 * Math.sqrt(pe * pn),
    );
    const rm = Math.max(2.25, safeAcc * safeAcc), se = pe + rm, ssn = pn + rm;
    const determinant = se * ssn - pc * pc;
    const nis = (ye * ye * ssn - 2 * ye * yn * pc + yn * yn * se) /
      (determinant > 1e-4 ? determinant : rm * rm);
    const walk = activity === "walking", run = activity === "running";
    const deadband = safeSpeed < (walk ? 0.8 : run ? 1.2 : 1.8);
    const effectiveHeading = deadband ? null : heading;
    let multiplier = 1;
    if (!deadband && heading !== null) {
      let diff = Math.abs(heading - degrees(this.x[3] / rad));
      if (diff > 180) diff = 360 - diff;
      const ratio = diff / dt / (walk ? 20 : run ? 15 : 10);
      if (ratio > 1) {
        multiplier = Math.min(walk ? 3 : run ? 4 : 5, 1 + 0.8 * ratio * ratio);
      }
    }
    let applied = true, effectiveAcc = safeAcc;
    if (nis > 13.816) {
      if (++this.outliers >= 4) {
        this.outliers = 0;
        this.init(pt, Math.max(1.5, acc), speed, effectiveHeading, false);
        return { point: this.position(), applied: true };
      }
      applied = false;
    } else {
      this.outliers = 0;
      if (nis > 5.991) {
        effectiveAcc = Math.max(1.5, safeAcc) * Math.sqrt(nis / 5.991);
      }
      if (multiplier > 1) this.p[15] += 0.25 * dt * (multiplier - 1);
    }
    if (applied) this.measure(pt, effectiveAcc, speed, effectiveHeading, dt);
    this.x[2] = Math.max(0, this.x[2]);
    this.x[3] = angle(this.x[3]);
    return { point: this.position(), applied };
  }
  private measure(
    pt: Point,
    acc: number,
    speed: number,
    heading: number | null,
    dt: number,
  ) {
    const o = this.origin!;
    const zx = (pt.longitude - o.longitude) * rad * radius *
      Math.cos(o.latitude * rad);
    const zy = (pt.latitude - o.latitude) * rad * radius;
    const rpos = Math.max(2.25, clamp(acc, 1, 500) ** 2);
    const hasSpeed = Number.isFinite(speed) && speed >= 0;
    const hasHeading = heading !== null && heading >= 0 &&
      (!hasSpeed || speed > 0.6);
    const rhs = Math.max(
      0.04,
      clamp(
        clamp(acc, 1, 500) / (Math.max(1, hasSpeed ? speed : this.x[2]) * dt),
        0.1,
        1.25,
      ) ** 2,
    );
    const indices = hasSpeed && hasHeading
      ? [0, 1, 2, 3]
      : hasSpeed && speed > 0.6
      ? [0, 1, 2]
      : hasHeading
      ? [0, 1, 3]
      : [0, 1];
    const noise = [rpos, rpos, 1, rhs];
    const y = [
      zx - this.x[0],
      zy - this.x[1],
      speed - this.x[2],
      angle((heading ?? 0) * rad - this.x[3]),
    ];
    const n = indices.length;
    const s = indices.flatMap((r) =>
      indices.map((c) => this.p[r * 4 + c] + (r === c ? noise[r] : 0))
    );
    const si = inverse(s, n);
    const k = Array(16).fill(0);
    for (let r = 0; r < 4; r++) {
      for (let c = 0; c < n; c++) {
        for (let j = 0; j < n; j++) {
          k[r * 4 + indices[c]] += this.p[r * 4 + indices[j]] * si[j * n + c];
        }
      }
    }
    for (let r = 0; r < 4; r++) {
      let delta = 0;
      for (let c = 0; c < 4; c++) delta += k[r * 4 + c] * y[c];
      this.x[r] += delta;
    }
    const residual = identity().map((v, i) => v - k[i]);
    const r = diag(...noise.map((v, i) => indices.includes(i) ? v : 0));
    this.p = add(
      mul(mul(residual, this.p), transpose(residual)),
      mul(mul(k, r), transpose(k)),
    );
    stabilize(this.p);
  }
}

export class EligibilityGpsFilter {
  private ekf = new Ekf();
  private bearingAnchor: Point | null = null;
  seed(pt: Point) {
    this.ekf.reset();
    this.bearingAnchor = pt;
  }
  smooth(
    input: {
      point: Point;
      previous: Point;
      displayed: Point;
      accuracy: number;
      speed: number;
      speedAccuracy: number;
      seconds: number;
      gap: number;
      reset: boolean;
      activity: string;
    },
  ) {
    const {
      point,
      previous,
      displayed,
      accuracy,
      speed,
      speedAccuracy,
      seconds,
      gap,
      reset,
      activity,
    } = input;
    const distance = preciseMetres(previous, point);
    const stationary = !(speedAccuracy > 0 && Number.isFinite(speedAccuracy) &&
      speed > speedAccuracy) &&
      gap <= 0 &&
      distance <=
        (activity === "walking" ? 2.2 : activity === "cycling" ? 3.5 : 2.6) &&
      (speed >= 0 ? speed <= 0.8 : seconds > 0 && distance / seconds <= 0.8);
    const freeze = stationary &&
      distance <
        (activity === "walking" ? 1.6 : activity === "cycling" ? 2.5 : 2);
    if (reset || gap > 5) {
      this.seed(point);
      // Reset branch returns the raw point but also initializes EKF without bearing.
      this.ekf.update(point, accuracy, speed, null, seconds, activity);
      return { point, applied: true, stationary };
    }
    let heading: number | null = null;
    if (stationary || freeze) this.bearingAnchor = point;
    else {
      const anchor = this.bearingAnchor ?? previous;
      if (preciseMetres(anchor, point) >= 2) {
        heading = bearing(anchor, point);
        this.bearingAnchor = point;
      }
    }
    const result = this.ekf.update(
      point,
      accuracy,
      freeze ? 0 : speed,
      heading,
      seconds,
      activity,
    );
    return {
      point: !result.applied || freeze ? displayed : result.point,
      applied: result.applied,
      stationary,
    };
  }
}
