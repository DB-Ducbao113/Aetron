"""Verify archived Isar readback via loopback PostgREST and PostgreSQL."""

import argparse
import base64
from datetime import datetime, timezone
import hashlib
import hmac
import json
import os
from pathlib import Path
import struct
import subprocess
from uuid import uuid4

ROOT = Path(__file__).resolve().parents[3]
CONTAINER = "aetron-automated-custody-pg-20261203"
WORKER = Path(__file__).with_name("raw_gps_transport_worker.ts")
TRACKS = ("0_9", "2_0", "2_2", "2_7", "2_8", "17_4")
ISAR_ARCHIVE_SHA256 = "2eb14e955e4787a022981b4aa23d8695836a71edcac54e465d5f43a6c1463d5d"
GPS_FIELDS = "timestamp,latitude,longitude,altitude,speed,accuracy,heading,device_source"
STEP_FIELDS = "interval_start,interval_end,steps_count,device_source"
GPS_KEY = "workout_id,timestamp,latitude,longitude"
STEP_KEY = "workout_id,interval_start,interval_end"
DATA_FIELDS = ("distanceKm", "durationSec", "movingTimeSec", "steps", "caloriesKcal")


def require(condition, finding):
    if not condition:
        raise ValueError(finding)


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def archived_rows(path):
    wanted = {f"walking/{track}": track for track in TRACKS}
    found = {}
    with path.open() as stream:
        for line in stream:
            row = json.loads(line)
            if row["id"] in wanted:
                track = wanted.pop(row["id"])
                require(row["client"]["storage"] == "isar_readback", f"{track}: Isar custody is missing")
                found[track] = row
                if not wanted:
                    break
    require(not wanted, "Missing registered archive workout")
    return found


def run(argv, payload=None):
    result = subprocess.run(argv, text=True, input=payload, capture_output=True, check=False)
    require(result.returncode == 0, f"{argv[0]} exited with {result.returncode}")
    return result.stdout


def token(secret, role, owner):
    def encode(value):
        return base64.urlsafe_b64encode(value).rstrip(b"=")

    claims = json.dumps({"role": role, "sub": owner}).encode()
    body = encode(b'{"alg":"HS256","typ":"JWT"}') + b"." + encode(claims)
    return (body + b"." + encode(hmac.digest(secret, body, "sha256"))).decode()


def rest(method, path, bearer, *, body=None, prefer=None, expected=200):
    # Requests stay inside the disposable network namespace. Never accept a
    # configurable endpoint or print archived payloads and authorization headers.
    args = ["docker", "exec", "-i", CONTAINER, "curl", "-sS", "--max-time", "15",
            "-w", "\n%{http_code}", "-X", method, "-H", f"Authorization: Bearer {bearer}",
            f"http://127.0.0.1:3000/{path}"]
    if body is not None:
        args.extend(["-H", "Content-Type: application/json", "--data-binary", "@-"])
    if prefer:
        args.extend(["-H", f"Prefer: {prefer}"])
    data, status = run(args, None if body is None else json.dumps(body)).rsplit("\n", 1)
    result = json.loads(data) if data else None
    code = result.get("code") if isinstance(result, dict) else None
    require(int(status) == expected, f"{method} {path.split('?')[0]} HTTP {status} instead of {expected} ({code})")
    return result


def upload(table, conflict, workout, entries, owner):
    for offset in range(0, len(entries), 250):
        records = [{**row, "workout_id": workout} for row in entries[offset:offset + 250]]
        rest("POST", f"{table}?on_conflict={conflict}", owner, body=records,
             prefer="resolution=ignore-duplicates", expected=201)


def read_raw(workout, service):
    gps = f"{GPS_FIELDS},has_future_at_receipt,has_future_recovery_at_receipt"
    return {
        "rawGpsPoints": rest("GET", f"raw_gps_points_for_audit?workout_id=eq.{workout}&select={gps}&order=timestamp,id", service),
        "rawStepIntervals": rest("GET", f"raw_step_intervals?workout_id=eq.{workout}&select={STEP_FIELDS}&order=interval_start,id", service),
    }


def database(sql):
    return run(["docker", "exec", CONTAINER, "psql", "-XqAt", "-v", "ON_ERROR_STOP=1",
                "-U", "postgres", "-c", sql]).strip()


def create_owner(owner):
    sql = ("insert into auth.users (id,aud,role,email,raw_app_meta_data,raw_user_meta_data) "
           f"values ('{owner}','authenticated','authenticated','{owner}@aetron.local','{{}}','{{}}')")
    database(sql)


def stage_row(row, owner_id, owner, service):
    original = row["worker_input"]
    gps = original["rawGpsPoints"]
    steps = original["rawStepIntervals"]
    uid = str(uuid4())
    session = {**original["workout"], "id": uid, "user_id": owner_id}
    claim = {**session["client_research_result_json"], "session_id": uid}
    session["client_research_result_json"] = claim
    require(len(gps) > 2 and gps[0] == gps[1], "First Isar observations differ")
    require(len(gps) - 1 == len({(p["timestamp"], p["latitude"], p["longitude"]) for p in gps}),
            "Additional GPS duplicate or conflict in archived workout")
    path = f"workout_sessions?id=eq.{uid}"
    rest("POST", "workout_sessions", owner, body=session, expected=201)
    upload("raw_gps_points", GPS_KEY, uid, gps[:2], owner)
    partial = read_raw(uid, service)
    require(len(partial["rawGpsPoints"]) == 1, "First exact-key pair did not collapse")
    for attempt in range(2):
        upload("raw_gps_points", GPS_KEY, uid, gps, owner)
        upload("raw_step_intervals", STEP_KEY, uid, steps, owner)
        stored = read_raw(uid, service)
        if attempt == 0:
            first_upload = stored
        else:
            require(first_upload == stored, "Retry changed the original raw rows")
    require(len(stored["rawGpsPoints"]) == claim["audit"]["raw_gps_fix_count"] == len(gps) - 1,
            "Transport and archived unique GPS counts differ")
    require(len(stored["rawStepIntervals"]) == len(steps), "Persisted step interval count differs")
    saved, = rest("GET", path, service)
    require(saved["client_research_result_json"] == claim, "Server mutated the archived client claim")
    stored_hex = database(f"select encode(float8send(distance_km),'hex') from workout_sessions where id='{uid}'")
    require(stored_hex == struct.pack("!d", claim["distance_km"]).hex(), "PostgreSQL changed the supplied float8 bits")
    service_input = {"workout": saved, "userProfile": original["userProfile"]}
    return {"id": uid, "path": path, "claim": claim, "gps_count": len(gps), "step_count": len(steps),
            "inputs": [original, {**service_input, **partial}, {**service_input, **stored}],
            "stored_hex": stored_hex}


def verify_and_publish(track, stage, results, published, owner, service, float8_output):
    archived, partial, ready, precision_control = results
    require(archived["pending"] is None and partial["pending"] == "awaiting_raw_gps_upload" and ready["pending"] is None,
            f"{track}: unexpected raw readiness")
    before, after = archived["metrics"], ready["metrics"]
    original = before["routeMatchMetricsJson"]["client_scientific_reconciliation"]
    reconciled = after["routeMatchMetricsJson"]["client_scientific_reconciliation"]
    require(original["reason"] == published["reconciliation"]["reason"] == "inconsistent_recording_distance"
            and abs(before["distanceKm"] * 1000 - published["distance_m"]) < 1e-9,
            f"{track}: published disagreement not reproduced")
    claim_km = stage["claim"]["distance_km"]
    returned_km = stage["inputs"][2]["workout"]["distance_km"]
    preserved = precision_control["metrics"]
    control_audit = preserved["routeMatchMetricsJson"]
    require(preserved["distanceKm"] == claim_km
            and control_audit["client_scientific_reconciliation"]["reason"] == "client_recording_distance_preserved",
            f"{track}: claim not preserved in single-field precision control")
    require(after == preserved, f"{track}: serialized value changed worker reconciliation")
    if float8_output == "round-trip":
        require(returned_km == claim_km, f"{track}: transport did not round-trip float8 exactly")
    else:
        require(returned_km != claim_km, f"{track}: expected stock decimal shortening was absent")
    require(reconciled["server_raw_distance_km"] == original["server_raw_distance_km"]
            and control_audit["workout_validity_status"] == "unverified"
            and reconciled["exact_replay"] is False
            and all(after[key] == before[key] for key in DATA_FIELDS[1:]),
            f"{track}: normalized transport altered worker evidence")

    job = {"workout_id": stage["id"], "job_type": "deterministic_finalize"}
    created, = rest("POST", "workout_processing_jobs", owner, body=job, prefer="return=representation", expected=201)
    require(created["status"] == "queued", "Authenticated submit did not enqueue")
    rest("POST", "workout_processing_jobs", owner, body=job, expected=409)
    columns = dict(zip(("distance_km", "duration_sec", "moving_time_sec", "steps", "calories_kcal"), DATA_FIELDS))
    terminal = {column: after[key] for column, key in columns.items()}
    rest("PATCH", stage["path"], service, expected=204, body={**terminal,
         "route_match_metrics_json": after["routeMatchMetricsJson"], "processing_status": "client_finalized",
         "metrics_version": 2})
    rest("PATCH", f"workout_processing_jobs?id=eq.{created['id']}", service,
         expected=204, body={"status": "completed", "attempt_count": 1})
    rest("PATCH", stage["path"], owner, expected=204,
         body={"distance_km": 0, "metrics_version": 1, "client_research_result_json": None})
    rest("POST", "workout_processing_jobs", owner, body=job, expected=409)
    persisted, = rest("GET", stage["path"], service)
    summary, = rest("GET", f"v_workout_processing_status?workout_id=eq.{stage['id']}", service)
    stored_terminal_hex = database(
        f"select encode(float8send(distance_km),'hex') from workout_sessions where id='{stage['id']}'"
    )
    require(stored_terminal_hex == struct.pack("!d", terminal["distance_km"]).hex()
            and persisted["distance_km"] == returned_km
            and all(persisted[k] == terminal[k] for k in terminal if k != "distance_km")
            and persisted["client_research_result_json"] == stage["claim"]
            and persisted["route_match_metrics_json"]["client_scientific_reconciliation"] == reconciled
            and summary["metrics_version"] == 2 and summary["processing_status"] == "client_finalized"
            and summary["deterministic_job_id"] == created["id"] and summary["deterministic_job_status"] == "completed"
            and summary["deterministic_attempt_count"] == 1 and summary["queued_job_count"] == 0,
            f"{track}: terminal retry changed accepted archive, canonical fields, or job ownership")
    print(track, stage["gps_count"], summary["raw_gps_point_count"], summary["raw_step_interval_count"],
          stage["stored_hex"], returned_km, claim_km, after["distanceKm"], reconciled["reason"],
          after["routeMatchMetricsJson"]["workout_validity_status"], flush=True)


def conflict_probe(owner_id, owner, service, secret):
    instant = datetime(2024, 1, 1, tzinfo=timezone.utc).isoformat()
    plain = {"timestamp": instant, "latitude": 10.0, "longitude": 20.0, "device_source": "gps"}
    flagged = {**plain, "device_source": "gps_recovery_future_at_receipt"}
    distinct = {**plain, "latitude": 10.00001}
    for first, next_row in ((plain, flagged), (flagged, plain)):
        uid = str(uuid4())
        rest("POST", "workout_sessions", owner, expected=201, body={"id": uid, "user_id": owner_id,
             "activity_type": "Walking", "mode": "outdoor", "started_at": instant})
        upload("raw_gps_points", GPS_KEY, uid, [first, next_row, distinct, flagged], owner)
        a, b = read_raw(uid, service)["rawGpsPoints"]
        require(a["device_source"] == first["device_source"] and a["has_future_at_receipt"]
                and a["has_future_recovery_at_receipt"] and b["latitude"] == distinct["latitude"]
                and not b["has_future_at_receipt"], "Conflicting GPS provenance not retained")
        other = token(secret, "authenticated", str(uuid4()))
        require(rest("GET", f"raw_gps_points?workout_id=eq.{uid}", other) == [],
                "A different owner can see raw GPS rows")
        denied = rest("POST", f"raw_gps_points?on_conflict={GPS_KEY}", other,
                      body=[{**flagged, "workout_id": uid, "latitude": 11.0}],
                      prefer="resolution=ignore-duplicates", expected=403)
        require(denied["code"] == "42501" and len(read_raw(uid, service)["rawGpsPoints"]) == 2,
                "Denied raw write leaked a new sample")
    print("Synthetic provenance: both arrival orders, both coordinate keys, and foreign scope verified.")


def main(archive, float8_output):
    require(run(["docker", "inspect", "--format", "{{.HostConfig.NetworkMode}}", CONTAINER]).strip() == "none",
            "Refusing to write outside the disposable isolated container")
    client = archive / "post-client.jsonl"
    result = archive / "post-results.jsonl"
    receipt = json.loads((archive / "post-receipt.json").read_text())
    expected = json.loads((ROOT / "docs/research/final_integrated_system_results.json").read_text())["receipt"]
    require(receipt == expected and receipt["host_result_sha256"] == digest(result), "Archived receipt differs")
    require(digest(client) == ISAR_ARCHIVE_SHA256, "Archived native Isar readback bytes differ")
    chosen = archived_rows(client)
    published = archived_rows(result)
    secret = os.environ["AETRON_LOCAL_REST_JWT_SECRET"].encode()
    owner_id = str(uuid4())
    create_owner(owner_id)
    owner = token(secret, "authenticated", owner_id)
    service = token(secret, "service_role", owner_id)
    staged = {track: stage_row(chosen[track], owner_id, owner, service) for track in TRACKS}
    for stage in staged.values():
        ready = stage["inputs"][2]
        stage["inputs"].append({**ready, "workout": {**ready["workout"], "distance_km": stage["claim"]["distance_km"]}})
    cases = [item for stage in staged.values() for item in stage["inputs"]]
    result = run(["deno", "run", "--cached-only", str(WORKER)], json.dumps(cases)).splitlines()
    require(len(result) == len(cases), "Incomplete Deno worker output")
    print("track isar_gps persisted_gps persisted_steps float8_hex rest_km claim_km canonical_km reason validity")
    for i, track in enumerate(TRACKS):
        verify_and_publish(track, staged[track], [json.loads(item) for item in result[4 * i:4 * i + 4]],
                           published[track]["worker"], owner, service, float8_output)
    conflict_probe(owner_id, owner, service, secret)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--float8-output", choices=("image-default", "round-trip"), required=True)
    args = parser.parse_args()
    main(args.archive, args.float8_output)
