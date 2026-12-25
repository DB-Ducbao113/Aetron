"""Isolated integration PostgREST regression with synthetic JWTs and sessions.

Run only after cloning a disposable local QA database and applying migrations.
Uses local Docker PostgREST credentials only to connect to that disposable DB.
Refuses non-test DB names; starts a dedicated loopback REST container and
removes it on exit. No production credentials or network requests.
"""

import argparse
import base64
import datetime as dt
import hashlib
import hmac
import http.client
import json
import os
import pathlib
import secrets
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

DB = "aetron_worker4_integrated_20261207"
assert DB.startswith("aetron_worker4_")
PG = "supabase_db_aetron-e2e-prefield-20261207"
REST_SOURCE = "supabase_rest_aetron-e2e-prefield-20261207"
REST_TEMP = "aetron-worker4-isolated-rest-20261207"
PORT = 0
BASE = ""
OWNER_A = "11111111-0000-4000-8000-000000000001"
OWNER_B = "11111111-0000-4000-8000-000000000002"
SESSION = "22222222-0000-4000-8000-000000000001"
LATE = "22222222-0000-4000-8000-000000000002"
RUNNING = "22222222-0000-4000-8000-000000000003"
RUNNING_NONCE = "33333333-0000-4000-8000-000000000003"
CUSTODY_USER_A = "00000000-0000-4000-8000-00000000000a"
CUSTODY_USER_B = "00000000-0000-4000-8000-00000000000b"
CUSTODY_WORKOUT = "00000000-0000-4000-8000-000000000001"
COUNTS = {}


def shell(*args, capture=True):
    result = subprocess.run(args, capture_output=capture, text=True, check=True)
    return result.stdout.strip() if capture else ""


def sql(statement):
    return shell("docker", "exec", PG, "psql", "-XAtq", "-v",
                 "ON_ERROR_STOP=1", "-U", "supabase_admin", "-d", DB, "-c", statement)


def verify(name, value):
    if not value:
        raise AssertionError(f"FAILED {name}")
    COUNTS[name] = COUNTS.get(name, 0) + 1


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def jwt(secret, uid, role="authenticated"):
    header = b64(json.dumps({"alg": "HS256", "typ": "JWT"}).encode())
    claim = b64(json.dumps({
        "sub": uid, "role": role, "aud": "authenticated",
        "iat": int(time.time()), "exp": int(time.time()) + 3600,
    }).encode())
    body = header + "." + claim
    return body + "." + b64(hmac.new(secret.encode(), body.encode(), hashlib.sha256).digest())


def rest(method, endpoint, token=None, rows=None, expected=200, prefer=None):
    req = urllib.request.Request(
        BASE + endpoint, method=method,
        headers={
            **({"Authorization": "Bearer " + token} if token else {}),
            "Content-Type": "application/json",
            **({"Prefer": prefer} if prefer else {}),
        },
        data=None if rows is None else json.dumps(rows, separators=(",", ":")).encode(),
    )
    try:
        with urllib.request.urlopen(req, timeout=20) as response:
            code, raw = response.status, response.read()
    except urllib.error.HTTPError as error:
        code, raw = error.code, error.read()
    if code != expected:
        try:
            detail = json.loads(raw)
            detail = detail.get("code", "") + " " + str(detail.get("message", ""))[:130]
        except Exception:
            detail = "<unparseable>"
        raise AssertionError(f"{method} {endpoint.split('?')[0]} HTTP {code}; expected {expected}; {detail}")
    return json.loads(raw) if raw else None


def select(table, token, filters):
    return rest("GET", f"/{table}?select=*&{filters}", token)


def make_gps(workout, index, extended=False):
    observation = dt.datetime(2026, 12, 7, 9, 0, tzinfo=dt.timezone.utc)
    observation += dt.timedelta(seconds=index, microseconds=123456)
    row = {
        "workout_id": workout, "timestamp": observation.isoformat(),
        "latitude": 10.123456789 + index * 0.00000001,
        "longitude": 106.987654321 - index * 0.00000001,
        "speed": 1.25, "accuracy": 4.25,
        "device_source": "geolocator_position_stream",
    }
    if extended:
        row.update({
            "received_at": (observation + dt.timedelta(milliseconds=100)).isoformat(),
            "heading_accuracy": -1.0, "speed_accuracy": 0.25,
            "altitude_accuracy": 2.5, "is_mocked": True,
        })
    return row


def setup_fixtures():
    verify("disposable database initially empty",
           sql("select count(*) from public.workout_sessions") == "0")
    sql(f"""
        insert into auth.users(id,instance_id,aud,role,email,encrypted_password)
        values
        ('{OWNER_A}','00000000-0000-0000-0000-000000000000','authenticated','authenticated',
         'worker4-a@example.invalid',''),
        ('{OWNER_B}','00000000-0000-0000-0000-000000000000','authenticated','authenticated',
         'worker4-b@example.invalid','');
        insert into public.workout_sessions
          (id,user_id,activity_type,mode,started_at,ended_at,duration_sec,
           moving_time_sec,distance_km,processing_status)
        values
          ('{SESSION}','{OWNER_A}','walking','outdoor','2026-12-07 09:00:00+00',
           '2026-12-07 09:10:00+00',600,600,1.0,'client_finished_pending_processing'),
          ('{LATE}','{OWNER_A}','walking','outdoor','2026-12-07 09:00:00+00',
           '2026-12-07 09:10:00+00',600,600,1.0,'client_finished_pending_processing'),
          ('{RUNNING}','{OWNER_A}','walking','outdoor','2026-12-07 09:00:00+00',
           '2026-12-07 09:10:00+00',600,600,1.0,'client_finished_pending_processing');
    """)
    verify("auto-enqueue finished sessions", sql(
        "select count(*) from public.workout_processing_jobs "
        "where job_type='deterministic_finalize' and status='queued'") == "3")


def exercise(owner_a, owner_b, service):
    endpoint = "/raw_gps_points?on_conflict=workout_id,timestamp,latitude,longitude"
    legacy = make_gps(SESSION, 0)
    extended = make_gps(SESSION, 1, True)
    inserted = rest("POST", endpoint, owner_a, [legacy], expected=201,
                    prefer="resolution=ignore-duplicates,return=representation")
    verify("authenticated legacy GPS insert", len(inserted) == 1)
    stored = select("raw_gps_points", owner_a, "workout_id=eq." + SESSION)
    verify("legacy nullable metadata untouched", len(stored) == 1 and all(
        stored[0][field] is None for field in (
            "received_at", "heading_accuracy", "speed_accuracy", "altitude_accuracy", "is_mocked")))

    inserted = rest("POST", endpoint, owner_a, [extended], expected=201,
                    prefer="resolution=ignore-duplicates,return=representation")
    verify("authenticated extended GPS insert", len(inserted) == 1)
    stored = select("raw_gps_points", owner_a, "workout_id=eq." + SESSION)
    new = next(p for p in stored if p["received_at"] is not None)
    verify("extended metadata and signed sentinel custody",
           new["heading_accuracy"] == -1.0 and new["speed_accuracy"] == 0.25 and
           new["altitude_accuracy"] == 2.5 and new["is_mocked"] is True)

    retry = dict(extended, received_at="2026-12-07T09:45:00+00:00",
                 speed=99, is_mocked=False)
    duplicates = rest("POST", endpoint, owner_a, [retry], expected=201,
                      prefer="resolution=ignore-duplicates,return=representation")
    verify("duplicate GPS retry inserts zero rows", duplicates == [])
    stored = select("raw_gps_points", owner_a, "workout_id=eq." + SESSION)
    verify("first-written metadata retained", len(stored) == 2 and
           next(p for p in stored if p["received_at"] is not None)["is_mocked"] is True)
    workout = select("workout_sessions", owner_a, "id=eq." + SESSION)[0]
    verify("duplicate does not advance raw revision",
           workout["achievement_raw_revision"] == 2)

    ack = rest("POST", "/rpc/verify_raw_gps_identities", owner_a,
               {"p_workout_id": SESSION, "p_identities": [
                   {key: row[key] for key in ("timestamp", "latitude", "longitude")}
                   for row in (legacy, extended)
               ]})
    verify("exact identity RPC ordinals", ack == [{"ordinal": 1}, {"ordinal": 2}])
    bad = dict(extended, latitude=extended["latitude"] + 0.000001)
    ack = rest("POST", "/rpc/verify_raw_gps_identities", owner_a,
               {"p_workout_id": SESSION, "p_identities": [
                   {key: row[key] for key in ("timestamp", "latitude", "longitude")}
                   for row in (bad, extended)
               ]})
    verify("inexact identity rejected", ack == [{"ordinal": 2}])
    verify("cross-owner GPS isolation",
           select("raw_gps_points", owner_b, "workout_id=eq." + SESSION) == [])
    verify("cross-owner session isolation",
           select("workout_sessions", owner_b, "id=eq." + SESSION) == [])
    verify("cross-owner identity RPC isolation",
           rest("POST", "/rpc/verify_raw_gps_identities", owner_b,
                {"p_workout_id": SESSION, "p_identities": [{
                    key: extended[key] for key in ("timestamp", "latitude", "longitude")
                }]}) == [])
    foreign = make_gps(SESSION, 55)
    rest("POST", endpoint, owner_b, [foreign], expected=403,
         prefer="resolution=ignore-duplicates")
    verify("cross-owner write denied", len(select(
        "raw_gps_points", owner_a, "workout_id=eq." + SESSION)) == 2)

    invalid = dict(legacy, timestamp="not-a-timestamp")
    rest("POST", endpoint, owner_a, [make_gps(SESSION, 3), invalid], expected=400,
         prefer="resolution=ignore-duplicates")
    verify("invalid mixed batch fully rejected", len(select(
        "raw_gps_points", owner_a, "workout_id=eq." + SESSION)) == 2)
    rest("POST", "/rpc/verify_raw_gps_identities", owner_a,
         {"p_workout_id": SESSION, "p_identities": []}, expected=400)
    verify("identity RPC input size enforced", True)
    rest("POST", endpoint, None, [make_gps(SESSION, 4)], expected=401,
         prefer="resolution=ignore-duplicates")
    verify("anonymous upload denied", True)

    # Completed job is historical; a later authenticated GPS batch must suspend
    # its award and queue exactly one new deterministic job despite that history.
    sql(f"""update public.workout_processing_jobs set status='completed'
          where workout_id='{LATE}' and job_type='deterministic_finalize';
          update public.workout_sessions
          set achievement_eligibility_status='valid',
              achievement_eligibility_evidence='{{
                "credit_contract": {{
                  "version": 1, "distance": true, "duration": false,
                  "steps": false, "calories": false, "workout": true,
                  "personal_records": false, "distance_km": 1.0,
                  "duration_sec": null, "steps_count": null,
                  "calories_kcal": null
                }}
              }}'::jsonb,
              achievement_decided_revision=achievement_raw_revision
          where id='{LATE}';""")
    rest("POST", endpoint, owner_a, [make_gps(LATE, 7, True)], expected=201,
         prefer="resolution=ignore-duplicates")
    late = select("workout_sessions", owner_a, "id=eq." + LATE)[0]
    verify("late evidence suspends completed award",
           late["achievement_eligibility_status"] == "pending" and
           late["achievement_raw_revision"] == 1)
    jobs = select("workout_processing_jobs", owner_a, "workout_id=eq." + LATE)
    verify("late evidence creates exactly one new job",
           sum(j["status"] == "queued" for j in jobs) == 1 and
           sum(j["status"] == "completed" for j in jobs) == 1)

    # While the worker is running, the incoming GPS revision is serialized.
    sql(f"""update public.workout_processing_jobs
          set status='running', attempt_count=1, dispatch_nonce='{RUNNING_NONCE}'
          where workout_id='{RUNNING}' and job_type='deterministic_finalize';""")
    rest("POST", endpoint, owner_a, [make_gps(RUNNING, 8, True)], expected=201,
         prefer="resolution=ignore-duplicates")
    running_jobs = select("workout_processing_jobs", owner_a, "workout_id=eq." + RUNNING)
    job = running_jobs[0]["id"]
    invalid_claim = rest("POST", "/rpc/finish_workout_eligibility_processing", service, {
        "p_job_id": job, "p_claim_nonce": "33333333-0000-4000-8000-000000000004",
        "p_expected_raw_revision": 0,
        "p_result": None, "p_failure_reason": "incomplete_raw", "p_exhausted": True})
    verify("wrong claim nonce cannot mutate running job", invalid_claim == "stale_claim")
    stale = rest("POST", "/rpc/finish_workout_eligibility_processing", service, {
        "p_job_id": job, "p_claim_nonce": RUNNING_NONCE,
        "p_expected_raw_revision": 0,
        "p_result": None, "p_failure_reason": "incomplete_raw", "p_exhausted": True})
    verify("stale running job requeues instead of failing", stale == "stale_requeued")
    running = select("workout_sessions", owner_a, "id=eq." + RUNNING)[0]
    verify("stale worker cannot publish terminal decision",
           running["achievement_eligibility_status"] == "pending")
    rest("POST", "/rpc/finish_workout_eligibility_processing", owner_a,
         {"p_job_id": job, "p_claim_nonce": RUNNING_NONCE,
          "p_expected_raw_revision": 1,
          "p_failure_reason": "forged"}, expected=403)
    verify("client forbidden from trusted worker RPC", True)
    rest("POST", "/raw_step_intervals", owner_a, [{
        "workout_id": RUNNING, "interval_start": "2026-12-07T09:00:00Z",
        "interval_end": "2026-12-07T09:01:00Z",
        "steps_count": 120, "device_source": "androidStepCounter",
    }], expected=201)
    verify("step upload advances revision", select(
        "workout_sessions", owner_a, "id=eq." + RUNNING)[0][
            "achievement_raw_revision"] == 2)


def exercise_full_custody(custody_script, secret):
    if not custody_script:
        return
    file_path = pathlib.Path(custody_script).resolve()
    if file_path.name != "raw_tracking_http_custody_test.py" or not file_path.is_file():
        raise RuntimeError("Expected existing integration HTTP custody test")
    sql(f"""
        insert into auth.users(id,instance_id,aud,role,email,encrypted_password)
        values ('{CUSTODY_USER_A}','00000000-0000-0000-0000-000000000000',
            'authenticated','authenticated','worker4-custody-a@example.invalid',''),
        ('{CUSTODY_USER_B}','00000000-0000-0000-0000-000000000000',
            'authenticated','authenticated','worker4-custody-b@example.invalid','');
        insert into public.workout_sessions
          (id,user_id,activity_type,mode,started_at,processing_status)
        values ('{CUSTODY_WORKOUT}','{CUSTODY_USER_A}','walking','outdoor',
            '2026-12-07 09:00:00+00','client_recording');
    """)
    environment = os.environ.copy()
    environment.update({
        "AETRON_RAW_TEST_HTTP_URL": BASE,
        "AETRON_RAW_TEST_OWNER_A_JWT": jwt(secret, CUSTODY_USER_A),
        "AETRON_RAW_TEST_OWNER_B_JWT": jwt(secret, CUSTODY_USER_B),
    })
    result = subprocess.run(
        [sys.executable, str(file_path)], env=environment,
        text=True, capture_output=True,
    )
    if result.returncode:
        raise RuntimeError("Full PostgREST custody regression failed: " +
                           result.stderr[-2500:])
    print(result.stdout.strip())
    verify("1682-observation original integration REST custody", True)


def main():
    global PORT, BASE
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--custody-script", type=pathlib.Path)
    parser.add_argument("--custody-only", action="store_true")
    args = parser.parse_args()
    source = json.loads(shell("docker", "inspect", REST_SOURCE))[0]
    env = dict(v.split("=", 1) for v in source["Config"]["Env"] if "=" in v)
    parsed = urllib.parse.urlsplit(env["PGRST_DB_URI"])
    if not parsed.hostname or parsed.scheme not in ("postgres", "postgresql"):
        raise RuntimeError("Missing local PostgREST DB URI")
    # Use the existing local QA connector login for a NEW isolated DB only.
    db_uri = urllib.parse.urlunsplit(parsed._replace(path="/" + DB))
    network = next(iter(source["NetworkSettings"]["Networks"]))
    signing_secret = secrets.token_urlsafe(48)
    token_a = jwt(signing_secret, OWNER_A)
    token_b = jwt(signing_secret, OWNER_B)
    token_service = jwt(signing_secret, OWNER_A, "service_role")
    with socket.socket() as probe:
        probe.bind(("127.0.0.1", 0))
        PORT = probe.getsockname()[1]
        BASE = f"http://127.0.0.1:{PORT}"
    shell("docker", "run", "--rm", "-d", "--name", REST_TEMP,
          "--network", network, "-p", f"127.0.0.1:{PORT}:3000",
          "-e", "PGRST_DB_URI=" + db_uri, "-e", "PGRST_DB_SCHEMAS=public",
          "-e", "PGRST_DB_ANON_ROLE=anon", "-e", "PGRST_JWT_SECRET=" + signing_secret,
          source["Config"]["Image"])
    try:
        for index in range(80):
            try:
                rest("GET", "/raw_gps_points?select=id&limit=0", token_a)
                break
            except (urllib.error.URLError, AssertionError, OSError,
                    http.client.HTTPException):
                time.sleep(.15)
        else:
            print(shell("docker", "logs", REST_TEMP)[-2000:])
            raise RuntimeError("Isolated PostgREST readiness failed")
        if not args.custody_only:
            setup_fixtures()
            exercise(token_a, token_b, token_service)
        exercise_full_custody(args.custody_script, signing_secret)
        print("PASS: isolated authenticated PostgREST scenarios:", len(COUNTS))
        for name in COUNTS:
            print("PASS", name)
    finally:
        subprocess.run(["docker", "rm", "-f", REST_TEMP],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


if __name__ == "__main__":
    main()
