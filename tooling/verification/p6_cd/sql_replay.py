"""Run exact frozen PB transport requests against the isolated PostgreSQL RPCs."""
import argparse
from datetime import datetime, timedelta
import hashlib
import json
from pathlib import Path
import subprocess
import uuid

PB_SHA256 = "414b4446a1408664e393ccc7edf4fb840547375dcd8c275e115f7f4d3c0f490a"
OWNER = "00000000-0000-4000-8000-000000000010"
OTHER = "00000000-0000-4000-8000-000000000011"
LEGACY = "00000000-0000-4000-8000-000000000090"
DIAGNOSTIC = "00000000-0000-4000-8000-000000000091"
OTHER_WORKOUT = "00000000-0000-4000-8000-000000000092"
MISSING_EVENT = "00000000-0000-4000-8000-000000000093"


def quote(value):
    if value is None:
        return "null"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return repr(value)
    return "'" + value.replace("'", "''") + "'"


def subject(sql, owner=OWNER):
    return (
        "set role authenticated; "
        f"set request.jwt.claim.sub = {quote(owner)}; {sql}"
    )


def invoke(container, sql, expected_error=None):
    result = subprocess.run(
        ["docker", "exec", "-i", container, "psql", "-X", "-qAt",
         "-v", "ON_ERROR_STOP=1", "-v", "VERBOSITY=verbose", "-U", "postgres"],
        input=sql, encoding="utf-8", capture_output=True, check=False,
    )
    if expected_error is not None:
        assert result.returncode and f"{expected_error}:" in result.stderr, result.stderr
        return ""
    if result.returncode:
        raise RuntimeError(result.stderr)
    return result.stdout.strip()


def upload_sql(workout, event_id, row):
    tag = row["device_source"]
    capture = datetime.fromisoformat(row["timestamp"].replace("Z", "+00:00"))
    future = "future_at_receipt" in tag
    values = (
        workout, event_id, row["timestamp"],
        (capture + timedelta(microseconds=-1 if future else 1))
        .isoformat(timespec="microseconds"),
        row["latitude"], row["longitude"], row["altitude"], row["speed"],
        row["accuracy"], row["heading"], tag, "utc_wall_paired",
        "future_at_receipt" if future else "ordinary", "recovery" in tag,
    )
    return "select public.p6_review_upload_observation(" + ", ".join(map(quote, values)) + ");"


def get_snapshot(container, workout):
    return json.loads(invoke(
        container, f"set role service_role; select public.p6_review_read_custody({quote(workout)});"
    ))


def seal(container, workout, members, owner=OWNER):
    sql = f"select public.p6_review_seal_observations({quote(workout)}, {quote(json.dumps(members))});"
    return invoke(container, subject(sql, owner)) == "t"


def case_members(snapshot):
    return [
        {"event_id": row["event_id"], "raw_id": row["raw_id"]}
        for row in snapshot["observations"]
    ]


def exercise(container, trace):
    results = []
    legacy = get_snapshot(container, LEGACY)
    assert legacy["context"] == "legacy" and not legacy["sealed"]
    assert get_snapshot(container, OTHER)["context"] == "unknown"

    for arm in trace["cases"]:
        workout = arm["workout"]["id"]
        owner = arm["workout"]["user_id"]
        assert owner == OWNER
        invoke(container, f"insert into public.workout_sessions values ({quote(workout)}, {quote(owner)});")
        assert get_snapshot(container, workout)["context"] == "modern"
        requests = [r for batch in arm["wire_requests"] for r in batch]
        missing = arm["case"].startswith("PB-04")
        members = []
        for order, row in enumerate(requests):
            event_id = str(uuid.uuid5(uuid.UUID(workout), f"frozen PB observation {order}"))
            cmd = upload_sql(workout, event_id, row)
            receipt = json.loads(invoke(container, subject(cmd)))
            assert json.loads(invoke(container, subject(cmd))) == receipt
            assert receipt["event_id"] == event_id and receipt["workout_id"] == workout
            members.append({"event_id": event_id, "raw_id": receipt["raw_id"]})
        assert members
        # Same length but different UUID, wrong raw key, and duplicate entry.
        impostor = [dict(x) for x in members]
        impostor[0]["event_id"] = str(uuid.uuid4())
        assert not seal(container, workout, impostor)
        wrong_row = [dict(x) for x in members]
        wrong_row[0]["raw_id"] = "2147483648"
        assert not seal(container, workout, wrong_row)
        assert not seal(container, workout, members + [members[0]])
        assert not seal(container, workout, members[:-1])
        if not missing:
            assert seal(container, workout, members[::-1])
            assert seal(container, workout, members)
            latest = requests[-1]
            latest_id = str(uuid.uuid5(uuid.UUID(workout), f"frozen PB observation {len(requests)-1}"))
            invoke(container, subject(upload_sql(workout, latest_id, latest)))
            invoke(container, subject(upload_sql(workout, str(uuid.uuid4()), latest)), "55000")
        snap = get_snapshot(container, workout)
        assert snap["sealed"] == (not missing)
        assert len(snap["archive"]) == (4 if missing else 6 if "PB-03" in arm["case"] else 5)
        assert len(snap["observations"]) == (5 if missing else 6)
        assert sorted(members, key=lambda x: x["event_id"]) == case_members(snap)
        results.append({"case": arm["case"], "workout": arm["workout"], "snapshot": snap})

    invoke(container, f"""insert into public.workout_sessions values
        ({quote(DIAGNOSTIC)}, {quote(OWNER)}), ({quote(OTHER_WORKOUT)}, {quote(OTHER)});""")
    row = dict(trace["cases"][0]["wire_requests"][0][0])
    row["timestamp"] = "2026-01-01T00:00:00.123456Z"
    first_id = "70000000-0000-4000-8000-000000000001"
    first = upload_sql(DIAGNOSTIC, first_id, row)
    receipt = json.loads(invoke(container, subject(first)))
    equivalent = dict(row, timestamp="2026-01-01T07:00:00.123456+07:00")
    assert json.loads(invoke(container, subject(upload_sql(DIAGNOSTIC, first_id, equivalent)))) == receipt
    second_id = "70000000-0000-4000-8000-000000000002"
    second = dict(row, timestamp="2026-01-01T00:00:00.123457Z")
    assert json.loads(invoke(container, subject(upload_sql(DIAGNOSTIC, second_id, second))))[
        "raw_id"] != receipt["raw_id"]
    invoke(container, subject(upload_sql(DIAGNOSTIC, first_id, second)), "23505")
    invoke(container, subject(upload_sql(OTHER_WORKOUT, first_id, row), OTHER), "23505")
    invoke(container, subject(first, OTHER), "42501")
    invoke(container, "set role anon; " + first, "42501")
    invoke(container, subject(f"select public.p6_review_read_custody({quote(DIAGNOSTIC)});"), "42501")
    invoke(container, subject("select * from p6_review.observation;"), "42501")
    assert not get_snapshot(container, OTHER_WORKOUT)["archive"]

    # Exercise a true failed transaction after inserting the raw archive row,
    # then a deferred constraint-trigger failure after both writes at COMMIT.
    invoke(container, """
      create function p6_review.test_abort() returns trigger language plpgsql
      as $$ begin
        if exists (select 1 from public.raw_gps_points where id = new.raw_id) then
          raise exception 'injected custody failure after raw insert' using errcode='23514';
        end if;
        return new;
      end $$;
      create trigger test_abort_raw_first before insert on p6_review.observation
        for each row execute function p6_review.test_abort();
    """)
    third_id = "70000000-0000-4000-8000-000000000003"
    third = dict(row, timestamp="2026-01-01T00:00:01.123456Z")
    original = get_snapshot(container, DIAGNOSTIC)
    invoke(container, subject(upload_sql(DIAGNOSTIC, third_id, third)), "23514")
    assert get_snapshot(container, DIAGNOSTIC) == original
    invoke(container, """
      drop trigger test_abort_raw_first on p6_review.observation;
      create constraint trigger test_abort_commit after insert on p6_review.observation
        deferrable initially deferred for each row execute function p6_review.test_abort();
    """)
    invoke(container, subject("begin;" + upload_sql(DIAGNOSTIC, third_id, third) + "commit;"), "23514")
    assert get_snapshot(container, DIAGNOSTIC) == original
    invoke(container, """
      drop trigger test_abort_commit on p6_review.observation;
      drop function p6_review.test_abort();
    """)
    invoke(container, subject(upload_sql(DIAGNOSTIC, third_id, third)))
    assert len(get_snapshot(container, DIAGNOSTIC)["observations"]) == 3
    invoke(container, f"insert into public.workout_sessions values ({quote(MISSING_EVENT)}, {quote(OWNER)});")
    missing_members = []
    for order, row in enumerate(trace["cases"][0]["wire_requests"][0]):
        event_id = str(uuid.uuid5(uuid.UUID(MISSING_EVENT), f"missing event control {order}"))
        ack = json.loads(invoke(container, subject(upload_sql(MISSING_EVENT, event_id, row))))
        missing_members.append({"event_id": event_id, "raw_id": ack["raw_id"]})
    complete_raw = get_snapshot(container, MISSING_EVENT)
    assert len(complete_raw["archive"]) == 5
    omitted_id = str(uuid.uuid5(uuid.UUID(MISSING_EVENT), "missing future collision"))
    raw_id = complete_raw["archive"][2]["id"]
    assert not seal(container, MISSING_EVENT, missing_members + [{"event_id": omitted_id, "raw_id": raw_id}])
    assert not get_snapshot(container, MISSING_EVENT)["sealed"]
    # An independently edited old raw archive cannot silently satisfy the seal.
    reference = results[0]["snapshot"]
    raw_id = reference["archive"][0]["id"]
    invoke(container, f"delete from public.raw_gps_points where id={int(raw_id)};")
    assert not get_snapshot(container, results[0]["workout"]["id"])["sealed"]
    print("SQL PASS: four PB snapshots, version and exact-set checks, role isolation, six-digit time, conflict, retry, both rollback checks")
    return {"cases": results, "legacy": legacy}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("container")
    parser.add_argument("trace", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    data = args.trace.read_bytes()
    assert hashlib.sha256(data).hexdigest() == PB_SHA256
    output = exercise(args.container, json.loads(data))
    args.output.write_text(json.dumps(output))


if __name__ == "__main__":
    main()
