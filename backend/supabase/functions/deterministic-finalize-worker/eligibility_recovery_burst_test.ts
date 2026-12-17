import {
  assert,
  assertEquals,
} from "https://deno.land/std@0.224.0/assert/mod.ts";
import { assessAchievementEligibility } from "./achievement_eligibility_policy.ts";
import { computeCanonicalMetrics, evaluateWorkoutCredit } from "./index.ts";
import {
  type ReplayGpsPoint,
  replayGpsEligibilityModes,
} from "./gnss_eligibility_replay.ts";

function indoor(burstSteps = 2, plausibleSteps = 103, spanSeconds = 60) {
  const start = "2026-12-15T04:00:00.000Z";
  const stamp = (seconds: number) =>
    new Date(Date.parse(start) + seconds * 1000).toISOString();
  return {
    activityType: "walking",
    mode: "indoor",
    startedAt: start,
    endedAt: stamp(spanSeconds),
    recordedDistanceKm: plausibleSteps * 0.0007,
    recordedDurationSec: spanSeconds,
    recordedSteps: plausibleSteps,
    rawStepExpectedCount: plausibleSteps,
    rawGpsCount: 0,
    rawGpsExpectedCount: 0,
    segments: [],
    rawSteps: [
      {
        interval_start: start,
        interval_end: stamp(0.1),
        steps_count: burstSteps,
        device_source: "iosCoreMotion_observational",
      },
      {
        interval_start: stamp(0.1),
        interval_end: stamp(spanSeconds),
        steps_count: plausibleSteps,
        device_source: "iosCoreMotion_observational",
      },
    ],
    measurementCoverage: {
      elapsed_active_ms: spanSeconds * 1000,
      manual_paused_ms: 0,
      supported_moving_ms: spanSeconds * 1000 - 100,
      confirmed_stationary_ms: 0,
      unknown_active_ms: 100,
      moving_support_sources: ["native_pedometer_gait"],
      metric_availability: { distance: "partial_estimate" },
      clock_basis: {
        wall_clock_reversal_observed: false,
        capture_clock_mapping: "compatible_utc_wall",
      },
    },
  };
}
Deno.test("tiny excluded raw burst cannot erase independently corroborated accepted steps", () => {
  const result = assessAchievementEligibility(indoor());
  assertEquals(result.status, "valid");
  assertEquals(result.reasons, ["indoor_platform_steps_corroborated"]);
  assertEquals(result.evidence.counted_steps, 103);
  assertEquals(
    (result.evidence.credit_contract as Record<string, unknown>).steps_count,
    103,
  );
});
for (
  const [name, burst, plausible, credited, duration] of [
    ["client credits burst", 2, 103, 105, 60],
    ["burst share exceeds 5 percent", 6, 100, 100, 60],
    ["burst count exceeds ten", 11, 300, 300, 100],
    ["plausible duration below thirty", 1, 50, 50, 30],
  ] as const
) {
  Deno.test(`raw burst remains unverified: ${name}`, () => {
    const input = indoor(burst, plausible, duration);
    input.recordedSteps = input.rawStepExpectedCount = credited;
    const decision = assessAchievementEligibility(input);
    assertEquals(decision.status, "unverified");
    assertEquals(decision.reasons, ["platform_step_rate_implausible"]);
    assertEquals(
      (decision.evidence.credit_contract as Record<string, unknown>).workout,
      false,
    );
  });
}
Deno.test("burst policy includes exactly 5 percent and ten steps and retains overlap rejection", () => {
  for (const input of [indoor(5, 95), indoor(10, 200)]) {
    assertEquals(assessAchievementEligibility(input).status, "valid");
  }
  const input = indoor();
  input.rawSteps[1].interval_start = input.startedAt;
  assertEquals(assessAchievementEligibility(input).reasons, [
    "step_interval_timestamps_unreliable",
  ]);
});
Deno.test("plausible step limit remains inclusive at 4.5 steps/s", () => {
  const exact = indoor(2, 270, 61);
  exact.rawSteps[0].interval_end = "2026-12-15T04:00:01.000Z";
  exact.rawSteps[1].interval_start = exact.rawSteps[0].interval_end;
  exact.measurementCoverage.supported_moving_ms = 61000;
  exact.measurementCoverage.unknown_active_ms = 0;
  assertEquals(assessAchievementEligibility(exact).status, "valid");
  exact.rawSteps[1].steps_count = 271;
  assertEquals(assessAchievementEligibility(exact).reasons, [
    "platform_step_rate_implausible",
  ]);
});

function gps(): ReplayGpsPoint[] {
  return Array.from({ length: 61 }, (_, i) => ({
    id: i + 1,
    timestamp: new Date(Date.parse("2026-12-15T04:00:00Z") + i * 1000)
      .toISOString(),
    received_at: new Date(Date.parse("2026-12-15T04:00:00Z") + i * 1000 + 100)
      .toISOString(),
    latitude: 10 + i * 0.00003,
    longitude: 106,
    accuracy: 3,
    speed: 3,
    speed_accuracy: 0.2,
    heading: 0,
    is_mocked: false,
    device_source: i === 0 ? "startup_gps_lock" : "geolocator_position_stream",
  }));
}
const gpsStart = "2026-12-15T04:00:00Z", gpsEnd = "2026-12-15T04:01:00Z";
Deno.test("recovery duplicate capture is audited but cannot create distance or disturb later replay", () => {
  const raw = gps();
  raw[10].device_source = "geolocator_position_stream_recovery";
  const baseline = [
    ...replayGpsEligibilityModes(raw, "cycling", gpsStart, gpsEnd),
  ];
  raw.splice(11, 0, {
    ...raw[10],
    id: 999,
    latitude: 10.02,
    device_source: "geolocator_position_stream",
    received_at: raw[10].received_at!.replace(".100Z", ".200Z"),
  });
  const before = structuredClone(raw);
  assertEquals(
    [...replayGpsEligibilityModes(raw, "cycling", gpsStart, gpsEnd)],
    baseline,
  );
  assertEquals(raw, before);
  assert(baseline.every((c) => c.replay.edges!.length > 0));
});
for (
  const tamper of [
    "mocked",
    "unknown_mock",
    "future",
    "future_receipt",
    "receipt_reversal",
    "duplicate_id",
    "invalid_coordinate",
    "missing_uncertainty",
    "capture_reversal",
  ] as const
) {
  Deno.test(`recovery duplicate cannot bypass ${tamper}`, () => {
    const raw = gps();
    raw[10].device_source = "geolocator_position_stream_recovery";
    const duplicate = {
      ...raw[10],
      id: 999,
      device_source: "geolocator_position_stream",
      received_at: raw[10].received_at!.replace(".100Z", ".200Z"),
    };
    if (tamper === "mocked") duplicate.is_mocked = true;
    if (tamper === "unknown_mock") delete duplicate.is_mocked;
    if (tamper === "future") duplicate.has_future_at_receipt = true;
    if (tamper === "future_receipt") duplicate.received_at = raw[9].timestamp;
    if (tamper === "receipt_reversal") {
      duplicate.received_at = raw[10].timestamp;
    }
    if (tamper === "duplicate_id") duplicate.id = raw[10].id!;
    if (tamper === "invalid_coordinate") duplicate.latitude = 91;
    if (tamper === "missing_uncertainty") delete duplicate.speed_accuracy;
    if (tamper === "capture_reversal") duplicate.timestamp = raw[9].timestamp;
    raw.splice(11, 0, duplicate);
    for (
      const c of replayGpsEligibilityModes(raw, "cycling", gpsStart, gpsEnd)
    ) assertEquals(c.replay.edges, null);
  });
}
Deno.test("reversed archive capture and receipt order cannot be repaired by sorting", () => {
  const raw = gps();
  [raw[10], raw[11]] = [raw[11], raw[10]];
  for (
    const candidate of replayGpsEligibilityModes(
      raw,
      "cycling",
      gpsStart,
      gpsEnd,
    )
  ) {
    assertEquals(candidate.replay.edges, null);
  }
});

const archive = Deno.env.get("USER1_FIELD_ARCHIVE");
for (const id of ["532ef6c1", "40119eba"]) {
  for (const scenario of ["continuous", "pause"]) {
    Deno.test({
      name:
        `private native timing replay ${id} ${scenario}: valid accepted steps`,
      ignore: !archive,
      fn: async () => {
        const data = JSON.parse(
          await Deno.readTextFile(
            `${archive}/worker6b_evidence/indoor_${id}_${scenario}.json`,
          ),
        );
        const metrics = computeCanonicalMetrics(data);
        const decision = evaluateWorkoutCredit(
          data.workout,
          data.rawGpsPoints,
          data.rawStepIntervals,
          metrics,
        );
        console.log("FIELD_NATIVE", id, scenario, JSON.stringify(decision));
        assertEquals(decision.status, "valid");
        assertEquals(decision.reasons, ["indoor_platform_steps_corroborated"]);
        assertEquals(metrics.steps, data.workout.steps);
        assertEquals(
          (decision.evidence.credit_contract as Record<string, unknown>)
            .steps_count,
          data.workout.steps,
        );
      },
    });
  }
}
Deno.test({
  name:
    "private recovery ride: audit preserves all raw rows; unsupported historical edge never earns credit",
  ignore: !archive,
  fn: async () => {
    const sessions = JSON.parse(
      await Deno.readTextFile(
        `${archive}/worker6b_evidence/real_latest_sessions.json`,
      ),
    );
    const workout = sessions.sessions.find((w: { id: string }) =>
      w.id.startsWith("2f9870c3")
    );
    const raw = JSON.parse(
      await Deno.readTextFile(`${archive}/raw_gps_real_2f9870c3.json`),
    );
    for (
      const c of replayGpsEligibilityModes(
        raw,
        workout.activity_type,
        workout.started_at,
        workout.ended_at,
      )
    ) {
      assert(c.replay.edges !== null);
    }
    const metrics = computeCanonicalMetrics({
      workout,
      rawGpsPoints: raw,
      rawStepIntervals: [],
      userProfile: null,
    });
    const decision = evaluateWorkoutCredit(workout, raw, [], metrics);
    console.log("FIELD_RECOVERY", JSON.stringify(decision));
    assertEquals(decision.status, "unverified");
    assertEquals(decision.reasons, ["accepted_edge_archive_invalid"]);
    assertEquals(
      (decision.evidence.credit_contract as Record<string, unknown>).distance,
      false,
    );
    const edges = workout.client_research_result_json.audit.adaptive_tracking
      .eligibility_gps_edges.edges;
    assertEquals(
      edges.filter((e: { supported: boolean }) => !e.supported).length,
      1,
    );
    assertEquals(raw.length, 337);
  },
});
