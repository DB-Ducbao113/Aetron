import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { assessAchievementEligibility } from "./achievement_eligibility_policy.ts";

const start = "2026-12-07T10:00:00Z";
const end = "2026-12-07T10:04:00Z";
const coverage = {
  unknown_active_ms: 0,
  elapsed_active_ms: 240000,
  supported_moving_ms: 120000,
  confirmed_stationary_ms: 120000,
  manual_paused_ms: 0,
  distance_time_alignment: "aligned_gps_edges",
  moving_support_sources: ["gps_accepted_edge_ticks"],
  metric_availability: { distance: "available" },
  clock_basis: {
    wall_clock_reversal_observed: false,
    capture_clock_mapping: "compatible_utc_wall",
  },
};
const gps = [{
  status: "valid" as const,
  reason: "valid",
  durationSec: 120,
  distanceM: 220,
}];

function caseInput(overrides: Record<string, unknown> = {}) {
  const startUs = Date.parse(start) * 1000;
  const edges = Array.from({ length: 120 }, (_, i) => ({
    start_us: i * 1000000,
    end_us: (i + 1) * 1000000,
    meters: 220 / 120,
    epoch: 1,
    supported: true,
  }));
  return {
    activityType: "walking",
    mode: "outdoor",
    startedAt: start,
    endedAt: end,
    recordedDistanceKm: 0.22,
    rawGpsCount: 150,
    rawGpsExpectedCount: 150,
    recordedDurationSec: 240,
    recordedSteps: 220,
    rawSteps: [{
      interval_start: start,
      interval_end: "2026-12-07T10:02:00Z",
      steps_count: 220,
      device_source: "androidStepCounter",
    }],
    segments: gps,
    measurementCoverage: coverage,
    droppedSegmentCount: 0,
    scientificReconciliation: { selected: true },
    adaptiveSnapshot: {
      intervals: [{
        source: "gps",
        epoch: 1,
        start_us: 0,
        end_us: 120000000,
        meters: 220,
      }],
      eligibility_gps_edges: { version: 1, complete: true, edges },
    },
    replay: {
      edges: edges.map((edge) => ({
        startUs: startUs + edge.start_us,
        endUs: startUs + edge.end_us,
        distanceM: edge.meters,
      })),
    },
    ...overrides,
  };
}

Deno.test("fully aligned walking distance can earn Valid; stationary time is not duration credit", () => {
  const verdict = assessAchievementEligibility(caseInput());
  assertEquals(verdict.status, "valid");
  assertEquals(verdict.reasons, ["outdoor_recorded_gps_edges_fully_aligned"]);
  assertEquals(verdict.evidence.observed_cadence_spm, 110);
  assertEquals(verdict.evidence.credit_contract, {
    version: 1,
    distance: true,
    duration: false,
    steps: true,
    calories: false,
    workout: true,
    personal_records: false,
    distance_km: 0.22,
    duration_sec: null,
    steps_count: 220,
    calories_kcal: null,
  });
});

Deno.test("inconsistent indoor coverage does not verify recorded distance", () => {
  const verdict = assessAchievementEligibility(caseInput({
    mode: "indoor",
    rawGpsCount: 0,
    rawGpsExpectedCount: 0,
    segments: [],
  }));
  assertEquals(verdict.status, "unverified");
});

Deno.test("indoor running with mismatching recorded steps abstains", () => {
  const verdict = assessAchievementEligibility(caseInput({
    mode: "indoor",
    activityType: "running",
    rawGpsCount: 0,
    rawGpsExpectedCount: 0,
    segments: [],
    rawSteps: [{
      interval_start: start,
      interval_end: "2026-12-07T10:01:00Z",
      steps_count: 140,
      device_source: "iosCoreMotion",
    }],
  }));
  assertEquals(verdict.status, "unverified");
});

Deno.test("vigorous walking cadence alone cannot authorize a Running workout", () => {
  const verdict = assessAchievementEligibility(caseInput({
    mode: "indoor",
    activityType: "running",
    rawGpsCount: 0,
    rawGpsExpectedCount: 0,
    segments: [],
    rawSteps: [{
      interval_start: start,
      interval_end: "2026-12-07T10:01:00Z",
      steps_count: 130,
      device_source: "iosCoreMotion",
    }],
  }));
  assertEquals(verdict.status, "unverified");
});

Deno.test("normal slower walkers can corroborate distance without changing accepted step totals", () => {
  const verdict = assessAchievementEligibility(caseInput({
    rawSteps: [{
      interval_start: start,
      interval_end: "2026-12-07T10:02:00Z",
      steps_count: 120,
      device_source: "androidStepCounter",
    }],
  }));
  assertEquals(verdict.status, "valid");
});

Deno.test("cycling with mismatched recorded and replayed GPS distance abstains", () => {
  for (const speedCase of ["motorcycle", "elite", "downhill"]) {
    const verdict = assessAchievementEligibility(caseInput({
      activityType: "cycling",
      recordedDistanceKm: speedCase === "motorcycle" ? 14.389 : 1.2,
      rawSteps: [],
    }));
    assertEquals(verdict.status, "unverified");
  }
});

Deno.test("missing raw intervals and client-only steps cannot earn credit", () => {
  assertEquals(
    assessAchievementEligibility(caseInput({ rawSteps: [] })).status,
    "unverified",
  );
  assertEquals(
    assessAchievementEligibility(caseInput({ rawStepExpectedCount: 500 }))
      .status,
    "unverified",
  );
});

Deno.test("GNSS multipath and suspicious segments remain unverified", () => {
  const verdict = assessAchievementEligibility(caseInput({
    segments: [{ ...gps[0], status: "suspicious" }],
  }));
  assertEquals(verdict.status, "unverified");
  assertEquals(
    assessAchievementEligibility(caseInput({ droppedSegmentCount: 1 })).status,
    "valid",
  );
});

Deno.test("partial coverage and clock reversal abstain", () => {
  assertEquals(
    assessAchievementEligibility(caseInput({
      measurementCoverage: { ...coverage, unknown_active_ms: 660323 },
    })).status,
    "unverified",
  );
  assertEquals(
    assessAchievementEligibility(caseInput({
      measurementCoverage: {
        unknown_active_ms: 0,
        clock_basis: { wall_clock_reversal_observed: true },
      },
    })).status,
    "unverified",
  );
});

Deno.test("non-platform step source and temporal overlap cannot earn credit", () => {
  assertEquals(
    assessAchievementEligibility(caseInput({
      rawSteps: [{
        interval_start: start,
        interval_end: end,
        steps_count: 500,
        device_source: "xuRunning_observational",
      }],
    })).status,
    "unverified",
  );
  assertEquals(
    assessAchievementEligibility(caseInput({
      rawSteps: [
        {
          interval_start: start,
          interval_end: "2026-12-07T10:01:00Z",
          steps_count: 120,
          device_source: "iosCoreMotion",
        },
        {
          interval_start: "2026-12-07T10:00:30Z",
          interval_end: "2026-12-07T10:02:00Z",
          steps_count: 200,
          device_source: "iosCoreMotion",
        },
      ],
    })).status,
    "unverified",
  );
});

Deno.test("unreconciled client result cannot be credited as outdoor GPS corroboration", () => {
  assertEquals(
    assessAchievementEligibility(caseInput({
      scientificReconciliation: { selected: false },
    })).status,
    "unverified",
  );
});

function fullInput(activityType = "walking", mode = "outdoor") {
  const steps = activityType === "running" ? 300 : 220;
  return caseInput({
    activityType,
    mode,
    endedAt: "2026-12-07T10:02:00Z",
    recordedDurationSec: 120,
    recordedSteps: steps,
    rawStepExpectedCount: steps,
    rawSteps: activityType === "cycling" ? [] : [{
      interval_start: start,
      interval_end: "2026-12-07T10:02:00Z",
      steps_count: steps,
      device_source: "iosCoreMotion",
    }],
    measurementCoverage: {
      ...coverage,
      elapsed_active_ms: 120000,
      confirmed_stationary_ms: 0,
      distance_time_alignment: mode === "indoor"
        ? "aligned_supported_step_intervals"
        : "aligned_gps_edges",
      moving_support_sources: [
        mode === "indoor"
          ? "oak_estimated_positive_intervals"
          : "gps_accepted_edge_ticks",
      ],
      metric_availability: {
        distance: "partial_estimate",
        calories: "available",
      },
    },
    canonicalCaloriesKcal: 12,
  });
}

Deno.test("outdoor walking and running bind finite complete canonical calories", () => {
  for (const activity of ["walking", "running"]) {
    const result = assessAchievementEligibility(fullInput(activity));
    assertEquals(result.status, "valid");
    const contract = result.evidence.credit_contract as Record<string, unknown>;
    assertEquals(contract.calories, true);
    assertEquals(contract.calories_kcal, 12);
  }
});

Deno.test("unavailable, partial, zero and nonfinite calories never earn energy credit", () => {
  const good = fullInput();
  for (const calories of [0, -1, NaN, Infinity, undefined]) {
    const result = assessAchievementEligibility({
      ...good,
      canonicalCaloriesKcal: calories,
    });
    const contract = result.evidence.credit_contract as Record<string, unknown>;
    assertEquals(contract.calories, false);
    assertEquals(contract.calories_kcal, null);
  }
  for (const availability of ["partial_estimate", "unavailable", undefined]) {
    const result = assessAchievementEligibility({
      ...good,
      measurementCoverage: {
        ...good.measurementCoverage,
        metric_availability: { distance: "available", calories: availability },
      },
    });
    assertEquals(
      (result.evidence.credit_contract as Record<string, unknown>).calories,
      false,
    );
  }
});

Deno.test("indoor walking and running grant bound platform step credit", () => {
  for (const activity of ["walking", "running"]) {
    const input = fullInput(activity, "indoor");
    const result = assessAchievementEligibility({
      ...input,
      rawGpsCount: 0,
      rawGpsExpectedCount: 0,
      segments: [],
    });
    assertEquals(result.status, "valid");
    assertEquals(result.reasons, ["indoor_platform_steps_corroborated"]);
    assertEquals(result.evidence.credit_contract, {
      version: 1,
      workout: true,
      distance: true,
      duration: true,
      steps: true,
      calories: true,
      personal_records: true,
      distance_km: 0.22,
      duration_sec: 120,
      steps_count: activity === "running" ? 300 : 220,
      calories_kcal: 12,
    });
  }
});

Deno.test("indoor workout credit can exclude distance or unmatched elapsed duration", () => {
  const input = fullInput("walking", "indoor");
  const result = assessAchievementEligibility({
    ...input,
    recordedDistanceKm: 0,
    recordedDurationSec: 121,
    measurementCoverage: {
      ...input.measurementCoverage,
      metric_availability: { distance: "unavailable", calories: "unavailable" },
    },
  });
  assertEquals(result.status, "valid");
  const contract = result.evidence.credit_contract as Record<string, unknown>;
  assertEquals(contract.workout, true);
  assertEquals(contract.steps, true);
  assertEquals(contract.distance, false);
  assertEquals(contract.distance_km, null);
  assertEquals(contract.duration, false);
  assertEquals(contract.personal_records, false);
});

Deno.test("indoor short, low cadence, missing, non-platform and inconsistent evidence abstains", () => {
  const input = fullInput("walking", "indoor");
  const step = input.rawSteps[0];
  for (
    const overrides of [
      { rawSteps: [] },
      { rawSteps: [{ ...step, interval_end: "2026-12-07T10:00:29Z" }] },
      { rawSteps: [{ ...step, steps_count: 100 }] },
      { rawSteps: [{ ...step, steps_count: 0 }] },
      { rawSteps: [{ ...step, device_source: "client_estimate" }] },
      { rawStepExpectedCount: 219 },
      { rawStepExpectedCount: 221 },
      { recordedSteps: 219 },
      { rawStepExpectedCount: null },
      {
        measurementCoverage: {
          ...input.measurementCoverage,
          supported_moving_ms: 0,
        },
      },
      {
        measurementCoverage: {
          ...input.measurementCoverage,
          elapsed_active_ms: 130000,
        },
      },
      {
        measurementCoverage: {
          ...input.measurementCoverage,
          unknown_active_ms: 1,
        },
      },
      {
        measurementCoverage: {
          ...input.measurementCoverage,
          clock_basis: { wall_clock_reversal_observed: true },
        },
      },
    ]
  ) {
    assertEquals(
      assessAchievementEligibility({ ...input, ...overrides }).status,
      "unverified",
      JSON.stringify(overrides),
    );
  }
});

Deno.test("outdoor cycling uses independent GPS alignment without step credit", () => {
  const result = assessAchievementEligibility(fullInput("cycling"));
  assertEquals(result.status, "valid");
  assertEquals(result.reasons, ["outdoor_gps_cycling_corroborated"]);
  assertEquals(result.evidence.credit_contract, {
    version: 1,
    workout: true,
    distance: true,
    duration: true,
    steps: false,
    calories: true,
    personal_records: true,
    distance_km: 0.22,
    duration_sec: 120,
    steps_count: null,
    calories_kcal: 12,
  });
});

Deno.test("cycling rejects indoor, abnormal, missing, partial or unaligned raw GPS", () => {
  const input = fullInput("cycling");
  for (
    const overrides of [
      { mode: "indoor" },
      { rawGpsCount: 1, rawGpsExpectedCount: 1 },
      { rawGpsExpectedCount: null },
      { rawGpsExpectedCount: 151 },
      {
        segments: [{
          ...gps[0],
          status: "suspicious" as const,
          reason: "suspicious_fast_for_cycling",
        }],
      },
      { scientificReconciliation: { selected: false } },
      { replay: { edges: null } },
      { recordedDistanceKm: 2 },
      { adaptiveSnapshot: null },
      {
        measurementCoverage: {
          ...input.measurementCoverage,
          unknown_active_ms: 1,
        },
      },
      {
        measurementCoverage: {
          ...input.measurementCoverage,
          clock_basis: { wall_clock_reversal_observed: true },
        },
      },
    ]
  ) {
    assertEquals(
      assessAchievementEligibility({ ...input, ...overrides }).status,
      "unverified",
      JSON.stringify(overrides),
    );
  }
});

Deno.test("outdoor movement floors are inclusive for walk, run and cycling", () => {
  for (const activityType of ["walking", "running", "cycling"]) {
    for (
      const [seconds, metres, status] of [[30, 100, "valid"], [
        29,
        100,
        "unverified",
      ], [30, 99, "unverified"]] as const
    ) {
      const steps = activityType === "running" ? 70 : 50;
      const end = new Date(Date.parse(start) + seconds * 1000).toISOString();
      const edges = Array.from({ length: 32 }, (_, i) => ({
        start_us: i * seconds * 1000000 / 32,
        end_us: (i + 1) * seconds * 1000000 / 32,
        epoch: 1,
        meters: metres / 32,
        supported: true,
      }));
      const result = assessAchievementEligibility(caseInput({
        activityType,
        endedAt: end,
        recordedDistanceKm: metres / 1000,
        recordedDurationSec: seconds,
        recordedSteps: steps,
        rawSteps: activityType === "cycling" ? [] : [{
          interval_start: start,
          interval_end: end,
          steps_count: steps,
          device_source: "pedometerPlugin",
        }],
        measurementCoverage: {
          ...coverage,
          elapsed_active_ms: seconds * 1000,
          supported_moving_ms: seconds * 1000,
          confirmed_stationary_ms: 0,
        },
        adaptiveSnapshot: {
          intervals: [{
            source: "gps",
            epoch: 1,
            start_us: 0,
            end_us: seconds * 1000000,
            meters: metres,
          }],
          eligibility_gps_edges: { version: 1, complete: true, edges },
        },
        replay: {
          edges: edges.map((edge) => ({
            startUs: Date.parse(start) * 1000 + edge.start_us,
            endUs: Date.parse(start) * 1000 + edge.end_us,
            distanceM: edge.meters,
          })),
        },
      }));
      assertEquals(
        result.status,
        activityType === "walking" && seconds === 30 && metres === 100
          ? "unverified"
          : status,
        `${activityType} ${seconds}s ${metres}m (including physical speed gate)`,
      );
    }
  }
});

Deno.test("cycling stationary or paused spans never extend duration or PR credit", () => {
  const input = fullInput("cycling");
  const stationary = assessAchievementEligibility({
    ...input,
    endedAt: end,
    recordedDurationSec: 240,
    measurementCoverage: coverage,
  });
  assertEquals(stationary.status, "valid");
  const contract = stationary.evidence.credit_contract as Record<
    string,
    unknown
  >;
  assertEquals(contract.duration, false);
  assertEquals(contract.personal_records, false);
  assertEquals(contract.steps, false);
  const paused = assessAchievementEligibility({
    ...input,
    measurementCoverage: {
      ...input.measurementCoverage,
      manual_paused_ms: 2000,
    },
  });
  assertEquals(
    (paused.evidence.credit_contract as Record<string, unknown>).duration,
    false,
  );
});

Deno.test("native cadence is descriptive; slow walking and final batches remain admissible", () => {
  for (const activity of ["walking", "running"]) {
    const input = fullInput(activity, "indoor");
    const threshold = activity === "walking" ? 100 : 140;
    for (const steps of [threshold, threshold - 1]) {
      const result = assessAchievementEligibility({
        ...input,
        endedAt: "2026-12-07T10:01:00Z",
        recordedDurationSec: 60,
        recordedSteps: steps,
        rawStepExpectedCount: steps,
        rawSteps: [{
          interval_start: start,
          interval_end: "2026-12-07T10:01:00Z",
          steps_count: steps,
          device_source: "androidStepCounter",
        }],
        measurementCoverage: {
          ...input.measurementCoverage,
          elapsed_active_ms: 60000,
          supported_moving_ms: 60000,
        },
      });
      assertEquals(result.status, "valid");
    }
    const result = assessAchievementEligibility({
      ...input,
      rawSteps: [
        {
          interval_start: start,
          interval_end: "2026-12-07T10:01:00Z",
          steps_count: 50,
          device_source: "androidStepCounter",
        },
        {
          interval_start: "2026-12-07T10:01:00Z",
          interval_end: "2026-12-07T10:02:00Z",
          steps_count: input.recordedSteps - 50,
          device_source: "androidStepCounter",
        },
      ],
    });
    assertEquals(result.status, "valid");
  }
});

// Worker 3C regression: synthetic timelines model phone startup/batching;
// immutable field archives are never rewritten to manufacture eligibility.
function phoneRide(startupMs = 5000, pauseMs = 12000) {
  const input = fullInput("cycling");
  const shift = startupMs * 1000;
  const snapshot = structuredClone(input.adaptiveSnapshot);
  for (const interval of snapshot.intervals) {
    interval.start_us += shift;
    interval.end_us += shift;
  }
  for (const edge of snapshot.eligibility_gps_edges.edges) {
    edge.start_us += shift;
    edge.end_us += shift;
  }
  return {
    ...input,
    endedAt: new Date(Date.parse(start) + 120000 + startupMs + pauseMs)
      .toISOString(),
    recordedDurationSec: Math.floor((120000 + startupMs) / 1000),
    adaptiveSnapshot: snapshot,
    replay: {
      edges: input.replay.edges.map((edge) => ({
        ...edge,
        startUs: edge.startUs + shift,
        endUs: edge.endUs + shift,
      })),
    },
    measurementCoverage: {
      ...input.measurementCoverage,
      elapsed_active_ms: 120000 + startupMs,
      manual_paused_ms: pauseMs,
      unknown_active_ms: startupMs,
      distance_time_alignment: "unaligned_partial_or_aggregate",
    },
  };
}

function phoneWalk(cadence = 90) {
  const input = fullInput("walking", "indoor");
  const steps = cadence * 2;
  const nativeSteps = steps + 4; // Rejected native observations are archived too.
  return {
    ...input,
    rawGpsCount: 0,
    rawGpsExpectedCount: 0,
    segments: [],
    endedAt: "2026-12-07T10:02:03Z",
    recordedDurationSec: 123,
    recordedSteps: steps,
    rawStepExpectedCount: steps,
    rawSteps: Array.from({ length: 30 }, (_, i) => ({
      interval_start: new Date(Date.parse(start) + 1500 + i * 4000)
        .toISOString(),
      interval_end: new Date(Date.parse(start) + 1500 + (i + 1) * 4000)
        .toISOString(),
      steps_count: i === 29
        ? 1
        : Math.floor(nativeSteps / 29) + (i < nativeSteps % 29 ? 1 : 0),
      device_source: "iosCoreMotion_observational",
    })),
    measurementCoverage: {
      ...input.measurementCoverage,
      elapsed_active_ms: 123000,
      unknown_active_ms: 3000,
      supported_moving_ms: 120000,
      distance_time_alignment: "unaligned_partial_or_aggregate",
      moving_support_sources: [
        "native_pedometer_gait",
        "gps_accepted_edge_ticks",
      ],
    },
  };
}

Deno.test("phone cycling Session #0/#1 corrected-replay model: startup and manual pause earn bound credit", () => {
  for (const startup of [3000, 5000]) {
    const input = phoneRide(startup);
    const result = assessAchievementEligibility(input);
    assertEquals(result.status, "valid", JSON.stringify(result.reasons));
    const credit = result.evidence.credit_contract as Record<string, unknown>;
    assertEquals(credit.distance, true);
    assertEquals(credit.duration, true);
    assertEquals(credit.duration_sec, input.recordedDurationSec);
    assertEquals(credit.steps, false);
  }
});

Deno.test("phone indoor walk 85–98 spm: observational native batches and slow final batch corroborate accepted subset", () => {
  for (const cadence of [85, 90, 98]) {
    const result = assessAchievementEligibility(phoneWalk(cadence));
    assertEquals(result.status, "valid", JSON.stringify(result.reasons));
    const credit = result.evidence.credit_contract as Record<string, unknown>;
    assertEquals(credit.steps_count, cadence * 2);
    assertEquals(credit.duration_sec, 123);
  }
});

Deno.test("one excluded noisy GPS glitch does not discard a fully replayed ride", () => {
  const input = phoneRide();
  input.droppedSegmentCount = 1;
  input.segments.push({
    status: "invalid" as never,
    reason: "low_gps_accuracy",
    durationSec: 1,
    distanceM: 3,
  });
  assertEquals(assessAchievementEligibility(input).status, "valid");
});

Deno.test("pedestrian batching can straddle GPS startup without requiring every edge inside a batch", () => {
  const input = phoneRide(3000, 0);
  const result = assessAchievementEligibility({
    ...input,
    activityType: "walking",
    recordedSteps: 180,
    rawStepExpectedCount: 180,
    rawSteps: [{
      interval_start: start,
      interval_end: "2026-12-07T10:02:03Z",
      steps_count: 180,
      device_source: "iosCoreMotion_observational",
    }],
  });
  assertEquals(result.status, "valid", JSON.stringify(result.reasons));
});

Deno.test("phone allowances do not admit malformed coverage, reversals, unsupported steps or majority-invalid GPS", () => {
  const ride = phoneRide();
  for (
    const overrides of [
      {
        measurementCoverage: {
          ...ride.measurementCoverage,
          unknown_active_ms: -1,
        },
      },
      {
        measurementCoverage: {
          ...ride.measurementCoverage,
          elapsed_active_ms: 124000,
        },
      },
      {
        measurementCoverage: {
          ...ride.measurementCoverage,
          clock_basis: { wall_clock_reversal_observed: true },
        },
      },
      { droppedSegmentCount: 100 },
      {
        segments: [{
          status: "invalid" as const,
          reason: "low_gps_accuracy",
          durationSec: 121,
          distanceM: 300,
        }],
      },
      { recordedDistanceKm: 4 },
      { replay: { edges: null } },
      { mode: "indoor" },
    ]
  ) {
    assertEquals(
      assessAchievementEligibility({ ...ride, ...overrides }).status,
      "unverified",
    );
  }
  const walk = phoneWalk();
  assertEquals(
    assessAchievementEligibility({
      ...walk,
      rawSteps: walk.rawSteps.map((s) => ({
        ...s,
        device_source: "client_estimate",
      })),
    }).status,
    "unverified",
  );
  assertEquals(
    assessAchievementEligibility({
      ...walk,
      recordedSteps: 1000,
      rawStepExpectedCount: 1000,
    }).status,
    "unverified",
  );
});

Deno.test("independent raw GPS before Start is context, not credited session distance", () => {
  const input = phoneRide();
  const originUs = Date.parse(start) * 1000;
  input.replay.edges.unshift({
    startUs: originUs - 1000000,
    endUs: originUs,
    distanceM: 2,
  });
  assertEquals(assessAchievementEligibility(input).status, "valid");
});

Deno.test("mixed GPS/motion session credits native steps without certifying whole mixed distance", () => {
  const input = fullInput("walking");
  input.adaptiveSnapshot.intervals[0].source = "motion";
  input.measurementCoverage.moving_support_sources.push(
    "native_pedometer_gait",
  );
  const result = assessAchievementEligibility(input);
  assertEquals(result.status, "valid");
  const credit = result.evidence.credit_contract as Record<string, unknown>;
  assertEquals(credit.distance, false);
  assertEquals(credit.steps, true);
});

Deno.test("phone step allowances still reject impossible rates, missing movement and indoor short windows", () => {
  const input = phoneWalk();
  for (
    const overrides of [
      { rawSteps: input.rawSteps.map((s) => ({ ...s, steps_count: 19 })) },
      {
        measurementCoverage: {
          ...input.measurementCoverage,
          supported_moving_ms: 0,
          unknown_active_ms: 123000,
        },
      },
      {
        measurementCoverage: {
          ...input.measurementCoverage,
          supported_moving_ms: 29000,
          unknown_active_ms: 94000,
        },
      },
      { rawSteps: [] },
      { rawStepExpectedCount: 1000 },
    ]
  ) {
    assertEquals(
      assessAchievementEligibility({ ...input, ...overrides }).status,
      "unverified",
    );
  }
});

Deno.test("uncounted independent raw edges do not inflate canonical distance or duration", () => {
  const input = phoneRide(5000, 0);
  const originUs = Date.parse(start) * 1000;
  input.replay.edges.unshift({
    startUs: originUs,
    endUs: originUs + 1000000,
    distanceM: 2,
  });
  const result = assessAchievementEligibility(input);
  assertEquals(result.status, "valid");
  assertEquals(result.evidence.uncredited_replayed_edge_count, 1);
  assertEquals(
    (result.evidence.credit_contract as Record<string, unknown>).distance_km,
    0.22,
  );
});

Deno.test("supported observational source alone is not rejected when coverage has no unknown time", () => {
  const input = fullInput("walking", "indoor");
  input.rawSteps[0].device_source = "iosCoreMotion_observational";
  assertEquals(assessAchievementEligibility(input).status, "valid");
});

Deno.test("casual 80–98 spm walking has no moderate-intensity cadence floor", () => {
  for (const cadence of [80, 85, 98]) {
    const input = fullInput("walking", "indoor");
    input.recordedSteps = cadence * 2;
    input.rawSteps[0].steps_count = cadence * 2;
    assertEquals(
      assessAchievementEligibility({
        ...input,
        rawStepExpectedCount: cadence * 2,
      }).status,
      "valid",
    );
  }
});

Deno.test("observational native totals are upper evidence bounds, not accepted step equality", () => {
  const input = fullInput("walking", "indoor");
  input.rawSteps[0].device_source = "iosCoreMotion_observational";
  input.rawSteps[0].steps_count += 20;
  const result = assessAchievementEligibility(input);
  assertEquals(result.status, "valid");
  assertEquals(
    (result.evidence.credit_contract as Record<string, unknown>).steps_count,
    220,
  );
});

Deno.test("long unknown windows cannot inflate elapsed goal or record credit", () => {
  const result = assessAchievementEligibility(phoneRide(20000, 0));
  assertEquals(result.status, "valid");
  const credit = result.evidence.credit_contract as Record<string, unknown>;
  assertEquals(credit.distance, true);
  assertEquals(credit.duration, false);
  assertEquals(credit.personal_records, false);
});
