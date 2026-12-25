"""Real local cron -> pg_net -> Edge Runtime -> worker acceptance.

Only operates on the dedicated final-RC Docker stack. All new workout data
are synthetic. Never prints keys or touches a linked Supabase project.
The Edge Runtime must already be serving the two candidate worker functions.
"""

import argparse
import datetime as dt
import json
import pathlib
import re
import subprocess
import time
import tomllib
import urllib.error
import urllib.request
import uuid


ROOT = pathlib.Path(__file__).resolve().parents[1]
PROJECT = "aetron-e2e-final-rc-20261208"
QA = ROOT / ("." + PROJECT)
PG = "supabase_db_" + PROJECT
API = "http://127.0.0.1:57321"
INTERNAL_API = "http://supabase_kong_" + PROJECT + ":8000"


def sql(statement):
    result = subprocess.run(
        ["docker", "exec", "-i", PG, "psql", "-XAtq", "-v",
         "ON_ERROR_STOP=1", "-U", "postgres", "-d", "postgres"],
        input=statement, text=True, capture_output=True,
    )
    if result.returncode:
        # A failing provision command could include a secret; never echo SQL.
        raise RuntimeError("Local SQL failed (exit %d)" % result.returncode)
    return result.stdout.strip()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=pathlib.Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise SystemExit("Refusing to replace an existing verification receipt")
    config = tomllib.loads((QA / "supabase/config.toml").read_text())
    if (config["project_id"] != PROJECT or config["api"]["port"] != 57321
            or config["db"]["port"] != 57322):
        raise SystemExit("Refusing non-RC project or unexpected ports")
    status = json.loads(subprocess.check_output(
        ["supabase", "status", "--workdir", str(QA), "-o", "json"],
        stderr=subprocess.DEVNULL,
    ))
    if status["API_URL"] != API:
        raise SystemExit("Refusing non-RC API endpoint")
    env = dict(line.split("=", 1) for line in
               (QA / "field-worker.env").read_text().splitlines() if "=" in line)
    secret = env["AETRON_WORKER_DISPATCH_SECRET"]
    assert re.fullmatch(r"[a-f0-9]{64}", secret)
    assert sql("select count(*) from public.workout_processing_jobs "
               "where status in ('queued','running');") == "0", "Expected idle isolated QA"
    assert sql("select count(*) from cron.job where jobname = "
               "'dispatch-workout-processing-jobs' and active;") == "1"

    anon, service = status["ANON_KEY"], status["SERVICE_ROLE_KEY"]

    def request(path, expected, body=None, token=None, method=None, extra=None):
        headers = {"apikey": anon, "Content-Type": "application/json"}
        if token:
            headers["Authorization"] = "Bearer " + token
        headers.update(extra or {})
        req = urllib.request.Request(API + path, headers=headers, method=method,
            data=None if body is None else json.dumps(body).encode())
        try:
            with urllib.request.urlopen(req, timeout=20) as response:
                code, raw = response.status, response.read()
        except urllib.error.HTTPError as error:
            code, raw = error.code, error.read()
        if code != expected:
            raise AssertionError(f"{path.split('?')[0]}: HTTP {code}, expected {expected}")
        return json.loads(raw) if raw else None

    for name in ("deterministic-finalize-worker", "route-correction-worker"):
        request("/functions/v1/" + name, 401, {})
    # Provision only if absent, or already exactly the same isolated endpoint
    # and secret. Never replace unrelated Vault values.
    sql(f"""do $$ begin
        if exists (select 1 from vault.decrypted_secrets where name='project_url'
                   and decrypted_secret <> '{INTERNAL_API}') or
           exists (select 1 from vault.decrypted_secrets where name='workout_dispatch_secret'
                   and decrypted_secret <> '{secret}') then
          raise exception 'Conflicting local Vault config';
        end if;
        if not exists (select 1 from vault.secrets where name='project_url') then
          perform vault.create_secret('{INTERNAL_API}', 'project_url');
        end if;
        if not exists (select 1 from vault.secrets where name='workout_dispatch_secret') then
          perform vault.create_secret('{secret}', 'workout_dispatch_secret');
        end if;
      end $$;""")

    email = "field-dispatch-" + uuid.uuid4().hex + "@aetron.local"
    password = "LocalFieldOnly!" + uuid.uuid4().hex
    request("/auth/v1/signup", 200, {"email": email, "password": password})
    auth = request("/auth/v1/token?grant_type=password", 200,
                   {"email": email, "password": password})
    owner, token = auth["user"]["id"], auth["access_token"]
    wid = str(uuid.uuid4())
    end = dt.datetime.now(dt.timezone.utc) - dt.timedelta(seconds=2)
    start = end - dt.timedelta(seconds=60)
    row = "/rest/v1/workout_sessions?id=eq." + wid
    jobs_path = "/rest/v1/workout_processing_jobs?workout_id=eq." + wid
    request("/rest/v1/workout_sessions", 201, {
        "id": wid, "user_id": owner, "activity_type": "walking", "mode": "outdoor",
        "started_at": start.isoformat(), "processing_status": "client_recording",
        "metrics_version": 1,
    }, token)
    points = [{"workout_id": wid,
               "timestamp": (start + dt.timedelta(seconds=i * 5)).isoformat(),
               "latitude": 0, "longitude": i * 5 / 111195,
               "accuracy": 3, "speed": 1.0, "speed_accuracy": 0.2,
               "device_source": "geolocator_position_stream"} for i in range(12)]
    request("/rest/v1/raw_gps_points", 201, points, token)
    request("/rest/v1/raw_step_intervals", 201, [{
        "workout_id": wid, "interval_start": start.isoformat(),
        "interval_end": end.isoformat(), "steps_count": 100,
        "device_source": "androidStepCounter",
    }], token)
    request(row, 204, {"ended_at": end.isoformat(), "duration_sec": 60,
        "moving_time_sec": 60, "distance_km": 0.055, "steps": 100,
        "processing_status": "client_finished_pending_processing"}, token, "PATCH")
    print("Synthetic authenticated workout saved; waiting for actual cron dispatch", flush=True)

    def completed(kind, count):
        deadline = time.monotonic() + 100
        while time.monotonic() < deadline:
            jobs = request(jobs_path, 200, token=token)
            selected = [j for j in jobs if j["job_type"] == kind]
            if any(j["status"] == "failed" for j in selected):
                raise AssertionError(f"{kind}: job failed")
            if len(selected) == count and all(j["status"] == "completed" for j in selected):
                for j in selected:
                    assert j["attempt_count"] == 1 and j["dispatch_attempt_count"] == 1
                    assert j["dispatch_nonce"] is None
                    rid = int(j["last_dispatch_request_id"])
                    assert sql(f"select status_code from net._http_response where id={rid};") == "200"
                return selected
            time.sleep(1)
        raise AssertionError(f"{kind}: cron did not complete {count} job(s) within 100 seconds")

    initial = completed("deterministic_finalize", 1)
    first, = request(row, 200, token=token)
    assert first["processing_status"] == "client_finalized" and first["metrics_version"] >= 2
    revision = first["achievement_raw_revision"]
    assert first["achievement_decided_revision"] == revision
    assert first["achievement_eligibility_status"] != "pending"
    print("PASS real cron deterministic finalization and revision fence", flush=True)

    late = dict(points[-1], timestamp=end.isoformat(), longitude=60 / 111195)
    request("/rest/v1/raw_gps_points", 201, [late], token)
    second_jobs = completed("deterministic_finalize", 2)
    second, = request(row, 200, token=token)
    assert second["achievement_raw_revision"] == revision + 1
    assert second["achievement_decided_revision"] == revision + 1
    assert second["achievement_eligibility_status"] != "pending"
    print("PASS automatic late raw evidence reprocessing", flush=True)

    # Route correction is optional. Enqueue it explicitly as service role on
    # this synthetic session, then let the actual cron dispatch it.
    request("/rest/v1/workout_processing_jobs", 201, {
        "workout_id": wid, "job_type": "route_correction_finalize", "status": "queued",
    }, service)
    route = completed("route_correction_finalize", 1)
    third, = request(row, 200, token=token)
    assert third["distance_km"] == second["distance_km"]
    assert third["achievement_decided_revision"] == second["achievement_decided_revision"]
    assert third["route_distance_source"] != "matched"
    print("PASS automatic route worker; no fabricated matched distance", flush=True)

    receipt = {"project": PROJECT, "synthetic_workout_id": wid,
        "initial_revision": revision, "final_revision": third["achievement_raw_revision"],
        "eligibility": third["achievement_eligibility_status"],
        "jobs": [{"type": j["job_type"], "id": j["id"],
                  "http_request_id": j["last_dispatch_request_id"],
                  "attempt_count": j["attempt_count"],
                  "dispatch_attempt_count": j["dispatch_attempt_count"]}
                 for j in second_jobs + route],
        "initial_job_id": initial[0]["id"], "unsigned_workers": 401,
        "cron_run_count": int(sql("select count(*) from cron.job_run_details d join cron.job j "
            "on j.jobid=d.jobid where j.jobname='dispatch-workout-processing-jobs' "
            "and d.status='succeeded';"))}
    assert receipt["cron_run_count"] > 0
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("x") as f:
        f.write(json.dumps(receipt, indent=2) + "\n")
    print("PASS isolated real dispatcher acceptance; receipt saved", flush=True)


if __name__ == "__main__":
    main()
