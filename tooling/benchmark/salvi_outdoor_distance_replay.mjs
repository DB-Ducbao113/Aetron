import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { Script } from "node:vm";

const [sourcePath, replayPath, workerPath] = process.argv.slice(2);
assert(
  sourcePath && replayPath && workerPath,
  "Pass Salvi Appendix 2, the GPS replay JSON, and the worker report JSON.",
);

const source = readFileSync(sourcePath, "utf8");
const sourceSha256 = createHash("sha256").update(source).digest("hex");
assert.equal(
  sourceSha256,
  "ad18c54f29a319afec369f029317c632421a3283880c02b7d9468f268c329d5d",
);
// Expose the published functions for replay without rewriting their bodies.
const author = new Script(
  `${source}\n({addPosition, startTest, stopTest, getDistance, isSignalOK})`,
);
const replay = JSON.parse(readFileSync(replayPath, "utf8"));
const worker = JSON.parse(readFileSync(workerPath, "utf8"));
assert.equal(replay.activity, worker.activity);
assert.equal(replay.sessions.length, worker.sessions.length);

const sessions = replay.sessions.map((row, index) => {
  const baseline = worker.sessions[index];
  assert.equal(row.session, baseline.session);
  assert.equal(row.reference_distance_m, baseline.reference_distance_m);

  const algorithm = author.runInNewContext();
  const fixes = row.worker_input.rawGpsPoints;
  assert(fixes.length >= 2 && row.reference_distance_m > 0, row.session);
  let signalFirstPassedAt = null;
  for (const [index, fix] of fixes.entries()) {
    const timestamp = Date.parse(fix.timestamp);
    algorithm.addPosition({
      timestamp,
      coords: {
        latitude: fix.latitude,
        longitude: fix.longitude,
        accuracy: fix.accuracy,
        altitude: fix.altitude,
      },
    });
    if (algorithm.isSignalOK()) signalFirstPassedAt ??= timestamp;
    // Start at the shared RTK window boundary. These GPS replays have no steps
    // and may lack altitude, so the authors' signal check is reported separately.
    if (index === 0) algorithm.startTest();
  }
  const salviLive = algorithm.getDistance();
  algorithm.stopTest();
  const salviFinal = algorithm.getDistance();
  const distances = {
    ...baseline.distance_m,
    salvi_live: salviLive,
    salvi_final: salviFinal,
  };
  assert(Object.values(distances).every(Number.isFinite), row.session);
  return {
    session: row.session,
    reference_distance_m: row.reference_distance_m,
    signal_first_passed_at: signalFirstPassedAt,
    distance_m: distances,
    salvi_final_minus_live_m: salviFinal - salviLive,
  };
});

assert(sessions.length > 0);
const mean = (values) =>
  values.reduce((total, value) => total + value, 0) /
  values.length;
const summary = Object.fromEntries(
  Object.keys(sessions[0].distance_m)
    .map((method) => {
      const errors = sessions.map((row) =>
        (row.distance_m[method] - row.reference_distance_m) /
        row.reference_distance_m
      );
      return [method, {
        mean_absolute_error_pct: mean(errors.map(Math.abs)) * 100,
        mean_signed_error_pct: mean(errors) * 100,
      }];
    }),
);

console.log(JSON.stringify(
  {
    salvi_appendix_sha256: sourceSha256,
    activity: replay.activity,
    sessions_passing_salvi_signal_check: sessions.filter((row) =>
      row.signal_first_passed_at !== null
    ).length,
    sessions_changing_after_salvi_stop:
      sessions.filter((row) => Math.abs(row.salvi_final_minus_live_m) > 1e-8)
        .length,
    summary,
    sessions,
  },
  null,
  2,
));
