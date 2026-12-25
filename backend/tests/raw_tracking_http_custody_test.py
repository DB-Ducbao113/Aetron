"""Real PostgREST custody contract against a disposable synthetic test DB.

Requires the fixture owners/workouts from raw_gps_device_metadata_test.sql and
their synthetic JWTs. Refuses non-loopback endpoints. Never reads field data.
"""

import datetime as dt
import json
import os
import urllib.error
import urllib.parse
import urllib.request


BASE = os.environ["AETRON_RAW_TEST_HTTP_URL"].rstrip("/")
assert urllib.parse.urlsplit(BASE).hostname in ("127.0.0.1", "localhost")
TOKEN_A = os.environ["AETRON_RAW_TEST_OWNER_A_JWT"]
TOKEN_B = os.environ["AETRON_RAW_TEST_OWNER_B_JWT"]
WORKOUT = "00000000-0000-4000-8000-000000000001"
START = dt.datetime(2026, 12, 7, 9, tzinfo=dt.timezone.utc)
GPS_KEY = "workout_id,timestamp,latitude,longitude"
GPS_SELECT = GPS_KEY + ",received_at,heading_accuracy,speed_accuracy,altitude_accuracy,is_mocked"


def request(method, table, token, params, rows=None):
    url = BASE + "/" + table + "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(
        url, method=method,
        headers={
            "Authorization": "Bearer " + token,
            "Content-Type": "application/json",
            "Prefer": "resolution=ignore-duplicates,return=representation",
        },
        data=None if rows is None else json.dumps(rows).encode(),
    )
    with urllib.request.urlopen(req, timeout=15) as response:
        return json.loads(response.read())


def instant(value):
    return dt.datetime.fromisoformat(value.replace("Z", "+00:00"))


def key(row):
    return (
        row["workout_id"], instant(row["timestamp"]),
        float(row["latitude"]).hex(), float(row["longitude"]).hex(),
    )


def read_gps(token):
    result = []
    for offset in range(0, 4000, 250):
        page = request("GET", "raw_gps_points", token, {
            "select": GPS_SELECT, "workout_id": "eq." + WORKOUT,
            "timestamp": "gte." + START.isoformat(),
            "order": "id.asc", "limit": 250, "offset": offset,
        })
        result.extend(page)
        if len(page) < 250:
            return result
    raise AssertionError("Unexpected fixture row count")


def verify(token, batch):
    return request("POST", "rpc/verify_raw_gps_identities", token, {}, {
        "p_workout_id": WORKOUT,
        "p_identities": [
            {field: row[field] for field in ("timestamp", "latitude", "longitude")}
            for row in batch
        ],
    })


def main():
    rows = []
    for index in range(1675):
        captured = START + dt.timedelta(seconds=index, microseconds=123456)
        rows.append({
            "workout_id": WORKOUT, "timestamp": captured.isoformat(),
            "received_at": (captured + dt.timedelta(milliseconds=100)).isoformat(),
            "latitude": 10.123456789 + index * 0.00000001,
            "longitude": 106.987654321 - index * 0.00000001,
            "heading_accuracy": 4.5, "speed_accuracy": 0.25,
            "altitude_accuracy": 2.5, "is_mocked": False,
        })
    # Six duplicate groups, seven additional receipt events, same conflict keys.
    for index in [3, 15, 75, 103, 401, 1024, 1024]:
        duplicate = dict(rows[index])
        duplicate["received_at"] = (
            instant(duplicate["received_at"]) + dt.timedelta(seconds=1)
        ).isoformat()
        rows.append(duplicate)
    assert len(rows) == 1682 and len({key(row) for row in rows}) == 1675
    assert read_gps(TOKEN_A) == [], "Requires unused synthetic fixture"
    # Reversed batch order models delayed and out-of-order observations.
    batches = [rows[index:index + 250] for index in range(0, len(rows), 250)]
    for batch in reversed(batches):
        request("POST", "raw_gps_points", TOKEN_A,
                {"on_conflict": GPS_KEY, "select": GPS_KEY}, batch)
    # A retry after loss of the response cannot replace or duplicate identities.
    for batch in batches:
        result = request("POST", "raw_gps_points", TOKEN_A,
                         {"on_conflict": GPS_KEY, "select": GPS_KEY}, batch)
        assert result == [], "Retry unexpectedly inserted GPS rows"
    persisted = read_gps(TOKEN_A)
    assert len(persisted) == 1675
    # JSON float rendering is not the custody contract; compare exact original
    # keys against stored double precision inside PostgreSQL.
    for batch in batches:
        assert {row["ordinal"] for row in verify(TOKEN_A, batch)} == set(range(1, len(batch) + 1))
        assert verify(TOKEN_B, batch) == []
    bad_coordinate = dict(rows[0], latitude=rows[0]["latitude"] + 0.000000000001)
    bad_timestamp = dict(rows[0], timestamp=(instant(rows[0]["timestamp"]) + dt.timedelta(microseconds=1)).isoformat())
    assert verify(TOKEN_A, [bad_coordinate, bad_timestamp, rows[0]]) == [{"ordinal": 3}]
    print("Diagnostic JSON identity differences:", len({key(row) for row in rows} - {key(row) for row in persisted}))
    for row in persisted:
        assert row["received_at"] is not None
        assert row["heading_accuracy"] == 4.5
        assert row["speed_accuracy"] == 0.25
        assert row["altitude_accuracy"] == 2.5
        assert row["is_mocked"] is False
    assert read_gps(TOKEN_B) == [], "Cross-account read exposed evidence"
    foreign = dict(rows[0], timestamp=(START + dt.timedelta(hours=1)).isoformat())
    try:
        request("POST", "raw_gps_points", TOKEN_B,
                {"on_conflict": GPS_KEY, "select": GPS_KEY}, [foreign])
    except urllib.error.HTTPError as error:
        assert error.code == 403
    else:
        raise AssertionError("Cross-account write was accepted")
    assert len(read_gps(TOKEN_A)) == 1675
    print("PASS real HTTP: 1682 synthetic observations, 1675 exact persisted identities, zero duplicate insertions, metadata and owner RLS")


if __name__ == "__main__":
    main()
