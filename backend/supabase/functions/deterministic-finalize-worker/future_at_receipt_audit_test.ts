import { computeCanonicalMetrics } from "./index.ts";
import futureFixture from "../../../../docs/research/wp14_future_ingress_fixture_20261201.json" with {
  type: "json",
};

type MetricsInput = Parameters<typeof computeCanonicalMetrics>[0];
type RawPoint = MetricsInput["rawGpsPoints"][number];

const ORIGIN_MS = Date.parse(futureFixture.origin_utc);
const DEFAULT_LON = futureFixture.defaults.gps.lon;

function makePoint(
  offsetMs: number,
  lat: number,
  deviceSource = "geolocator_position_stream",
  accuracy = 5,
): RawPoint {
  return {
    timestamp: new Date(ORIGIN_MS + offsetMs).toISOString(),
    latitude: lat,
    longitude: DEFAULT_LON,
    altitude: 10,
    speed: 2,
    accuracy,
    heading: 0,
    device_source: deviceSource,
  };
}

function assertEqual<T>(actual: T, expected: T, message: string): void {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(
      `${message}: expected ${JSON.stringify(expected)}, got ${
        JSON.stringify(actual)
      }`,
    );
  }
}

function assert(condition: boolean, message: string): void {
  if (!condition) {
    throw new Error(message);
  }
}

function buildEc14aInput(
  caseId: string,
  mode: string,
  isRecoveryCase: boolean,
  additionalPoints: RawPoint[] = [],
): MetricsInput {
  const clientDistanceKm = 0.004452779631562371; // 2 * 2.2263898157811854 m
  const durationSec = isRecoveryCase ? 12 : 7;
  const movingTimeSec = isRecoveryCase ? 8 : 3;
  const rawGpsPoints: RawPoint[] = isRecoveryCase
    ? [
      makePoint(900, 10.0, "geolocator_position_stream"),
      makePoint(1900, 10.00002, "geolocator_position_stream"),
      makePoint(
        11500,
        10.00008,
        "geolocator_position_stream_recovery_future_at_receipt",
      ),
      makePoint(9300, 10.00004, "geolocator_position_stream_recovery"),
      makePoint(10300, 10.00006, "geolocator_position_stream"),
    ]
    : [
      makePoint(900, 10.0, "geolocator_position_stream"),
      makePoint(1900, 10.00002, "geolocator_position_stream"),
      makePoint(5400, 10.00004, "geolocator_position_stream_recovery"),
      makePoint(6400, 10.00006, "geolocator_position_stream"),
    ];
  rawGpsPoints.push(...additionalPoints);

  return {
    workout: {
      id: `d2-${caseId}`,
      user_id: "user-d2-test",
      activity_type: mode,
      mode: "outdoor",
      started_at: futureFixture.origin_utc,
      ended_at: new Date(ORIGIN_MS + durationSec * 1000).toISOString(),
      duration_sec: durationSec,
      moving_time_sec: movingTimeSec,
      distance_km: clientDistanceKm,
      avg_speed_kmh: Number(
        (clientDistanceKm / (durationSec / 3600)).toFixed(2),
      ),
      calories_kcal: 1,
      steps: 0,
      client_research_result_json: {
        version: 1,
        session_id: `d2-${caseId}`,
        activity_type: mode.toLowerCase(),
        mode: "outdoor",
        distance_km: clientDistanceKm,
        duration_sec: durationSec,
        moving_time_sec: movingTimeSec,
        steps: 0,
        calories_kcal: 1,
        lap_splits: [],
        audit: {
          scientific_result_version: 1,
          distance_selection_policy: "recorded_gps_distance",
          live_distance_km: clientDistanceKm,
          gps_live_distance_m: clientDistanceKm * 1000,
          step_distance_m: 0,
          raw_gps_fix_count: rawGpsPoints.length,
        },
      },
    },
    rawGpsPoints,
    rawStepIntervals: [],
    userProfile: { weight_kg: 70, gender: "male" },
  };
}

Deno.test("WP-02 archives invalid horizontal fixes without admitting them to the audit", () => {
  const input = buildEc14aInput("invalid-horizontal-accuracy", "Running", false);
  const baseline = computeCanonicalMetrics(input).routeMatchMetricsJson;
  const augmented = computeCanonicalMetrics(
    buildEc14aInput("invalid-horizontal-accuracy", "Running", false, [
      {
        ...makePoint(
          1300,
          10.00001,
          "geolocator_invalid_horizontal_accuracy",
        ),
        accuracy: null,
      },
      {
        ...makePoint(
          1500,
          10.000013,
          "geolocator_invalid_horizontal_accuracy_future_at_receipt",
        ),
        accuracy: null,
      },
    ]),
  ).routeMatchMetricsJson;
  assertEqual(augmented.raw_gps_point_count, 6, "raw custody");
  assertEqual(augmented.future_at_receipt_gps_count, 1, "future observation");
  assertEqual(augmented.accepted_point_count, baseline.accepted_point_count, "audit support");
  assertEqual(augmented.client_scientific_reconciliation, baseline.client_scientific_reconciliation, "canonical decision");
});

// 1. All 6 EC-14A future/paused scenarios from wp14_future_ingress_fixture_20261201.json
for (const entry of futureFixture.cases) {
  const isRecovery = entry.id.includes("-recovery-");
  Deno.test(
    `D2-2B EC-14A ${entry.id}: preserves raw archive, counts future_at_receipt separately, excludes from audit, keeps canonical distance`,
    () => {
      const input = buildEc14aInput(entry.id, entry.mode, isRecovery);
      const result = computeCanonicalMetrics(input);
      const metrics = result.routeMatchMetricsJson;

      assertEqual(
        metrics.raw_gps_point_count,
        isRecovery ? 5 : 4,
        "raw_gps_point_count must preserve all archived rows",
      );
      assertEqual(
        metrics.future_at_receipt_gps_count,
        isRecovery ? 1 : 0,
        "future_at_receipt_gps_count must separately count _future_at_receipt rows",
      );
      assertEqual(
        metrics.accepted_point_count,
        4,
        "accepted_point_count must exclude _future_at_receipt rows",
      );
      assertEqual(
        metrics.recovery_break_count,
        2,
        "recovery_break_count must reflect only admissible recovery transitions",
      );
      assertEqual(
        result.segmentAudits.length,
        1,
        "Exactly one pre-gap valid segment audited",
      );
      assertEqual(
        result.segmentAudits[0].distanceM,
        2.22,
        "Pre-gap valid segment length preserved",
      );
      // Canonical saved-client distance remains invariant
      assertEqual(
        result.distanceKm,
        input.workout.distance_km,
        "Canonical saved-client distance must remain invariant",
      );
      const reconciliation = metrics.client_scientific_reconciliation as {
        selected: boolean;
        reason: string;
      };
      assertEqual(
        reconciliation.selected,
        true,
        "Canonical reconciliation still selects valid recorded_gps_distance",
      );
      assertEqual(
        reconciliation.reason,
        "client_recording_distance_preserved",
        "Canonical reconciliation reason unchanged",
      );
    },
  );
}

// 2. Intervening _future_at_receipt WITHOUT recovery marker must NOT be credited AND must NOT create a cross-gap chord
for (const activity of ["Walking", "Running", "Cycling"]) {
  Deno.test(
    `D2-2B ${activity}: intervening _future_at_receipt excluded without crediting distance or creating cross-gap chord`,
    () => {
      const rawGpsPoints = [
        makePoint(0, 10.0, "geolocator_position_stream"),
        makePoint(1000, 10.00002, "geolocator_position_stream"), // 2.226 m valid
        makePoint(3000, 10.00005, "geolocator_position_stream_future_at_receipt"), // excluded
        makePoint(5000, 10.00004, "geolocator_position_stream"), // post-gap anchor
        makePoint(6000, 10.00006, "geolocator_position_stream"), // 2.226 m valid
      ];
      const result = computeCanonicalMetrics({
        workout: {
          id: `d2-no-chord-${activity.toLowerCase()}`,
          user_id: "user-d2-test",
          activity_type: activity,
          mode: "outdoor",
          started_at: futureFixture.origin_utc,
          ended_at: new Date(ORIGIN_MS + 6000).toISOString(),
          duration_sec: 6,
          moving_time_sec: 6,
          distance_km: null,
          avg_speed_kmh: null,
          calories_kcal: null,
          steps: 0,
        },
        rawGpsPoints,
        rawStepIntervals: [],
        userProfile: null,
      });

      const metrics = result.routeMatchMetricsJson;
      assertEqual(metrics.raw_gps_point_count, 5, "All 5 raw rows archived");
      assertEqual(
        metrics.future_at_receipt_gps_count,
        1,
        "1 future_at_receipt row counted",
      );
      assertEqual(
        metrics.future_at_receipt_break_count,
        1,
        "Cross-gap chord across excluded future row must be broken",
      );
      assertEqual(
        metrics.accepted_point_count,
        4,
        "Only 4 non-future points admitted",
      );
      assertEqual(
        result.segmentAudits.length,
        2,
        "Must split into 2 disjoint audited segments (no cross-gap chord)",
      );
      assertEqual(
        result.segmentAudits.map((s) => s.distanceM),
        [2.22, 2.22],
        "Both genuine valid edges (2.226 m each) preserved without chord or future distance",
      );
      assertEqual(
        result.distanceKm,
        0.004,
        "Raw audited distance excludes future capture and cross-gap chord",
      );
      assertEqual(
        result.filteredRouteJson.length,
        2,
        "Filtered route split into 2 disjoint polylines across excluded future gap",
      );
    },
  );
}

// 3. Intervening _future_at_receipt WITH recovery marker preserves recovery discontinuity and post-recovery 2.226 m edge
Deno.test(
  "D2-2B recovery discontinuity: intervening _recovery_future_at_receipt prevents unlawful chord and preserves post-recovery 2.226 m edge",
  () => {
    const rawGpsPoints = [
      makePoint(0, 10.0, "geolocator_position_stream"),
      makePoint(1000, 10.00002, "geolocator_position_stream"), // 2.226 m
      makePoint(
        3000,
        10.00080,
        "geolocator_position_stream_recovery_future_at_receipt",
      ),
      makePoint(5000, 10.00004, "geolocator_position_stream"), // normal post-recovery anchor
      makePoint(6000, 10.00006, "geolocator_position_stream"), // genuine 2.226 m post-recovery edge
    ];
    const result = computeCanonicalMetrics({
      workout: {
        id: "d2-recovery-break",
        user_id: "user-d2-test",
        activity_type: "Walking",
        mode: "outdoor",
        started_at: futureFixture.origin_utc,
        ended_at: new Date(ORIGIN_MS + 6000).toISOString(),
        duration_sec: 6,
        moving_time_sec: 6,
        distance_km: null,
        avg_speed_kmh: null,
        calories_kcal: null,
        steps: 0,
      },
      rawGpsPoints,
      rawStepIntervals: [],
      userProfile: null,
    });

    const metrics = result.routeMatchMetricsJson;
    assertEqual(metrics.raw_gps_point_count, 5, "Raw archive preserved");
    assertEqual(metrics.future_at_receipt_gps_count, 1, "Future count = 1");
    assertEqual(
      metrics.future_at_receipt_break_count,
      1,
      "Future break prevented cross-gap chord",
    );
    assertEqual(
      metrics.recovery_break_count,
      1,
      "Recovery discontinuity preserved across excluded recovery_future row",
    );
    assertEqual(
      result.segmentAudits.map((s) => s.distanceM),
      [2.22, 2.22],
      "Genuine pre-gap and post-recovery 2.226 m edges preserved",
    );
  },
);

// 4. Equal-instant conflicts (BOTH orderings): valid non-future anchor ALWAYS wins
for (const activity of ["Walking", "Running", "Cycling"]) {
  Deno.test(
    `D2-2B ${activity}: equal-instant conflict preserves valid non-future anchor in both orderings`,
    () => {
      const p0 = makePoint(0, 10.0);
      const validAt1s = makePoint(1000, 10.00002, "geolocator_position_stream");
      const futureAt1s = makePoint(
        1000,
        10.00090,
        "geolocator_position_stream_future_at_receipt",
      );
      const p2 = makePoint(2000, 10.00004);

      const evalTrace = (rawGpsPoints: RawPoint[]) =>
        computeCanonicalMetrics({
          workout: {
            id: `d2-eq-${activity.toLowerCase()}`,
            user_id: "user-d2-test",
            activity_type: activity,
            mode: "outdoor",
            started_at: futureFixture.origin_utc,
            ended_at: new Date(ORIGIN_MS + 2000).toISOString(),
            duration_sec: 2,
            moving_time_sec: 2,
            distance_km: null,
            avg_speed_kmh: null,
            calories_kcal: null,
            steps: 0,
          },
          rawGpsPoints,
          rawStepIntervals: [],
          userProfile: null,
        });

      const baselineValidOnly = evalTrace([p0, validAt1s, p2]);
      const normalFirst = evalTrace([p0, validAt1s, futureAt1s, p2]);
      const futureFirst = evalTrace([p0, futureAt1s, validAt1s, p2]);

      assertEqual(
        normalFirst.segmentAudits,
        baselineValidOnly.segmentAudits,
        "Normal-before-future must match valid-only audited segments",
      );
      assertEqual(
        futureFirst.segmentAudits,
        baselineValidOnly.segmentAudits,
        "Future-before-normal must match valid-only audited segments",
      );
      assertEqual(
        normalFirst.routeMatchMetricsJson.raw_gps_point_count,
        4,
        "Raw archive preserves all 4 rows (normal first)",
      );
      assertEqual(
        futureFirst.routeMatchMetricsJson.raw_gps_point_count,
        4,
        "Raw archive preserves all 4 rows (future first)",
      );
      assertEqual(
        normalFirst.routeMatchMetricsJson.future_at_receipt_gps_count,
        1,
        "Future count = 1 (normal first)",
      );
      assertEqual(
        futureFirst.routeMatchMetricsJson.future_at_receipt_gps_count,
        1,
        "Future count = 1 (future first)",
      );
      assertEqual(
        futureFirst.routeMatchMetricsJson.equal_time_conflict_count,
        0,
        "Excluded future row does not pollute equal_time_conflict_count",
      );
      assert(
        futureFirst.distanceKm > 0,
        "Valid anchor produces positive audited distance even when future row appeared first",
      );
    },
  );
}

// 5. All-future raw trace produces zero audited distance while preserving raw archive count
Deno.test(
  "D2-2B all-future trace: preserves archive count, credits zero audited distance",
  () => {
    const result = computeCanonicalMetrics({
      workout: {
        id: "d2-all-future",
        user_id: "user-d2-test",
        activity_type: "Walking",
        mode: "outdoor",
        started_at: futureFixture.origin_utc,
        ended_at: new Date(ORIGIN_MS + 3000).toISOString(),
        duration_sec: 3,
        moving_time_sec: 3,
        distance_km: null,
        avg_speed_kmh: null,
        calories_kcal: null,
        steps: 0,
      },
      rawGpsPoints: [
        makePoint(1000, 10.0, "geolocator_position_stream_future_at_receipt"),
        makePoint(
          2000,
          10.00002,
          "geolocator_position_stream_future_at_receipt",
        ),
      ],
      rawStepIntervals: [],
      userProfile: null,
    });

    assertEqual(result.routeMatchMetricsJson.raw_gps_point_count, 2, "Archive=2");
    assertEqual(
      result.routeMatchMetricsJson.future_at_receipt_gps_count,
      2,
      "Future=2",
    );
    assertEqual(
      result.routeMatchMetricsJson.accepted_point_count,
      0,
      "Accepted=0",
    );
    assertEqual(result.distanceKm, 0, "Audited distance must be 0");
    assertEqual(
      result.routeMatchMetricsJson.workout_validity_status,
      "unverified",
      "Validity must be unverified",
    );
  },
);
