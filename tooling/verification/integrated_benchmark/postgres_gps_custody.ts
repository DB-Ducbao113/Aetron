// Host replay adapter for identical samples only. The production unique key is
// (workout_id, timestamp, latitude, longitude); each call handles one workout.
// PostgreSQL timestamps retain microseconds, unlike JavaScript Date:
// https://www.postgresql.org/docs/17/datatype-datetime.html
// Conflicting payloads need the database/trigger replay, not silent projection.
export function projectIdenticalGpsRows<
  T extends { timestamp: string; latitude: number; longitude: number },
>(points: T[]): T[] {
  const byKey = new Map<string, T>();
  for (const point of points) {
    const stamp =
      /^(\d{4})-(\d{2})-(\d{2})T([01]\d|2[0-3]):[0-5]\d:[0-5]\d(?:\.(\d{1,6}))?(?:Z|[+-](?:0\d|1[0-5]):[0-5]\d)$/
        .exec(point.timestamp);
    const milliseconds = Date.parse(point.timestamp);
    const year = Number(stamp?.[1]);
    const month = Number(stamp?.[2]);
    const day = Number(stamp?.[3]);
    if (
      !stamp || !Number.isSafeInteger(milliseconds) || year < 1 ||
      month < 1 || month > 12 || day < 1 ||
      day > new Date(Date.UTC(year, month, 0)).getUTCDate()
    ) {
      throw new Error(
        "Archived GPS time requires a timezone and microsecond precision",
      );
    }
    const microseconds = BigInt(milliseconds) * 1000n +
      BigInt((stamp[5] ?? "").padEnd(6, "0").slice(3));
    const key = JSON.stringify([
      microseconds.toString(),
      point.latitude,
      point.longitude,
    ]);
    const first = byKey.get(key);
    if (first) {
      const payload = (row: T) =>
        JSON.stringify(
          Object.entries({ ...row, timestamp: microseconds.toString() })
            .sort(([a], [b]) => a.localeCompare(b)),
        );
      if (payload(first) !== payload(point)) {
        throw new Error(
          "GPS key has different payloads; use the database custody replay",
        );
      }
    } else {
      byKey.set(key, point);
    }
  }
  return [...byKey.values()];
}
