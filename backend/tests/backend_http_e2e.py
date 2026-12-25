"""HTTP regression on an isolated LOCAL Supabase only.

Usage: python3 tests/backend_http_e2e.py .aetron-e2e-20261120
Append --hervanta-zip PATH to replay published device measurements.
Requires migrated, disposable Supabase stack and cached Deno dependencies.
No external AI or email requests; no production credentials are read.
"""
import argparse
import contextlib
import datetime as dt
import hashlib
import hmac
import json
import os
from pathlib import Path
import shutil
import socket
import struct
import subprocess
import sys
import tempfile
import tomllib
import time
import urllib.error
import urllib.request
import uuid

from hervanta_gps_cases import hervanta_cases


ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("workspace", type=Path)
parser.add_argument("--hervanta-zip", type=Path)
args = parser.parse_args()
QA = args.workspace.resolve()
if not QA.is_relative_to(ROOT) or not QA.name.startswith(".aetron-e2e-"):
    raise SystemExit("Use a disposable .aetron-e2e-* workspace under backend")
if not (QA / "supabase/config.toml").is_file():
    raise SystemExit("Missing isolated local Supabase configuration")
status = subprocess.run(
    (["supabase"] if shutil.which("supabase") else ["npx", "--yes", "supabase@2.120.0"])
    + ["status", "--workdir", str(QA), "-o", "json"],
    capture_output=True, check=True, text=True,
)
local = json.loads(status.stdout)
base = local["API_URL"]
config = tomllib.loads((QA / "supabase/config.toml").read_text())
api_port = config["api"]["port"]
if base != f"http://127.0.0.1:{api_port}":
    raise SystemExit("Unexpected local QA endpoint")
anon, service = local["ANON_KEY"], local["SERVICE_ROLE_KEY"]
deno = shutil.which("deno") or str(Path.home() / ".deno/bin/deno")
fixture_key = "aetron-local-e2e-fixture-only-" + "x" * 32
env = {
    k: v for k, v in os.environ.items()
    if k in ("PATH", "HOME", "TMPDIR", "DENO_DIR", "LANG")
}
env.update(SUPABASE_URL=base, SUPABASE_ANON_KEY=anon,
           SUPABASE_SERVICE_ROLE_KEY=service,
           AETRON_WORKER_DISPATCH_SECRET=fixture_key)


def request(url, expected, body=None, token=None, method=None, extra=None):
    headers = {"Content-Type": "application/json", "apikey": anon}
    if token:
        headers["Authorization"] = "Bearer " + token
    headers.update(extra or {})
    req = urllib.request.Request(url, data=None if body is None else json.dumps(body).encode(),
                                 headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            code, raw = r.status, r.read()
    except urllib.error.HTTPError as e:
        code, raw = e.code, e.read()
    if code != expected:
        raise AssertionError(f"{method or req.get_method()} {url.split('?')[0]}: HTTP {code}, expected {expected}")
    return json.loads(raw) if raw else None


@contextlib.contextmanager
def function(name):
    # Only local HTTP is permitted even if a real provider key exists on host.
    with socket.socket() as probe:
        probe.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        probe.bind(("127.0.0.1", 8000))
    with tempfile.TemporaryFile() as logs:
        process = subprocess.Popen(
            [deno, "run", "--cached-only", "--allow-env",
             f"--allow-net=0.0.0.0:8000,127.0.0.1:{api_port}",
             str(ROOT / "supabase/functions" / name / "index.ts")],
            cwd=ROOT, env=env, stdout=logs, stderr=logs,
        )
        try:
            for _ in range(100):
                if process.poll() is not None:
                    raise RuntimeError(f"{name}: Deno exited {process.returncode}")
                try:
                    with socket.create_connection(("127.0.0.1", 8000), timeout=.2):
                        break
                except OSError:
                    time.sleep(.1)
            else:
                raise RuntimeError(f"{name}: HTTP startup timeout")
            yield "http://127.0.0.1:8000"
        finally:
            process.terminate()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()


def rest(table, expected, token, body=None, method=None, extra=None):
    return request(base + "/rest/v1/" + table, expected, body, token, method, extra)


def signup():
    email = "qa-" + uuid.uuid4().hex + "@aetron.local"
    password = "LocalQaOnly!" + uuid.uuid4().hex
    request(base + "/auth/v1/signup", 200, {"email": email, "password": password})
    auth = request(base + "/auth/v1/token?grant_type=password", 200,
                   {"email": email, "password": password})
    return auth["user"]["id"], auth["access_token"]


owner, token = signup()
other, other_token = signup()
print("PASS: two local signups and password logins", flush=True)
assert rest("v_user_stats?user_id=eq." + owner, 200, other_token) == []
# Exercise the real Auth redirect allowlist without sending email or logging tokens.
owner_email = request(base + "/auth/v1/admin/users/" + owner, 200,
                      token=service, method="GET")["email"]
for callback in ("io.supabase.flutter://callback", "com.aetron.app.fieldrc://callback"):
    link = request(base + "/auth/v1/admin/generate_link", 200,
                   {"type": "recovery", "email": owner_email, "redirect_to": callback}, service)
    assert link["redirect_to"] == callback, "Native recovery callback was replaced"
rejected = request(base + "/auth/v1/admin/generate_link", 200,
                   {"type": "recovery", "email": owner_email,
                    "redirect_to": "https://untrusted.invalid/callback"}, service)
assert rejected["redirect_to"] == config["auth"]["site_url"]
print("PASS: native recovery callbacks allowed; untrusted redirect rejected (no mail sent)", flush=True)



def local_sql(sql):
    return subprocess.run(
        ["docker", "exec", "supabase_db_" + QA.name.lstrip("."),
         "psql", "-XAt", "-v", "ON_ERROR_STOP=1", "-U", "postgres", "-c", sql],
        check=True, capture_output=True, text=True,
    ).stdout.strip()


def check_workouts_start():
    # The production column lacks the UUID default created by the repo's initial migration.
    local_sql("ALTER TABLE public.workout_sessions ALTER COLUMN id DROP DEFAULT")
    try:
        check_workouts_start_without_default()
    finally:
        local_sql("ALTER TABLE public.workout_sessions ALTER COLUMN id SET DEFAULT gen_random_uuid()")


def check_workouts_start_without_default():
    with function("workouts-start") as url:
        request(url, 401, {"activity_type": "walking"})
        request(url, 400, {"activity_type": "invalid"}, token)
        for mode in ("walking", "running", "cycling"):
            workout = request(url, 200, {"activity_type": mode, "mode": "outdoor"}, token)
            workout_id = workout["workout_id"]
            assert uuid.UUID(workout_id).version == 4
            row = "workout_sessions?id=eq." + workout_id
            session, = rest(row, 200, token)
            assert session["user_id"] == owner and session["activity_type"] == mode
            assert session["mode"] == "outdoor"
            assert session["processing_status"] == "client_recording"
            assert session["metrics_version"] == 1
            assert dt.datetime.fromisoformat(session["started_at"]) == (
                dt.datetime.fromisoformat(workout["started_at"]))
            assert rest(row, 200, other_token) == []
    print("PASS: Edge workout creation without a client UUID in all three modes", flush=True)


# Match the app's PostgREST session shell, including its client-generated UUID.
wid = str(uuid.uuid4())
start_time = dt.datetime.now(dt.timezone.utc) - dt.timedelta(seconds=4)
shell = {
    "id": wid, "user_id": owner, "activity_type": "walking", "mode": "outdoor",
    "started_at": start_time.isoformat(), "created_at": start_time.isoformat(),
    "processing_status": "client_recording", "moving_time_sec": 0, "metrics_version": 1,
}
for expected in (201, 200):
    rest("workout_sessions", expected, token, shell,
         extra={"Prefer": "resolution=merge-duplicates"})
assert len(rest("workout_sessions?id=eq." + wid, 200, token)) == 1
assert rest("workout_sessions?id=eq." + wid, 200, other_token) == []
points = [{"workout_id": wid, "timestamp": (start_time + dt.timedelta(seconds=i)).isoformat(),
           "latitude": 0.0, "longitude": i * .00001, "accuracy": 5, "speed": 1.1}
          for i in range(3)]


def check_gps_retry():
    first, second, third = points
    # Same timestamp as the second sample but distinct coordinates.
    fourth = {**second, "latitude": .00001}
    # Conflicting metadata must never overwrite the original sample.
    retry = {**first, "speed": 99}
    with function("gps-track") as url:
        request(url, 401, points)
        request(url, 404, points, other_token)
        assert request(url, 200, [first], token) == {"status": "ok", "count": 1}
        request(url, 404, [first], other_token)
        assert request(url, 200, [first], token) == {"status": "ok", "count": 1}
        request(url, 400, [first, {**second, "latitude": 91}], token)
        request(url, 400, [first, {**second, "workout_id": str(uuid.uuid4())}], token)
        assert request(url, 200, [retry, second, third, third, fourth], token) == {
            "status": "ok", "count": 5,
        }
        flagged = {**fourth, "device_source": "future_at_receipt_recovery"}
        request(url, 404, [flagged], other_token)
        audit_rows = "raw_gps_future_observations?workout_id=eq." + wid
        assert rest(audit_rows, 200, service) == []
        request(url, 200, [flagged, flagged], token)
        observations = rest(audit_rows, 200, service)
        assert len(observations) == 1 and observations[0]["is_recovery"] is True
    row = "raw_gps_points?workout_id=eq." + wid
    stored = rest(row, 200, token)
    assert len(stored) == 4
    assert next(p for p in stored if p["latitude"] == p["longitude"] == 0)["speed"] == 1.1
    assert rest(row, 200, other_token) == []
    # This is the contract already used by the released mobile client.
    rest("raw_gps_points?on_conflict=workout_id,timestamp,latitude,longitude", 201,
         token, points, extra={"Prefer": "resolution=ignore-duplicates"})
    assert len(rest(row, 200, token)) == 4
    print("PASS: GPS retries, mixed batch, first-write retention, legacy upsert and ownership",
          flush=True)


# Run both checks on the unpatched baseline so one failure cannot mask the other.
transport_errors = []
for check in (check_workouts_start, check_gps_retry):
    try:
        check()
    except AssertionError as error:
        transport_errors.append(f"{check.__name__}: {error}")
if transport_errors:
    raise SystemExit("\n".join(transport_errors))

with function("workouts-end") as url:
    finish = {"workout_id": wid, "duration_sec": 3, "moving_time_sec": 3,
              "distance_km": .002, "avg_speed_kmh": 2.4, "calories_kcal": 1, "steps": 3}
    request(url, 404, finish, other_token)
    request(url, 200, finish, token)
    request(url, 200, finish, token)


def run_worker(workout_id, worker, job_type):
    jobs = rest("workout_processing_jobs?workout_id=eq." + workout_id
                + "&job_type=eq." + job_type, 200, service)
    assert len(jobs) == 1 and jobs[0]["status"] == "queued"
    job = jobs[0]["id"]
    nonce = str(uuid.uuid4())
    rest("workout_processing_jobs?id=eq." + job, 204, service,
         {"dispatch_nonce": nonce, "dispatch_attempt_count": 1}, "PATCH")
    ts = str(int(time.time()))
    signature = hmac.new(fixture_key.encode(),
                         "\n".join([worker, job, workout_id, nonce, ts]).encode(),
                         hashlib.sha256).hexdigest()
    payload = {"job_id": job, "workout_id": workout_id, "dispatch_nonce": nonce}
    headers = {"X-Aetron-Worker-Timestamp": ts, "X-Aetron-Worker-Signature": signature}
    with function(worker) as url:
        request(url, 401, payload)
        result = request(url, 200, payload, extra=headers)
        assert result["status"] == "completed"
        assert request(url, 200, payload, extra=headers)["status"] == "noop"
    job_after = rest("workout_processing_jobs?id=eq." + job, 200, service)[0]
    assert job_after["status"] == "completed" and job_after["attempt_count"] == 1
    assert job_after["dispatch_nonce"] is None and job_after["dispatch_attempt_count"] == 1
    return result


def run_finalize(workout_id):
    run_worker(workout_id, "deterministic-finalize-worker", "deterministic_finalize")
    session, = rest("workout_sessions?id=eq." + workout_id, 200, token)
    assert session["metrics_version"] == 2 and session["processing_status"] == "client_finalized"
    return session


run_finalize(wid)
print("PASS: workout finish, signed worker, replay rejection and finalized metrics", flush=True)

with function("workouts-start") as url:
    recorded_id = request(url, 200, {
        "activity_type": "walking", "mode": "outdoor",
    }, token)["workout_id"]
recorded_row = "workout_sessions?id=eq." + recorded_id
recorded_km, recorded_kcal = .0425, 4
with function("workouts-end") as url:
    request(url, 200, {
        "workout_id": recorded_id, "duration_sec": 60, "moving_time_sec": 60,
        "distance_km": recorded_km, "avg_speed_kmh": 2.55,
        "calories_kcal": recorded_kcal, "steps": 0,
    }, token)
with function("gps-track") as url:
    request(url, 200, [{**point, "workout_id": recorded_id} for point in points], token)
rest(recorded_row, 204, token, {"client_research_result_json": {
    "version": 1, "session_id": recorded_id, "activity_type": "walking",
    "mode": "outdoor", "distance_km": recorded_km, "duration_sec": 60,
    "moving_time_sec": 60, "steps": 0, "calories_kcal": recorded_kcal,
    "audit": {
        "scientific_result_version": 1, "raw_gps_fix_count": len(points),
        "distance_selection_policy": "recorded_gps_distance", "live_distance_km": recorded_km,
    },
}}, "PATCH")
recorded_result = run_finalize(recorded_id)
assert recorded_result["distance_km"] == recorded_km
assert recorded_result["calories_kcal"] == recorded_kcal
recorded_audit = recorded_result["route_match_metrics_json"]["client_scientific_reconciliation"]
assert recorded_audit["server_raw_distance_km"] != recorded_km
assert recorded_audit["selected"] and not recorded_audit["exact_replay"]
print("PASS: GPS audit is separate from synchronized distance and calories", flush=True)

with function("workouts-start") as url:
    stationary = request(url, 200, {"activity_type": "walking", "mode": "outdoor"}, token)
stationary_id = stationary["workout_id"]
with function("workouts-end") as url:
    request(url, 200, {"workout_id": stationary_id, "duration_sec": 60, "moving_time_sec": 60,
                       "distance_km": .09, "avg_speed_kmh": 5.4, "calories_kcal": 10,
                       "steps": 120}, token)
stationary_row_path = "workout_sessions?id=eq." + stationary_id
ended_at = dt.datetime.fromisoformat(rest(stationary_row_path, 200, token)[0]["ended_at"])
started_at = ended_at - dt.timedelta(seconds=60)
rest(stationary_row_path, 204, service, {"started_at": started_at.isoformat()}, "PATCH")
stationary_points = [{"workout_id": stationary_id,
                     "timestamp": (started_at + dt.timedelta(seconds=second)).isoformat(),
                     "latitude": 0.0, "longitude": 0.0,
                     "accuracy": 5, "speed": 0} for second in range(61)]
with function("gps-track") as url:
    assert request(url, 200, stationary_points, token)["count"] == 61
stationary_result = run_finalize(stationary_id)
assert stationary_result["route_match_metrics_json"]["workout_validity_status"] == "unverified"
assert stationary_result["route_match_metrics_json"].get("workout_validity_reason") is None
assert stationary_result["distance_km"] == 0
assert stationary_result["steps"] == 120
assert stationary_result["moving_time_sec"] == 60
print("PASS: outdoor step claim without a GPS route is unverified and retains steps", flush=True)


def start_outdoor(activity):
    with function("workouts-start") as url:
        return request(url, 200, {"activity_type": activity, "mode": "outdoor"}, token)["workout_id"]


def upload_route(workout_id, count, sample_seconds, segment_m):
    start = dt.datetime.now(dt.timezone.utc) - dt.timedelta(seconds=count * sample_seconds + 1)
    rest("workout_sessions?id=eq." + workout_id, 204, service,
         {"started_at": start.isoformat()}, "PATCH")
    samples = [{
        "workout_id": workout_id,
        "timestamp": (start + dt.timedelta(seconds=i * sample_seconds)).isoformat(),
        "latitude": 0.0, "longitude": i * segment_m / 111195,
        "accuracy": 3, "speed": segment_m / sample_seconds,
    } for i in range(count)]
    with function("gps-track") as url:
        assert request(url, 200, samples, token)["count"] == count
    return samples


def finish_outdoor(workout_id, distance_km, duration, steps, calories):
    with function("workouts-end") as url:
        request(url, 200, {
            "workout_id": workout_id, "duration_sec": duration, "moving_time_sec": duration,
            "distance_km": distance_km, "avg_speed_kmh": distance_km * 3600 / duration,
            "steps": steps, "calories_kcal": calories,
        }, token)


# No measurement coverage or recorded GPS claim: persisted profile weight and
# canonical moving distance select the MET. Missing weight retains client kcal.
for weight, expected_kcal in ((None, 1), (75, 3)):
    if weight is not None:
        rest("user_profiles", 201, token, {"user_id": owner, "weight_kg": weight})
    running_id = start_outdoor("running")
    samples = upload_route(running_id, 8, 2, 34 / 7)
    intervals = [{
        "workout_id": running_id, "interval_start": first["timestamp"],
        "interval_end": second["timestamp"], "steps_count": 6,
    } for first, second in zip(samples, samples[1:])]
    for _ in range(2):
        rest("raw_step_intervals?on_conflict=workout_id,interval_start,interval_end",
             201, token, intervals, extra={"Prefer": "resolution=ignore-duplicates"})
    step_rows = "raw_step_intervals?workout_id=eq." + running_id
    assert len(rest(step_rows, 200, token)) == 7 and rest(step_rows, 200, other_token) == []
    finish_outdoor(running_id, .034, 14, 42, 1)
    running = run_finalize(running_id)
    assert (running["distance_km"], running["moving_time_sec"], running["steps"]) == (.034, 14, 42)
    assert running["calories_kcal"] == expected_kcal
    assert running["client_research_result_json"] is None
print("PASS: Running legacy calories 1 without profile weight, 3 with 75 kg; step retries retained 42",
      flush=True)

cycling_id = start_outdoor("cycling")
cycling_row = "workout_sessions?id=eq." + cycling_id
samples = upload_route(cycling_id, 16, 1, 5)
cycling_km = .09056225487872777
finish_outdoor(cycling_id, cycling_km, 15, 0, 1)
rest(cycling_row, 204, token, {"client_research_result_json": {
    "version": 1, "session_id": cycling_id, "activity_type": "cycling",
    "mode": "outdoor", "distance_km": cycling_km, "duration_sec": 15,
    "moving_time_sec": 15, "steps": 0, "calories_kcal": 1,
    "audit": {
        "scientific_result_version": 1, "raw_gps_fix_count": len(samples),
        "distance_selection_policy": "recorded_gps_distance", "live_distance_km": cycling_km,
    },
}}, "PATCH")
cycling = run_finalize(cycling_id)
reconciliation = cycling["route_match_metrics_json"]["client_scientific_reconciliation"]
assert reconciliation["server_raw_distance_km"] == .075
assert reconciliation["selected"] and not reconciliation["exact_replay"]
assert reconciliation["reason"] == "client_recording_distance_preserved"
# HTTP may display fewer significant digits for float8. Verify the stored bytes.
bits = local_sql(
    "SELECT encode(float8send(distance_km), 'hex') FROM public.workout_sessions "
    f"WHERE id = '{uuid.UUID(cycling_id)}'"
)
assert bits == struct.pack("!d", cycling_km).hex()
assert cycling["calories_kcal"] == 1

rest("workout_processing_jobs", 201, service, {
    "workout_id": cycling_id, "job_type": "route_correction_finalize", "status": "queued",
})
route = run_worker(cycling_id, "route-correction-worker", "route_correction_finalize")
assert route["reason"] == "scientific_server_audit_preserved"
assert rest(cycling_row, 200, token) == [cycling]
print("PASS: Cycling persisted 90.56225487872777 m from the archive, 75 m raw audit, route replay safe",
      flush=True)


def replay_hervanta(archive):
    outcomes = []
    for case, reference_stationary, points in hervanta_cases(archive):
        duration = round((points[-1][0] - points[0][0]) / 1000)
        with function("workouts-start") as url:
            wid_replay = request(url, 200, {"activity_type": "walking", "mode": "outdoor"}, token)["workout_id"]
        row_path = "workout_sessions?id=eq." + wid_replay
        with function("workouts-end") as url:
            request(url, 200, {
                "workout_id": wid_replay, "duration_sec": duration,
                "moving_time_sec": duration, "distance_km": .0015 * duration,
                "avg_speed_kmh": 5.4, "calories_kcal": duration // 6,
                "steps": 2 * duration,
            }, token)
        ended = dt.datetime.fromisoformat(rest(row_path, 200, token)[0]["ended_at"])
        end_ms = points[-1][0]

        def timestamp(source_ms):
            return (ended + dt.timedelta(milliseconds=source_ms - end_ms)).isoformat(
                timespec="milliseconds",
            )

        rest(row_path, 204, service, {"started_at": timestamp(points[0][0])}, "PATCH")
        with function("gps-track") as url:
            for offset in range(0, len(points), 500):
                batch = [
                    {**fields, "workout_id": wid_replay, "timestamp": timestamp(source_ms)}
                    for source_ms, fields in points[offset:offset + 500]
                ]
                assert request(url, 200, batch, token)["count"] == len(batch)
        session = run_finalize(wid_replay)
        metrics = session["route_match_metrics_json"]
        outcome = {
            "case": case, "reference_stationary": reference_stationary,
            "seconds": duration, "gps_fixes": len(points),
            "missing_speed_fixes": sum(fields["speed"] is None for _, fields in points),
            "status": metrics["workout_validity_status"],
            "reason": metrics.get("workout_validity_reason"),
            **{k: session[k] for k in ("distance_km", "steps", "calories_kcal", "moving_time_sec")},
        }
        if outcome["reason"] == "stationary_gps":
            assert outcome["status"] == "unverified"
            assert all(outcome[k] == 0 for k in ("distance_km", "steps", "calories_kcal", "moving_time_sec"))
        outcomes.append(outcome)
        print("HERVANTA " + json.dumps(outcome), flush=True)
    assert len(outcomes) == 9
    for reference_stationary in (True, False):
        group = [r for r in outcomes if r["reference_stationary"] == reference_stationary]
        summary = {
            "reference_stationary": reference_stationary,
            "cases": len(group),
            "stationary_gps": sum(r["reason"] == "stationary_gps" for r in group),
            "unverified": sum(r["status"] == "unverified" for r in group),
        }
        print("HERVANTA SUMMARY " + json.dumps(summary), flush=True)


if args.hervanta_zip is not None:
    replay_hervanta(args.hervanta_zip)

with function("generate-workout-insight") as url:
    data = {"workout_id": wid, "language": "vi"}
    request(url, 404, data, other_token)
    first = request(url, 200, data, token)
    second = request(url, 200, data, token)
    assert first["source"] == "fallback_rule" and first["id"] == second["id"]
print("PASS: AI fallback, persistent cache and ownership", flush=True)

# Seed a local-only verification challenge. No external email is sent.
email = "qa-" + uuid.uuid4().hex + "@gmail.com"
code = "123456"
hash_value = hashlib.sha256(f"{owner}:{email}:{code}".encode()).hexdigest()
rest("user_recovery_emails", 201, service, {"user_id": owner, "recovery_email": email})
rest("recovery_email_verifications", 201, service, {
    "user_id": owner, "recovery_email": email, "code_hash": hash_value,
    "expires_at": (dt.datetime.now(dt.timezone.utc) + dt.timedelta(minutes=10)).isoformat(),
})
with function("recovery-email-start") as url:
    request(url, 401, {"recovery_email": email})
    request(url, 400, {"recovery_email": "invalid"}, token)
with function("recovery-email-verify") as url:
    request(url, 400, {"recovery_email": email, "code": code}, other_token)
    request(url, 400, {"recovery_email": email, "code": "000000"}, token)
    assert request(url, 200, {"recovery_email": email, "code": code}, token)["verified_at"]
    request(url, 400, {"recovery_email": email, "code": code}, token)
print("PASS: recovery validation, wrong code, correct code and replay rejection", flush=True)
print("LOCAL HTTP E2E PASS (no live email or LLM provider calls)")
