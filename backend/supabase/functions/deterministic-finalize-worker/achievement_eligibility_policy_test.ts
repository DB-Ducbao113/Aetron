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

Deno.test("indoor platform steps do not verify recorded distance", () => {
  const verdict = assessAchievementEligibility(caseInput({
    mode: "indoor",
    rawGpsCount: 0,
    rawGpsExpectedCount: 0,
    segments: [],
  }));
  assertEquals(verdict.status, "unverified");
  assertEquals(verdict.reasons, ["indoor_distance_evidence_unavailable"]);
});

Deno.test("indoor running cadence is not independently verified distance", () => {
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
  assertEquals(verdict.reasons, ["indoor_distance_evidence_unavailable"]);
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

Deno.test("normal but slower walkers abstain without false invalidation", () => {
  const verdict = assessAchievementEligibility(caseInput({
    rawSteps: [{
      interval_start: start,
      interval_end: "2026-12-07T10:02:00Z",
      steps_count: 120,
      device_source: "androidStepCounter",
    }],
  }));
  assertEquals(verdict.status, "unverified");
});

Deno.test("cycling abstains even with clean GPS (motorcycle, elite and downhill)", () => {
  for (const speedCase of ["motorcycle", "elite", "downhill"]) {
    const verdict = assessAchievementEligibility(caseInput({
      activityType: "cycling",
      recordedDistanceKm: speedCase === "motorcycle" ? 14.389 : 1.2,
      rawSteps: [],
    }));
    assertEquals(verdict.status, "unverified");
    assertEquals(verdict.reasons, ["cycling_pedal_evidence_unavailable"]);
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
    "unverified",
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
