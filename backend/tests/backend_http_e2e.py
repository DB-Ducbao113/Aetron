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
import subprocess
import sys
import tempfile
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
if base != "http://127.0.0.1:56321":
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
             "--allow-net=0.0.0.0:8000,127.0.0.1:56321",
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
with function("workouts-start") as url:
    request(url, 401, {"activity_type": "walking"})
    workout = request(url, 200, {"activity_type": "walking", "mode": "outdoor"}, token)
wid = workout["workout_id"]
assert rest("workout_sessions?id=eq." + wid, 200, other_token) == []
assert rest("v_user_stats?user_id=eq." + owner, 200, other_token) == []
print("PASS: workout creation and cross-account RLS", flush=True)

points = [{"workout_id": wid, "timestamp": (dt.datetime.now(dt.timezone.utc)
           + dt.timedelta(seconds=i)).isoformat(), "latitude": 0.0,
           "longitude": i * .00001, "accuracy": 5, "speed": 1.1}
          for i in range(3)]
with function("gps-track") as url:
    request(url, 404, points, other_token)
    assert request(url, 200, points, token)["count"] == 3
assert len(rest("raw_gps_points?workout_id=eq." + wid, 200, token)) == 3
print("PASS: GPS upload and ownership enforcement", flush=True)

with function("workouts-end") as url:
    finish = {"workout_id": wid, "duration_sec": 3, "moving_time_sec": 3,
              "distance_km": .002, "avg_speed_kmh": 2.4, "calories_kcal": 1, "steps": 3}
    request(url, 404, finish, other_token)
    request(url, 200, finish, token)


def run_finalize(workout_id):
    jobs = rest("workout_processing_jobs?workout_id=eq." + workout_id, 200, service)
    assert len(jobs) == 1 and jobs[0]["status"] == "queued"
    job = jobs[0]["id"]
    nonce = str(uuid.uuid4())
    rest("workout_processing_jobs?id=eq." + job, 204, service,
         {"dispatch_nonce": nonce, "dispatch_attempt_count": 1}, "PATCH")
    ts = str(int(time.time()))
    signature = hmac.new(fixture_key.encode(),
                         "\n".join(["deterministic-finalize-worker", job, workout_id, nonce, ts]).encode(),
                         hashlib.sha256).hexdigest()
    payload = {"job_id": job, "workout_id": workout_id, "dispatch_nonce": nonce}
    headers = {"X-Aetron-Worker-Timestamp": ts, "X-Aetron-Worker-Signature": signature}
    with function("deterministic-finalize-worker") as url:
        request(url, 401, payload)
        request(url, 200, payload, extra=headers)
        assert request(url, 200, payload, extra=headers)["status"] == "noop"
    job_after = rest("workout_processing_jobs?id=eq." + job, 200, service)[0]
    session = rest("workout_sessions?id=eq." + workout_id, 200, token)[0]
    assert job_after["status"] == "completed" and job_after["attempt_count"] == 1
    assert job_after["dispatch_nonce"] is None and session["metrics_version"] == 2
    assert session["processing_status"] == "client_finalized"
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
