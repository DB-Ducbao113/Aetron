import {
  assert,
  assertAlmostEquals,
  assertEquals,
} from "https://deno.land/std@0.224.0/assert/mod.ts";
import golden from "./p02_golden_vectors.json" with { type: "json" };
import { EligibilityGpsFilter } from "./eligibility_gps_filter.ts";
import { limitsFor, TrajectoryAdmission } from "./trajectory_admission.ts";
import {
  type ReplayGpsPoint,
  replayGpsEligibility,
  replayGpsEligibilityModes,
} from "./gnss_eligibility_replay.ts";

// Synthetic vectors executed against the unchanged Dart GpsSmoothingService,
// ExtendedKalmanFilter and AdaptiveGnssCorrectionEngine (2026-12-15).
// Covers all activity deadbands, a turn, partial measurements and stop/freeze.
for (const { activity, vectors } of golden) {
  Deno.test(`adaptive GNSS correction ${activity}: independent Dart golden positions/decisions`, () => {
    const filter = new EligibilityGpsFilter();
    let previous = { latitude: 10, longitude: 106 }, displayed = previous;
    filter.seed(previous);
    for (const v of vectors) {
      const point = { latitude: v.latitude, longitude: v.longitude };
      const out = filter.smooth({
        point,
        previous,
        displayed,
        accuracy: 3,
        speed: v.speed,
        speedAccuracy: 0.5,
        seconds: 1,
        gap: 0,
        reset: false,
        activity,
      });
      assertEquals(out.applied, v.applied);
      assertEquals(out.stationary, v.stationary);
      assertAlmostEquals(out.point.latitude, v.expectedLat, 1e-11);
      assertAlmostEquals(out.point.longitude, v.expectedLng, 1e-11);
      if (out.applied) {
        previous = point;
        if (!out.stationary) displayed = out.point;
      }
    }
  });
}

const start = "2026-12-15T01:00:00.123456Z",
  end = "2026-12-15T01:01:10.123456Z";
function raw(): ReplayGpsPoint[] {
  return Array.from({ length: 61 }, (_, i) => ({
    id: i + 1,
    timestamp: `2026-12-15T01:${
      i === 60 ? "01:00" : `00:${String(i).padStart(2, "0")}`
    }.123456Z`,
    received_at: `2026-12-15T01:${
      i === 60 ? "01:00" : `00:${String(i).padStart(2, "0")}`
    }.223456Z`,
    latitude: 10 + i / 111320,
    longitude: 106,
    accuracy: 3,
    speed: 1,
    speed_accuracy: 0.2,
    heading: 0,
    is_mocked: false,
    device_source: i ? "geolocator_position_stream" : "startup_gps_lock",
  }));
}
Deno.test("adaptive GNSS correction modes are deterministic, immutable, preserve capture microseconds and whole-mode differences", () => {
  const input = raw(), before = structuredClone(input);
  const modes = [...replayGpsEligibilityModes(input, "cycling", start, end)];
  assertEquals(modes, [
    ...replayGpsEligibilityModes(input, "cycling", start, end),
  ]);
  assertEquals(input, before);
  assertEquals(modes.map((m) => m.mode), ["production", "debug"]);
  assert(modes[0].replay.edges!.length > 0);
  assert(modes[1].replay.edges!.length > modes[0].replay.edges!.length);
  for (const mode of modes) {
    for (const e of mode.replay.edges!) {
      assertEquals(e.startUs % 1000, 456);
      assertEquals(e.endUs % 1000, 456);
      assert(e.distanceM > 0);
    }
  }
});
for (
  const [label, change] of [
    ["duplicate ID", (p: ReplayGpsPoint[]) => {
      p[10].id = p[9].id;
    }],
    ["equal capture", (p: ReplayGpsPoint[]) => {
      p[10].timestamp = p[9].timestamp;
    }],
    ["mocked fix", (p: ReplayGpsPoint[]) => {
      p[10].is_mocked = true;
    }],
    ["future capture", (p: ReplayGpsPoint[]) => {
      p[10].has_future_at_receipt = true;
    }],
    ["future recovery", (p: ReplayGpsPoint[]) => {
      p[10].has_future_recovery_at_receipt = true;
    }],
    ["missing receipt", (p: ReplayGpsPoint[]) => {
      delete p[10].received_at;
    }],
    ["reversed receipt", (p: ReplayGpsPoint[]) => {
      p[10].received_at = p[9].received_at;
    }],
    ["missing uncertainty", (p: ReplayGpsPoint[]) => {
      delete p[10].speed_accuracy;
    }],
    ["invalid coordinate", (p: ReplayGpsPoint[]) => {
      p[10].latitude = 91;
    }],
  ] as const
) {
  Deno.test(`adaptive GNSS correction ${label}: no fallback to raw or client metres`, () => {
    const input = raw();
    change(input);
    for (
      const mode of replayGpsEligibilityModes(input, "cycling", start, end)
    ) assertEquals(mode.replay.edges, null);
  });
}
Deno.test("adaptive GNSS correction blackout has no interpolated edge across missing capture", () => {
  const input = raw().filter((_, i) => i < 20 || i >= 30);
  const modes = [...replayGpsEligibilityModes(input, "cycling", start, end)];
  for (const mode of modes) {
    assert(mode.replay.edges!.length > 0);
    assert(mode.replay.edges!.every((e) => e.endUs - e.startUs <= 5e6));
  }
});
Deno.test("adaptive GNSS correction stationary coordinates do not create movement; reversed session is unavailable", () => {
  const input = raw().map((p) => ({
    ...p,
    latitude: 10,
    speed: 0,
    speed_accuracy: 0,
  }));
  assertEquals(replayGpsEligibility(input, "cycling", start, end).edges, []);
  assertEquals(replayGpsEligibility(input, "cycling", end, start).edges, null);
  assertEquals(replayGpsEligibility(input, "swimming", start, end).edges, null);
});
Deno.test("trajectory admission rejects sensor spikes even after outage; rejected fix cannot become next anchor", () => {
  const admission = new TrajectoryAdmission(limitsFor("cycling"));
  const p = {
    us: 0,
    latitude: 10,
    longitude: 106,
    accuracy: 3,
    speed: 2,
    heading: 0,
  };
  assertEquals(admission.process(p), { accepted: true, gap: false });
  assertEquals(admission.process({ ...p, us: 10e6, speed: 100 }), {
    accepted: false,
    gap: false,
  });
  assertEquals(admission.process({ ...p, us: 11e6, latitude: 10.00001 }), {
    accepted: true,
    gap: true,
  });
});

Deno.test("adaptive GNSS correction critical innovations stay predict-only until the fourth consecutive outlier reanchors", () => {
  const f = new EligibilityGpsFilter();
  let point = { latitude: 10, longitude: 106 };
  f.seed(point);
  const smooth = (candidate: typeof point) =>
    f.smooth({
      point: candidate,
      previous: point,
      displayed: point,
      accuracy: 1,
      speed: 3,
      speedAccuracy: 0.2,
      seconds: 1,
      gap: 0,
      reset: false,
      activity: "cycling",
    });
  point = smooth({ latitude: 10.00002, longitude: 106 }).point;
  const jump = { latitude: 10.01, longitude: 106.01 };
  for (let i = 0; i < 3; i++) {
    const result = smooth(jump);
    assertEquals(result.applied, false);
    assertEquals(result.point, point);
  }
  const fourth = smooth(jump);
  assertEquals(fourth.applied, true);
  assertEquals(fourth.point, jump);
});
