import { computeCanonicalMetrics } from "../../backend/supabase/functions/deterministic-finalize-worker/index.ts";

type Location = { latitude: number; longitude: number };
type Snapshot = Location & { datetime: string; confidence: number };
type Reference = Location & { time: string };

const root = Deno.args[0];
if (!root) {
  throw new Error("Pass the directory containing fixes and ground-truth.");
}

const alternateWorker = Deno.args[1];
const finalize: typeof computeCanonicalMetrics = alternateWorker
  ? (await import(new URL(alternateWorker, import.meta.url).href))
    .computeCanonicalMetrics
  : computeCanonicalMetrics;

function distanceMeters(a: Location, b: Location): number {
  const radians = Math.PI / 180;
  const latA = a.latitude * radians;
  const latB = b.latitude * radians;
  const deltaLng = (b.longitude - a.longitude) * radians;
  const term = Math.sin((latB - latA) / 2) ** 2 +
    Math.cos(latA) * Math.cos(latB) * Math.sin(deltaLng / 2) ** 2;
  return 2 * 6_371_000 * Math.asin(Math.min(1, Math.sqrt(term)));
}

const runs = [];
for (let index = 0; index < 12; index++) {
  const session = `c${String(index).padStart(2, "0")}`;
  const snapshots: Snapshot[] = JSON.parse(
    Deno.readTextFileSync(`${root}/fixes/${session}.json`),
  );
  const truth: Reference[] = JSON.parse(
    Deno.readTextFileSync(`${root}/ground-truth/${session}.json`),
  );
  const utcDay = new Date(snapshots[0].datetime).toISOString().slice(0, 10);
  const referenceBySecond = new Map<number, Reference | null>();
  for (const sample of truth) {
    const second = Date.parse(`${utcDay}T${sample.time}Z`) / 1000;
    referenceBySecond.set(
      second,
      referenceBySecond.has(second) ? null : sample,
    );
  }

  const matched = new Map<number, { sample: Snapshot; offset: number }>();
  for (const sample of snapshots) {
    if (
      !Number.isFinite(sample.latitude) || !Number.isFinite(sample.longitude) ||
      !Number.isFinite(sample.confidence) || sample.confidence <= 0
    ) continue;
    const time = Date.parse(sample.datetime) / 1000;
    const second = Math.round(time);
    if (!referenceBySecond.get(second)) continue;
    const offset = Math.abs(time - second);
    if (offset < (matched.get(second)?.offset ?? Infinity)) {
      matched.set(second, { sample, offset });
    }
  }
  const seconds = [...matched.keys()].sort((a, b) => a - b);
  if (seconds.length < 2) throw new Error(`No RTK interval for ${session}`);
  const start = seconds[0];
  const end = seconds.at(-1)!;
  const reference = [...referenceBySecond.entries()]
    .filter(([second, sample]) => start <= second && second <= end && sample)
    .sort(([a], [b]) => a - b)
    .map(([, sample]) => sample!);
  const referenceMeters = reference.slice(1).reduce(
    (total, sample, index) => total + distanceMeters(reference[index], sample),
    0,
  );
  if (referenceMeters <= 0) throw new Error(`Empty RTK path for ${session}`);

  const metrics = finalize({
    workout: {
      id: session,
      user_id: "offline_research",
      activity_type: "cycling",
      mode: "outdoor",
      started_at: matched.get(start)!.sample.datetime,
      ended_at: matched.get(end)!.sample.datetime,
      duration_sec: end - start,
      moving_time_sec: null,
      distance_km: null,
      avg_speed_kmh: null,
      calories_kcal: null,
      steps: null,
    },
    rawGpsPoints: seconds.map((second) => {
      const { sample } = matched.get(second)!;
      return {
        timestamp: sample.datetime,
        latitude: sample.latitude,
        longitude: sample.longitude,
        accuracy: sample.confidence,
        altitude: null,
        speed: null,
        heading: null,
        device_source: null,
      };
    }),
    rawStepIntervals: [],
    userProfile: null,
  });
  runs.push({
    session,
    raw_samples: seconds.length,
    reference_m: referenceMeters,
    worker_m: metrics.distanceKm * 1000,
    error_pct: 100 * Math.abs(metrics.distanceKm * 1000 / referenceMeters - 1),
    cycling_spike_points:
      metrics.routeMatchMetricsJson.cycling_spike_point_count,
  });
}

console.log(JSON.stringify(
  {
    mean_distance_error_pct: runs.reduce((sum, run) => sum + run.error_pct, 0) /
      runs.length,
    runs,
  },
  null,
  2,
));
