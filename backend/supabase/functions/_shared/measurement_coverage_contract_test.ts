import fixtureJson from "../../../../test/helpers/benchmark/p6_measurement_coverage_fixtures.json" with {
  type: "json",
};
import {
  buildQuantizedCoveragePartition,
  deriveCoverageCompleteness,
  deriveMovingAvailability,
  deriveSecondsProjection,
  exactSecondsFromMs,
  extractMeasurementCoverage,
  MEASUREMENT_COVERAGE_VERSION,
  parseMeasurementCoverage,
} from "./measurement_coverage_contract.ts";

const PINNED_FIXTURE_SHA256 =
  "5149a78af6d3e23f217a58ac8da83afdf25853a6238180164db26c9eb3a2317e";

function assert(condition: unknown, message = "Assertion failed"): void {
  if (!condition) throw new Error(message);
}

function assertEquals(actual: unknown, expected: unknown, label = ""): void {
  const same = Object.is(actual, expected);
  if (!same) {
    throw new Error(
      `${label ? `${label}: ` : ""}Expected ${JSON.stringify(expected)}, got ${
        JSON.stringify(actual)
      }`,
    );
  }
}

function assertJsonEquals(
  actual: unknown,
  expected: unknown,
  label = "",
): void {
  const a = JSON.stringify(actual);
  const b = JSON.stringify(expected);
  if (a !== b) {
    throw new Error(
      `${label ? `${label}: ` : ""}Expected ${b}, got ${a}`,
    );
  }
}

function assertCloseTo(
  actual: number,
  expected: number,
  tolerance = 1e-12,
): void {
  if (!Number.isFinite(actual) || Math.abs(actual - expected) > tolerance) {
    throw new Error(
      `Expected ${actual} to be within ${tolerance} of ${expected}`,
    );
  }
}

function decodeTaggedFloats(value: unknown): unknown {
  if (value === "__NAN__") return Number.NaN;
  if (value === "__POS_INF__") return Number.POSITIVE_INFINITY;
  if (value === "__NEG_INF__") return Number.NEGATIVE_INFINITY;
  if (Array.isArray(value)) {
    return value.map(decodeTaggedFloats);
  }
  if (typeof value === "object" && value !== null) {
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(value)) {
      out[k] = decodeTaggedFloats(v);
    }
    return out;
  }
  return value;
}

function deepCloneRecord(
  source: Record<string, unknown>,
): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(source)) {
    if (Array.isArray(v)) {
      out[k] = [...v];
    } else if (typeof v === "object" && v !== null) {
      out[k] = deepCloneRecord(v as Record<string, unknown>);
    } else {
      out[k] = v;
    }
  }
  return out;
}

async function sha256Hex(bytes: Uint8Array): Promise<string> {
  const copy = new Uint8Array(bytes.byteLength);
  copy.set(bytes);
  const digest = new Uint8Array(
    await crypto.subtle.digest("SHA-256", copy.buffer),
  );
  return [...digest].map((b) => b.toString(16).padStart(2, "0")).join("");
}

const validById = new Map<string, Record<string, unknown>>();
for (const entry of fixtureJson.valid_cases) {
  validById.set(
    entry.id,
    decodeTaggedFloats(entry.payload) as Record<string, unknown>,
  );
}

function materializeInvalidPayload(
  entry: Record<string, unknown>,
): unknown {
  if (Object.prototype.hasOwnProperty.call(entry, "payload")) {
    return decodeTaggedFloats(entry["payload"]);
  }
  const baseId = entry["base_valid_id"] as string;
  const payload = deepCloneRecord(validById.get(baseId)!);
  const omit = entry["omit"] as string[] | undefined;
  if (omit) {
    for (const key of omit) {
      delete payload[key];
    }
  }
  const patch = entry["patch"] as Record<string, unknown> | undefined;
  if (patch) {
    for (const [k, v] of Object.entries(patch)) {
      payload[k] = decodeTaggedFloats(v);
    }
  }
  return payload;
}

const invalidById = new Map<string, unknown>();
for (const entry of fixtureJson.invalid_cases) {
  invalidById.set(
    entry.id,
    materializeInvalidPayload(entry as Record<string, unknown>),
  );
}

Deno.test("P6 shared measurement coverage fixture matches pinned SHA-256", async () => {
  const canonicalBytes = new TextEncoder().encode(
    `${JSON.stringify(fixtureJson, null, 2)}\n`,
  );
  const canonicalDigest = await sha256Hex(canonicalBytes);
  assertEquals(canonicalDigest, PINNED_FIXTURE_SHA256, "canonical JSON sha256");

  const fixtureUrl = new URL(
    "../../../../test/helpers/benchmark/p6_measurement_coverage_fixtures.json",
    import.meta.url,
  );
  const readPerm = await Deno.permissions.query({
    name: "read",
    path: fixtureUrl,
  });
  if (readPerm.state === "granted") {
    const rawBytes = await Deno.readFile(fixtureUrl);
    const rawDigest = await sha256Hex(rawBytes);
    assertEquals(rawDigest, PINNED_FIXTURE_SHA256, "raw file sha256");
  }
});

for (const entry of fixtureJson.valid_cases) {
  Deno.test(`valid_case ${entry.id}: accepts and matches enums/projections`, () => {
    const payload = decodeTaggedFloats(entry.payload);
    const resolution = parseMeasurementCoverage(payload);
    assertEquals(resolution.status, "valid", "status");
    assertEquals(resolution.isClaimValidationAllowed, true);
    assertEquals(resolution.canUpgradeToVerified, false);
    assertEquals(resolution.errors.length, 0);

    const coverage = resolution.coverage!;
    assertEquals(coverage.coverage_version, MEASUREMENT_COVERAGE_VERSION);
    assertEquals(
      coverage.supported_moving_ms +
        coverage.confirmed_stationary_ms +
        coverage.unknown_active_ms,
      coverage.elapsed_active_ms,
      "exact ms partition",
    );
    assertEquals(
      coverage.coverage_completeness,
      entry.expected.coverage_completeness,
      "coverage_completeness",
    );
    assertEquals(
      coverage.moving_availability,
      entry.expected.moving_availability,
      "moving_availability",
    );
    assertCloseTo(
      exactSecondsFromMs(coverage.supported_moving_ms),
      entry.expected.exact_supported_moving_sec,
    );

    const floorProj = deriveSecondsProjection(coverage, "floor");
    assertEquals(floorProj.rounding_rule, "floor");
    assertEquals(
      floorProj.elapsed_active_sec,
      entry.expected.derived_floor_sec.elapsed_active_sec,
    );
    assertEquals(
      floorProj.manual_paused_sec,
      entry.expected.derived_floor_sec.manual_paused_sec,
    );
    assertEquals(
      floorProj.supported_moving_sec,
      entry.expected.derived_floor_sec.supported_moving_sec,
    );
    assertEquals(
      floorProj.confirmed_stationary_sec,
      entry.expected.derived_floor_sec.confirmed_stationary_sec,
    );
    assertEquals(
      floorProj.unknown_active_sec,
      entry.expected.derived_floor_sec.unknown_active_sec,
    );

    const roundProj = deriveSecondsProjection(coverage, "round");
    assertEquals(roundProj.rounding_rule, "round");
    assertEquals(
      roundProj.elapsed_active_sec,
      entry.expected.derived_round_sec.elapsed_active_sec,
    );
    assertEquals(
      roundProj.manual_paused_sec,
      entry.expected.derived_round_sec.manual_paused_sec,
    );
    assertEquals(
      roundProj.supported_moving_sec,
      entry.expected.derived_round_sec.supported_moving_sec,
    );
    assertEquals(
      roundProj.confirmed_stationary_sec,
      entry.expected.derived_round_sec.confirmed_stationary_sec,
    );
    assertEquals(
      roundProj.unknown_active_sec,
      entry.expected.derived_round_sec.unknown_active_sec,
    );

    // Round-trip re-parse parity.
    const reparsed = parseMeasurementCoverage(coverage);
    assertEquals(reparsed.status, "valid");
    assertJsonEquals(reparsed.coverage, coverage);
  });
}

for (const entry of fixtureJson.invalid_cases) {
  Deno.test(`invalid_case ${entry.id}: fails closed with exact error codes`, () => {
    const payload = materializeInvalidPayload(
      entry as Record<string, unknown>,
    );
    const resolution = parseMeasurementCoverage(payload);
    assertEquals(resolution.status, "malformed", "status");
    assertEquals(resolution.isClaimValidationAllowed, false);
    assertEquals(resolution.canUpgradeToVerified, false);
    assertEquals(resolution.coverage, null);
    assertJsonEquals(
      resolution.errors.map((e) => e.code),
      entry.expected_error_codes,
      "error codes",
    );
  });
}

for (const entry of fixtureJson.container_cases) {
  Deno.test(`container_case ${entry.id}: resolves ${entry.expected_status}`, () => {
    let container: unknown = entry.container;
    if (
      typeof container === "object" &&
      container !== null &&
      !Array.isArray(container)
    ) {
      const materialized = { ...(container as Record<string, unknown>) };
      if ("coverage_ref" in materialized) {
        const refId = materialized["coverage_ref"] as string;
        delete materialized["coverage_ref"];
        materialized["coverage"] = deepCloneRecord(validById.get(refId)!);
      }
      if ("coverage_invalid_ref" in materialized) {
        const refId = materialized["coverage_invalid_ref"] as string;
        delete materialized["coverage_invalid_ref"];
        materialized["coverage"] = invalidById.get(refId);
      }
      container = materialized;
    }

    const legacyOpts = {
      storedDurationSec: "stored_duration_sec" in entry
        ? (entry.stored_duration_sec as number)
        : null,
      storedMovingTimeSec: "stored_moving_time_sec" in entry
        ? (entry.stored_moving_time_sec as number)
        : null,
      activityType: "activity_type" in entry
        ? (entry.activity_type as string)
        : null,
    };

    const resolution = extractMeasurementCoverage(container, legacyOpts);
    assertEquals(resolution.status, entry.expected_status, "status");
    assertEquals(resolution.canUpgradeToVerified, false);
    assertJsonEquals(
      resolution.errors.map((e) => e.code),
      entry.expected_error_codes,
      "error codes",
    );

    if (resolution.status === "legacy_absent") {
      assertEquals(
        resolution.legacyView.coverage_completeness,
        "legacy_unspecified",
      );
      assertEquals(
        resolution.legacyView.moving_availability,
        "legacy_unspecified",
      );
      assertEquals(
        resolution.legacyView.stored_duration_sec,
        legacyOpts.storedDurationSec,
      );
      assertEquals(
        resolution.legacyView.stored_moving_time_sec,
        legacyOpts.storedMovingTimeSec,
      );
      assertEquals(resolution.legacyView.energy_basis, "legacy_unspecified");
      assertEquals(resolution.legacyView.can_upgrade_to_verified, false);
      assertEquals(
        resolution.legacyView.metric_availability.cadence,
        legacyOpts.activityType === "cycling"
          ? "not_applicable"
          : "legacy_unspecified",
      );
    }
  });
}

for (const entry of fixtureJson.partition_builder_cases) {
  Deno.test(`partition_builder_case ${entry.id}: matches quantized ms partition`, () => {
    const toIntervals = (pairs: number[][]) =>
      pairs.map(([startUs, endUs]) => ({ startUs, endUs }));
    const result = buildQuantizedCoveragePartition({
      activeIntervalsUs: toIntervals(entry.active_us),
      movingIntervalsUs: toIntervals(entry.moving_us),
      stationaryIntervalsUs: toIntervals(entry.stationary_us),
      manualPausedIntervalsUs: toIntervals(entry.manual_paused_us),
    });

    assertEquals(result.elapsed_active_ms, entry.expected.elapsed_active_ms);
    assertEquals(result.manual_paused_ms, entry.expected.manual_paused_ms);
    assertEquals(
      result.supported_moving_ms,
      entry.expected.supported_moving_ms,
    );
    assertEquals(
      result.confirmed_stationary_ms,
      entry.expected.confirmed_stationary_ms,
    );
    assertEquals(result.unknown_active_ms, entry.expected.unknown_active_ms);
    assertEquals(
      result.supported_moving_ms +
        result.confirmed_stationary_ms +
        result.unknown_active_ms,
      result.elapsed_active_ms,
    );
    assertEquals(
      result.coverage_completeness,
      entry.expected.coverage_completeness,
    );
    assertEquals(
      result.moving_availability,
      entry.expected.moving_availability,
    );
    assertEquals(
      result.conflicting_overlap_us,
      entry.expected.conflicting_overlap_us,
    );
  });
}

Deno.test("mutually exclusive enum derivations cover all 5 non-legacy states cleanly", () => {
  assertEquals(
    deriveCoverageCompleteness({
      elapsed_active_ms: 0,
      supported_moving_ms: 0,
      confirmed_stationary_ms: 0,
      unknown_active_ms: 0,
    }),
    "empty",
  );
  assertEquals(
    deriveMovingAvailability({
      elapsed_active_ms: 0,
      supported_moving_ms: 0,
      unknown_active_ms: 0,
    }),
    "empty",
  );
  // Stationary + unknown with zero moving is partial overall, unavailable moving.
  assertEquals(
    deriveCoverageCompleteness({
      elapsed_active_ms: 10000,
      supported_moving_ms: 0,
      confirmed_stationary_ms: 4000,
      unknown_active_ms: 6000,
    }),
    "partial",
  );
  assertEquals(
    deriveMovingAvailability({
      elapsed_active_ms: 10000,
      supported_moving_ms: 0,
      unknown_active_ms: 6000,
    }),
    "unavailable",
  );
  // Derived seconds non-additivity check on V07.
  const v07 = parseMeasurementCoverage(
    validById.get("V07_partial_mixed_non_additive_derived_seconds"),
  );
  assert(v07.status === "valid");
  const fl = deriveSecondsProjection(v07.coverage!, "floor");
  assert(
    fl.supported_moving_sec + fl.confirmed_stationary_sec +
        fl.unknown_active_sec !== fl.elapsed_active_sec,
  );
});

Deno.test("native gait requires explicit opt-in and valid step coverage", () => {
  const coverage = deepCloneRecord(
    validById.get("V08_complete_positive_aligned_oak_max_safe_int")!,
  );
  coverage.moving_support_sources = ["native_pedometer_gait"];
  const options = { allowNativePedometerGait: true };
  assertEquals(extractMeasurementCoverage({ coverage }).status, "malformed");
  assertEquals(extractMeasurementCoverage({ coverage }, options).status, "valid");
  coverage.moving_support_sources = ["native_pedometer_gait", "none"];
  assertEquals(
    extractMeasurementCoverage({ coverage }, options).status,
    "malformed",
  );
});
