import { computeCanonicalMetrics } from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";

type Coordinate = [latitude: number, longitude: number];
type Point = Parameters<
  typeof computeCanonicalMetrics
>[0]["rawGpsPoints"][number];
type Match = { point: Point; truth: Coordinate };
const radiusM = 6_371_000; // Same fixed spherical arithmetic as the worker.
const radians = Math.PI / 180;

function arc(a: Coordinate, b: Coordinate) {
  const [latA, latB] = [a[0] * radians, b[0] * radians];
  const dLon = (b[1] - a[1]) * radians;
  const h = Math.sin((latB - latA) / 2) ** 2 +
    Math.cos(latA) * Math.cos(latB) * Math.sin(dLon / 2) ** 2;
  return 2 * radiusM * Math.asin(Math.sqrt(Math.min(1, h)));
}

function distance(knots: Coordinate[]) {
  return knots.slice(1).reduce(
    (sum, value, i) => sum + arc(knots[i], value),
    0,
  );
}

function csv(path: string) {
  return Deno.readTextFileSync(path).trim().split(/\r?\n/).slice(1)
    .map((row) => row.split(","));
}

function matchRuns(folder: string) {
  const truth = new Map<number, Coordinate>(
    csv(`${folder}/truth.csv`).filter((row) =>
      row[3] === "GNSSPhaseMeasuredRTK"
    )
      .map((row) => [Number(row[0]), [Number(row[1]), Number(row[2])]]),
  );
  const runs: Match[][] = [];
  let run: Match[] = [];
  let last: number | undefined;
  for (const row of csv(`${folder}/raw_gps.csv`)) {
    const time = Number(row[0]);
    const reference = truth.get(time);
    if (!reference || (last !== undefined && time <= last)) {
      if (run.length > 1) runs.push(run);
      run = [];
    }
    last = time;
    if (reference) {
      const speed = row[4] === "" ? null : Number(row[4]);
      run.push({
        point: {
          timestamp: new Date(time).toISOString(),
          latitude: Number(row[1]),
          longitude: Number(row[2]),
          accuracy: Number(row[5]),
          speed: speed != null && speed >= 0 ? speed : null,
          altitude: null,
          heading: null,
          device_source: "stage_replay",
        },
        truth: reference,
      });
    }
  }
  if (run.length > 1) runs.push(run);
  return runs;
}

function paths(root: string): string[] {
  return [...Deno.readDirSync(root)].flatMap((entry) => {
    if (entry.isDirectory) return paths(`${root}/${entry.name}`);
    return entry.name === "raw_gps.csv" ? [root] : [];
  }).sort();
}

function study(activityType: string, root: string) {
  const folders = paths(root);
  const errors: [number, number][] = [];
  const reasons: Record<string, number> = {};
  let phases = 0;
  let edges = 0;
  for (const folder of folders) {
    const runs = matchRuns(folder);
    if (!runs.length) continue;
    let raw = 0;
    let worker = 0;
    let reference = 0;
    for (const run of runs) {
      const points = run.map((fix) => fix.point);
      raw += distance(points.map((p) => [p.latitude, p.longitude]));
      reference += distance(run.map((fix) => fix.truth));
      const start = points[0].timestamp;
      const end = points.at(-1)!.timestamp;
      const metrics = computeCanonicalMetrics({
        workout: {
          id: "00000000-0000-0000-0000-000000000001",
          user_id: "00000000-0000-0000-0000-000000000002",
          activity_type: activityType,
          mode: "outdoor",
          started_at: start,
          ended_at: end,
          duration_sec: (Date.parse(end) - Date.parse(start)) / 1000,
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
      worker += metrics.distanceKm * 1000;
      for (const audit of metrics.segmentAudits) {
        reasons[audit.reason] = (reasons[audit.reason] ?? 0) + 1;
      }
      phases++;
      edges += points.length - 1;
    }
    errors.push([raw - reference, worker - reference]);
  }
  if (!errors.length) {
    throw new Error(`No phase RTK support for ${activityType}`);
  }
  const mae = (i: 0 | 1) =>
    errors.reduce((sum, error) => sum + Math.abs(error[i]), 0) / errors.length;
  return {
    offered_tracks: folders.length,
    supported_tracks: errors.length,
    contiguous_runs: phases,
    matched_edges: edges,
    raw_total_mae_m: mae(0),
    worker_total_mae_m: mae(1),
    worker_audit_reasons: reasons,
  };
}

const [walking, cycling] = Deno.args;
if (!walking || !cycling) {
  throw new Error("Specify the Walking and Cycling roots");
}
console.log(JSON.stringify(
  {
    walking: study("walking", walking),
    cycling: study("cycling", cycling),
  },
  null,
  2,
));
