import { PGlite } from "npm:@electric-sql/pglite@0.3.13";
import { computeCanonicalMetrics } from "../../../backend/supabase/functions/deterministic-finalize-worker/index.ts";

const owner = "00000000-0000-0000-0000-000000000001";
const foreign = "00000000-0000-0000-0000-000000000002";
const migrationRoot = new URL(
  "../../../backend/supabase/migrations/",
  import.meta.url,
);
const migrations = [
  "202604130001_raw_tracking_tables.sql",
  "202607040002_raw_tracking_idempotency.sql",
  "202612020001_preserve_raw_gps_admission_flags.sql",
];
type Inputs = Parameters<typeof computeCanonicalMetrics>[0];
type Fix = Inputs["rawGpsPoints"][number];

function equal(actual: unknown, expected: unknown): void {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(
      `Expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`,
    );
  }
}

Deno.test("PostgreSQL exact-key conflict retains eligibility before worker audit", async () => {
  const db = new PGlite();
  try {
    await db.exec(`
      create role anon;
      create role authenticated;
      create role service_role bypassrls;
      create schema auth;
      create function auth.uid() returns uuid language sql stable
      as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
      grant usage on schema auth to authenticated;
      create table public.workout_sessions (id uuid primary key, user_id uuid not null);
      grant select on public.workout_sessions to authenticated;
    `);
    for (const name of migrations) {
      await db.exec(await Deno.readTextFile(new URL(name, migrationRoot)));
    }
    await db.exec(`
      grant select, insert on public.raw_gps_points to authenticated;
      grant select on public.raw_gps_points to service_role;
      insert into public.workout_sessions values
        ('00000000-0000-0000-0000-000000000101', '${owner}'),
        ('00000000-0000-0000-0000-000000000102', '${owner}'),
        ('00000000-0000-0000-0000-000000000103', '${foreign}');
    `);
    const iso = (sec: number) =>
      new Date(Date.UTC(2026, 11, 2, 0, 0, sec)).toISOString();
    const ordinary = "geolocator_position_stream";
    const future = "geolocator_position_stream_recovery_future_at_receipt";
    const workout = (index: number) =>
      `00000000-0000-0000-0000-00000000010${index}`;
    function insert(id: string, sec: number, source: string, longitude = 106) {
      return db.query(
        `insert into public.raw_gps_points
          (workout_id, timestamp, latitude, longitude, accuracy, speed, device_source)
          values ($1, $2, $3, $4, 5, 2, $5)
          on conflict (workout_id, timestamp, latitude, longitude) do nothing`,
        [id, iso(sec), 10 + sec * .00001, longitude, source],
      );
    }

    await insert(workout(3), 3, ordinary);
    await db.exec(
      `set role authenticated; set request.jwt.claim.sub = '${owner}';`,
    );
    for (
      const [index, first, second] of [
        [1, ordinary, future],
        [2, future, ordinary],
      ] as const
    ) {
      for (const sec of [0, 2, 4, 6]) {
        await insert(workout(index), sec, ordinary);
      }
      await insert(workout(index), 3, first);
      await insert(workout(index), 3, second);
      await insert(workout(index), 3, future);
    }
    const denied = await insert(workout(3), 3, future).then(
      () => false,
      (error) => error.code === "42501",
    );
    equal(denied, true);
    const directWrite = await db.query(
      "insert into public.raw_gps_future_observations values ($1, $2, 10, 106, false)",
      [workout(1), iso(6)],
    ).then(() => false, (error) => error.code === "42501");
    equal(directWrite, true);
    await db.exec("reset role; set role service_role");
    const audits = [];
    for (const [index, first] of [[1, ordinary], [2, future]] as const) {
      const id = workout(index);
      const observed = await db.query<Fix>(
        `select timestamp::text, latitude, longitude, altitude, speed,
            accuracy, heading, device_source, has_future_at_receipt,
            has_future_recovery_at_receipt
         from public.raw_gps_points_for_audit
         where workout_id = $1 order by timestamp`,
        [id],
      );
      equal(observed.rows.length, 5);
      equal(observed.rows[2].device_source, first);
      equal(observed.rows[2].has_future_at_receipt, true);
      equal(observed.rows[2].has_future_recovery_at_receipt, true);
      const scored = computeCanonicalMetrics({
        workout: {
          id,
          user_id: owner,
          activity_type: "walking",
          mode: "outdoor",
          started_at: iso(0),
          ended_at: iso(7),
          duration_sec: 7,
          moving_time_sec: null,
          distance_km: null,
          avg_speed_kmh: null,
          calories_kcal: null,
          steps: null,
        },
        rawGpsPoints: observed.rows.map((fix) => ({
          ...fix,
          timestamp: new Date(fix.timestamp).toISOString(),
        })),
        rawStepIntervals: [],
        userProfile: null,
      });
      audits.push(scored.segmentAudits.map((segment) => [
        segment.startedAt,
        segment.endedAt,
        segment.distanceM,
      ]));
    }
    equal(audits[0], audits[1]);
    equal(audits[0], [[iso(0), iso(2), 2.22], [iso(4), iso(6), 2.22]]);
    const custody = await db.query(
      "select count(*)::int as n from public.raw_gps_future_observations",
    );
    equal(custody.rows, [{ n: 2 }]);
  } finally {
    await db.close();
  }
});

const runningFixture = Deno.env.get("AETRON_P0_WORKER_INPUT");
Deno.test({
  name: "Running preserves client meters and native count through worker",
  ignore: !runningFixture,
  async fn() {
    const input = JSON.parse(
      await Deno.readTextFile(runningFixture!),
    ) as Inputs;
    const report = computeCanonicalMetrics(input);
    equal(input.workout.steps, 8);
    equal(report.steps, input.workout.steps);
    equal(report.distanceKm, input.workout.distance_km);
  },
});
