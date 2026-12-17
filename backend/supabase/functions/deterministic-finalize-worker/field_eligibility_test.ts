import {
  assert,
  assertEquals,
  assertThrows,
} from "https://deno.land/std@0.224.0/assert/mod.ts";
import { computeCanonicalMetrics, evaluateWorkoutCredit } from "./index.ts";
import { replayGpsEligibilityModes } from "./gnss_eligibility_replay.ts";
import { utcMicroseconds } from "./eligibility_evidence_alignment.ts";

// Explicit opt-in: private phone archives stay outside the repository.
const archive = Deno.env.get("USER1_FIELD_ARCHIVE");
for (
  const [index, id] of [[0, "ab2df6c9-bf20-4eb8-8502-f1b8e1dc4d7c"], [
    1,
    "2fd37681-49c7-4ef9-b7f7-2e5e723c1525",
  ]] as const
) {
  Deno.test({
    name:
      `private fixed phone replay #${index}: independent adaptive GNSS correction replay grants valid distance and workout credit`,
    ignore: !archive,
    fn: async () => {
      const workout = JSON.parse(
        await Deno.readTextFile(
          `${archive}/worker1_replay_${index}_aligned.json`,
        ),
      );
      workout.user_id = "private-replay-owner";
      const gps = JSON.parse(
        await Deno.readTextFile(`${archive}/raw_gps_${index}_${id}.json`),
      );
      const metrics = computeCanonicalMetrics({
        workout,
        rawGpsPoints: gps,
        rawStepIntervals: [],
        userProfile: null,
      });
      const decision = evaluateWorkoutCredit(workout, gps, [], metrics);
      console.log(`PRIVATE_ELIGIBILITY #${index}`, JSON.stringify(decision));
      assertEquals(metrics.distanceKm, workout.distance_km);
      assertEquals(decision.status, "valid");
      const credit = decision.evidence.credit_contract as Record<
        string,
        unknown
      >;
      assertEquals(credit.distance, true);
      assertEquals(credit.workout, true);
      assertEquals(credit.distance_km, workout.distance_km);
      assertEquals(decision.evidence.replay_mode, "debug");
      assert(
        Number(decision.evidence.absolute_aligned_distance_error_m) < 1e-6,
      );
    },
  });
}

const ids = [
  "ab2df6c9-bf20-4eb8-8502-f1b8e1dc4d7c",
  "2fd37681-49c7-4ef9-b7f7-2e5e723c1525",
];
const production = Deno.env.get("USER1_P02_PRODUCTION_REPLAY");
async function load(index: number, mode = "debug") {
  const directory = mode === "production" ? production : archive;
  const workout = JSON.parse(
    await Deno.readTextFile(
      `${directory}/worker1_replay_${index}_aligned.json`,
    ),
  );
  workout.user_id = "private-replay-owner";
  const gps = JSON.parse(
    await Deno.readTextFile(`${archive}/raw_gps_${index}_${ids[index]}.json`),
  );
  return { workout, gps };
}
function run(
  workout: Parameters<typeof computeCanonicalMetrics>[0]["workout"],
  gps: Parameters<typeof evaluateWorkoutCredit>[1],
) {
  const metrics = computeCanonicalMetrics({
    workout,
    rawGpsPoints: gps,
    rawStepIntervals: [],
    userProfile: null,
  });
  return evaluateWorkoutCredit(workout, gps, [], metrics);
}
// Keep all redundant custody fields consistent so forgery reaches the independent
// edge guard rather than merely failing JSON/scalar consistency first.
function recalculate(workout: Awaited<ReturnType<typeof load>>["workout"]) {
  const c = workout.client_research_result_json,
    a = c.audit,
    s = a.adaptive_tracking;
  for (let i = 0; i < s.intervals.length; i++) {
    const interval = s.intervals[i];
    interval.meters = s.eligibility_gps_edges.edges.filter((
      e: { epoch: number; start_us: number; end_us: number },
    ) =>
      e.epoch === interval.epoch && e.start_us >= interval.start_us &&
      e.end_us <= interval.end_us
    )
      .reduce((n: number, e: { meters: number }) => n + e.meters, 0);
  }
  const total = s.intervals.reduce(
    (n: number, i: { meters: number }) => n + i.meters,
    0,
  );
  s.distance_m = total;
  s.distance_km = total / 1000;
  s.avg_speed_kmh = total * 3600 / s.elapsed_active_ms;
  s.avg_pace_min_per_km = s.elapsed_active_ms / (60 * total);
  a.gps_live_distance_m = total;
  workout.distance_km = c.distance_km = total / 1000;
  workout.avg_speed_kmh = c.avg_speed_kmh = s.avg_speed_kmh;
}
for (const mode of ["debug", "production"]) {
  for (const index of [0, 1]) {
    const ignore = !archive || (mode === "production" && !production);
    Deno.test({
      name:
        `private ${mode} #${index}: complete mode and nanometre-scale alignment`,
      ignore,
      fn: async () => {
        const { workout, gps } = await load(index, mode);
        const decision = run(workout, gps);
        assertEquals(decision.status, "valid");
        assertEquals(decision.evidence.replay_mode, mode);
        assert(
          Number(decision.evidence.absolute_aligned_distance_error_m) < 1e-6,
        );
        const credit = decision.evidence.credit_contract as Record<
          string,
          unknown
        >;
        assertEquals(credit.distance, true);
        assertEquals(credit.workout, true);
      },
    });
    for (
      const tamper of [
        "single_edge_plus_2m",
        "inflate_5_percent",
        "same_total_edge_swap",
      ]
    ) {
      Deno.test({
        name:
          `private ${mode} #${index}: ${tamper} fails strict independent discrepancy`,
        ignore,
        fn: async () => {
          const { workout, gps } = await load(index, mode);
          const edges =
            workout.client_research_result_json.audit.adaptive_tracking
              .eligibility_gps_edges.edges;
          if (tamper === "inflate_5_percent") {
            for (const edge of edges) edge.meters *= 1.05;
          } else {
            edges[0].meters += 2;
            if (tamper === "same_total_edge_swap") {
              edges.find((e: { meters: number }, i: number) =>
                i > 5 && e.meters > 3
              ).meters -= 2;
            }
          }
          recalculate(workout);
          const decision = run(workout, gps);
          console.log(
            `TAMPER ${mode} #${index} ${tamper}`,
            decision.status,
            decision.reasons,
          );
          assertEquals(decision.status, "unverified");
          assertEquals(decision.reasons, ["aligned_gps_distance_discrepancy"]);
          assertEquals(
            (decision.evidence.credit_contract as Record<string, unknown>)
              .distance,
            false,
          );
        },
      });
    }
  }
}
for (const index of [0, 1]) {
  for (
    const tamper of [
      "swapped_raw",
      "swapped_geometry_same_count",
      "clock_reversal",
      "mocked",
      "receipt_reversal",
      "missing_uncertainty",
    ]
  ) {
    Deno.test({
      name: `private adaptive GNSS correction #${index}: ${tamper} remains fail closed`,
      ignore: !archive,
      fn: async () => {
        const { workout, gps } = await load(index);
        if (tamper === "swapped_raw") {
          gps.splice(0, gps.length, ...(await load(1 - index)).gps);
        }
        if (tamper === "swapped_geometry_same_count") {
          const other = (await load(1 - index)).gps;
          for (let i = 0; i < gps.length; i++) {
            const replacement =
              other[Math.floor(i * (other.length - 1) / (gps.length - 1))];
            gps[i].latitude = replacement.latitude;
            gps[i].longitude = replacement.longitude;
          }
        }
        if (tamper === "clock_reversal") {
          const metrics = computeCanonicalMetrics({
            workout,
            rawGpsPoints: gps,
            rawStepIntervals: [],
            userProfile: null,
          });
          workout.client_research_result_json.audit.coverage.clock_basis
            .wall_clock_reversal_observed = true;
          const coverage = metrics.routeMatchMetricsJson.coverage as {
            clock_basis: { wall_clock_reversal_observed: boolean };
          };
          coverage.clock_basis.wall_clock_reversal_observed = true;
          const decision = evaluateWorkoutCredit(workout, gps, [], metrics);
          assertEquals(decision.status, "unverified");
          assertEquals(decision.reasons, [
            "measurement_coverage_or_clock_uncertain",
          ]);
          // Re-entering canonical computation is stricter still: reject custody.
          assertThrows(
            () => run(workout, gps),
            Error,
            "ADAPTIVE_CANONICAL_INVALID",
          );
          return;
        }
        if (tamper === "mocked") {
          gps[20].is_mocked = true;
        }
        if (tamper === "receipt_reversal") {
          gps[20].received_at = gps[18].received_at;
        }
        if (tamper === "missing_uncertainty") delete gps[20].speed_accuracy;
        const decision = run(workout, gps);
        console.log(
          `TAMPER #${index} ${tamper}`,
          decision.status,
          decision.reasons,
        );
        assertEquals(decision.status, "unverified");
        assertEquals(
          (decision.evidence.credit_contract as Record<string, unknown>)
            .workout,
          false,
        );
      },
    });
  }
}
Deno.test({
  name: "private adaptive GNSS correction: no mixing production/debug edges within one archive",
  ignore: !archive,
  fn: async () => {
    const { workout, gps } = await load(0);
    const candidates = [...replayGpsEligibilityModes(
      gps,
      workout.activity_type,
      workout.started_at,
      workout.ended_at,
    )];
    const start = utcMicroseconds(workout.started_at)!;
    const edges = workout.client_research_result_json.audit.adaptive_tracking
      .eligibility_gps_edges.edges;
    // Import complete production-only edge identities into a debug archive.
    const debugKeys = new Set(
      candidates[1].replay.edges!.map((e) => `${e.startUs}:${e.endUs}`),
    );
    const inserted = candidates[0].replay.edges!.filter((e) =>
      !debugKeys.has(`${e.startUs}:${e.endUs}`)
    );
    assert(inserted.length > 0);
    const chosen = inserted[0];
    const replacing = edges.filter((e: { start_us: number; end_us: number }) =>
      start + e.start_us < chosen.endUs && start + e.end_us > chosen.startUs
    );
    assert(replacing.length > 0);
    const kept = edges.filter((e: unknown) => !replacing.includes(e));
    kept.push({
      start_us: chosen.startUs - start,
      end_us: chosen.endUs - start,
      epoch: replacing[0].epoch,
      meters: chosen.distanceM,
      supported: true,
    });
    kept.sort((a: { start_us: number }, b: { start_us: number }) =>
      a.start_us - b.start_us
    );
    workout.client_research_result_json.audit.adaptive_tracking
      .eligibility_gps_edges.edges = kept;
    recalculate(workout);
    const decision = run(workout, gps);
    assertEquals(decision.status, "unverified");
    assertEquals(decision.evidence.replay_mode, null);
  },
});
for (const index of [0, 1]) {
  Deno.test({
    name: `private original short archive #${index} remains unverified`,
    ignore: !archive,
    fn: async () => {
      const sessions = JSON.parse(
        await Deno.readTextFile(`${archive}/user1_workout_sessions.json`),
      );
      const original = sessions.find((w: { id: string }) =>
        w.id === ids[index]
      );
      assert(original);
      const { gps } = await load(index);
      const decision = run(original, gps);
      console.log(
        `ORIGINAL #${index}`,
        original.distance_km,
        decision.status,
        decision.reasons,
      );
      assertEquals(decision.status, "unverified");
      assertEquals(
        (decision.evidence.credit_contract as Record<string, unknown>).workout,
        false,
      );
    },
  });
}
