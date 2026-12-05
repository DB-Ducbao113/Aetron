import { projectIdenticalGpsRows } from "./postgres_gps_custody.ts";

const point = {
  timestamp: "2026-12-05T00:00:00.000001Z",
  latitude: 45,
  longitude: 0,
  device_source: "geolocator_position_stream",
};

Deno.test("GPS transport preserves microsecond keys and normalizes timezone identity", () => {
  const rows = [
    point,
    { ...point, timestamp: "2026-12-05T01:00:00.000001+01:00" },
    { ...point, timestamp: "2026-12-05T00:00:00.000002Z" },
    { ...point, longitude: 1 },
  ];
  const result = projectIdenticalGpsRows(rows);
  if (result.length !== 3 || result[0] !== point || rows.length !== 4) {
    throw new Error(
      "Transport must remove only identical keys without mutating raw custody",
    );
  }
});

Deno.test("GPS transport refuses to erase conflicting payload or future-recovery evidence", () => {
  for (
    const changed of [
      { ...point, accuracy: 50 },
      { ...point, device_source: "recovery_future_at_receipt" },
      { ...point, has_future_at_receipt: true },
      { ...point, has_future_recovery_at_receipt: true },
    ]
  ) {
    let rejected = false;
    try {
      projectIdenticalGpsRows([point, changed]);
    } catch (error) {
      rejected = String(error).includes("different payloads");
    }
    if (!rejected) {
      throw new Error("Conflicts require actual database custody replay");
    }
  }
});

Deno.test("GPS transport refuses unqualified or overprecision timestamps", () => {
  for (
    const timestamp of [
      "2026-12-05T00:00:00",
      "invalid",
      "2026-12-05T00:00:00.0000001Z",
      "2026-02-30T00:00:00.000001Z",
      "2026-12-05T24:00:00Z",
      "0000-01-01T00:00:00Z",
      "2026-12-05T00:00:00+20:00",
    ]
  ) {
    let rejected = false;
    try {
      projectIdenticalGpsRows([{ ...point, timestamp }]);
    } catch {
      rejected = true;
    }
    if (!rejected) {
      throw new Error(`Unverified timestamp must fail: ${timestamp}`);
    }
  }
});
