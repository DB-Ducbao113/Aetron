"""Verify database optimization in a dedicated disposable localhost Supabase.

From backend: python3 tests/database_optimization_qa.py .aetron-e2e-db-opt-20261208 --prepare
Then --apply, then --verify. No field/production credentials or external AI calls.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import re
import subprocess
import time
import tomllib
import urllib.error
import urllib.parse
import urllib.request
import uuid

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("workspace", type=Path)
parser.add_argument("--prepare", action="store_true")
parser.add_argument("--apply", action="store_true")
parser.add_argument("--verify", action="store_true")
parser.add_argument("--legacy-gps", action="store_true",
                    help="Exercise the optional GPS audit column from manual legacy schemas")
parser.add_argument("--parity-output", type=Path)
args = parser.parse_args()
qa = args.workspace.resolve()
if qa.parent != ROOT or not qa.name.startswith(".aetron-e2e-db-opt-"):
    raise SystemExit("Requires a dedicated backend/.aetron-e2e-db-opt-* workspace")
config = tomllib.loads((qa / "supabase/config.toml").read_text())
status = subprocess.run(["supabase", "status", "--workdir", str(qa), "-o", "json"],
                        capture_output=True, text=True, check=True)
local = json.loads(status.stdout)
BASE = local["API_URL"]
assert BASE == f"http://127.0.0.1:{config['api']['port']}"
ANON, SERVICE = local["ANON_KEY"], local["SERVICE_ROLE_KEY"]
PG = "supabase_db_" + config["project_id"]
STATE = qa / "database-optimization-fixture.json"
MIGRATION = ROOT / "supabase/migrations/202612080001_database_optimization.sql"


def sql(statement):
    result = subprocess.run(["docker", "exec", "-i", PG, "psql", "-XAtq",
                             "-v", "ON_ERROR_STOP=1", "-U", "postgres", "-d", "postgres"],
                            input=statement, capture_output=True, text=True, check=True)
    return result.stdout.strip()


def request(path, token=None, body=None, method="GET", expected=200, prefer=None):
    headers = {"apikey": ANON, "Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    if prefer:
        headers["Prefer"] = prefer
    req = urllib.request.Request(BASE + path, method=method, headers=headers,
                                 data=None if body is None else json.dumps(body).encode())
    try:
        with urllib.request.urlopen(req, timeout=20) as response:
            code, raw = response.status, response.read()
    except urllib.error.HTTPError as error:
        code, raw = error.code, error.read()
    assert code == expected, f"{method} {path.split('?')[0]} HTTP {code}, expected {expected}"
    return json.loads(raw) if raw else None


def rest(table, token=None, body=None, method="GET", expected=200, prefer=None, **params):
    return request("/rest/v1/" + table + "?" + urllib.parse.urlencode(params),
                   token, body, method, expected, prefer)


def signup():
    credentials = {"email": "db-opt-" + uuid.uuid4().hex + "@aetron.local",
                   "password": "LocalDbOnly!" + uuid.uuid4().hex}
    request("/auth/v1/signup", body=credentials, method="POST")
    session = request("/auth/v1/token?grant_type=password", body=credentials, method="POST")
    return session["user"]["id"], session["access_token"]


def payload(owner, workout, hash_value):
    return {"user_id": owner, "workout_id": workout, "payload_hash": hash_value,
            "source": "fallback_rule", "insight_json": {"headline": "synthetic cache fixture"}}


if args.prepare:
    assert sql("select count(*) from information_schema.columns where table_schema='public' "
               "and table_name='workout_ai_insights' and column_name='cache_key';") == "0", \
        "Preparation requires the pre-optimization migration chain"
    owner, token = signup()
    other, other_token = signup()
    workout = str(uuid.uuid4())
    points = [{"lat": 10 + i / 100000, "lng": 106.1} for i in range(2000)]
    rest("workout_sessions", SERVICE, {
        "id": workout, "user_id": owner, "activity_type": "running", "mode": "outdoor",
        "started_at": "2026-01-01T00:00:00Z", "ended_at": "2026-01-01T00:10:00Z",
        "duration_sec": 600, "moving_time_sec": 590, "distance_km": 1.2,
        "steps": 1500, "avg_speed_kmh": 7.2, "calories_kcal": 60,
        "filtered_route_json": [points], "matched_route_json": [points],
        "processing_status": "client_finalized", "metrics_version": 2,
    }, "POST", 201, "return=representation")
    legacy = payload(owner, workout, "a" * 64)
    original = rest("workout_ai_insights", SERVICE, [legacy, legacy, legacy],
                    "POST", 201, "return=representation")
    assert len(original) == 3
    STATE.write_text(json.dumps({"owner": owner, "token": token, "other": other,
                                 "other_token": other_token, "workout": workout,
                                 "original": original}))
    STATE.chmod(0o600)
    print("RED reproduced: 3 stored rows for one identical cache request; expected 1 canonical row")

if args.apply:
    if args.legacy_gps:
        sql("alter table public.workout_sessions add column if not exists gps_analysis jsonb;")
    sql(MIGRATION.read_text())
    print("PASS: additive migration applied to dedicated disposable database")

if args.verify:
    state = json.loads(STATE.read_text())
    # A resumed verification may outlive its synthetic access tokens. Generate
    # a fresh local-only session without sending mail or storing credentials.
    for user_key, token_key in [("owner", "token"), ("other", "other_token")]:
        user = request("/auth/v1/admin/users/" + state[user_key], SERVICE)
        link = request("/auth/v1/admin/generate_link", SERVICE,
                       {"type": "magiclink", "email": user["email"]}, "POST")
        session = request("/auth/v1/verify", body={"type": "magiclink", "token_hash": link["hashed_token"]},
                          method="POST")
        state[token_key] = session["access_token"]
    STATE.write_text(json.dumps(state))
    STATE.chmod(0o600)
    owner, token, workout = state["owner"], state["token"], state["workout"]
    original_ids = {row["id"] for row in state["original"]}
    rows = rest("workout_ai_insights", SERVICE, user_id="eq." + owner,
                workout_id="eq." + workout, payload_hash="eq." + "a" * 64)
    assert len(rows) == len(state["original"])
    assert sorted([{k: v for k, v in row.items() if k != "cache_key"} for row in rows],
                  key=lambda row: row["id"]) == sorted(state["original"], key=lambda row: row["id"])
    winners = [row for row in rows if row["cache_key"] is not None]
    expected_winner = min(state["original"], key=lambda row: (row["created_at"], row["id"]))
    assert len(winners) == 1 and winners[0]["id"] == expected_winner["id"]
    print("PASS: all 3 historical rows/content preserved, deterministic canonical winner")

    concurrent_hash = uuid.uuid4().hex * 2
    new = payload(owner, workout, concurrent_hash)

    def concurrent_insert(_):
        inserted = rest("workout_ai_insights", token, new, "POST", 201,
                        "resolution=ignore-duplicates,return=representation",
                        on_conflict="user_id,workout_id,cache_key")
        winner = rest("workout_ai_insights", token, user_id="eq." + owner,
                      workout_id="eq." + workout, cache_key="eq." + concurrent_hash)
        assert len(inserted) <= 1 and len(winner) == 1
        return winner[0]["id"]

    with ThreadPoolExecutor(max_workers=8) as pool:
        ids = list(pool.map(concurrent_insert, range(8)))
    assert len(set(ids)) == 1
    print("PASS: 8 concurrent PostgREST inserts converge on one canonical stored ID")

    # Execute the actual Edge cache helper against PostgREST too; transport-only
    # tests alone cannot prove its conflict/readback path matches the database.
    helper = (ROOT / "supabase/functions/generate-workout-insight/cache.ts").as_uri()
    environment = {key: value for key, value in os.environ.items()
                   if key in ("PATH", "HOME", "TMPDIR", "DENO_DIR", "LANG")}
    environment.update(DB_OPT_URL=BASE, DB_OPT_ANON=ANON, DB_OPT_TOKEN=token,
                       DB_OPT_PAYLOAD=json.dumps(payload(owner, workout, uuid.uuid4().hex * 2)))
    runner = subprocess.run([
        "deno", "run", "--cached-only", "--allow-env=DB_OPT_URL,DB_OPT_ANON,DB_OPT_TOKEN,DB_OPT_PAYLOAD",
        f"--allow-net=127.0.0.1:{config['api']['port']}", "--ext=ts", "-",
    ], input=f'''
import {{ createClient }} from "https://esm.sh/@supabase/supabase-js@2.105.1";
import {{ persistCachedInsight }} from "{helper}";
const client = createClient(Deno.env.get("DB_OPT_URL")!, Deno.env.get("DB_OPT_ANON")!, {{
  auth: {{ persistSession: false, autoRefreshToken: false }},
  global: {{ headers: {{ Authorization: "Bearer " + Deno.env.get("DB_OPT_TOKEN") }} }}
}});
const payload = JSON.parse(Deno.env.get("DB_OPT_PAYLOAD")!);
const results = await Promise.all(Array.from({{length: 8}}, () => persistCachedInsight(client, payload)));
if (results.some(r => r.error || !r.data?.id) || new Set(results.map(r => r.data.id)).size !== 1) {{
  throw new Error("Actual cache helper failed concurrent PostgREST readback");
}}
console.log("PASS: actual Edge cache helper converges under 8 concurrent requests");
''', env=environment, capture_output=True, text=True)
    assert runner.returncode == 0, runner.stderr
    print(runner.stdout.strip())

    for forged in [None, "forged-key"]:
        rest("workout_ai_insights", token, {**new, "cache_key": forged}, "POST", 409)
    print("PASS: legacy/plain INSERT and null/forged keys cannot bypass uniqueness")
    assert rest("workout_ai_insights", state["other_token"], workout_id="eq." + workout) == []
    assert rest("workout_ai_insights", workout_id="eq." + workout) == []
    rest("workout_ai_insights", "invalid-jwt", expected=401)
    print("PASS: other owner, anonymous and invalid JWT cannot read owner cache")

    source = (ROOT.parent / "lib/features/workout/data/datasources/remote/workout_remote_datasource.dart").read_text()
    constant = re.search(r"static const historyColumns\s*=\s*(.*?);", source, re.S).group(1)
    columns = "".join(re.findall(r"'([^']*)'", constant))
    points = [{"lat": 10 + i / 100000, "lng": 106.1} for i in range(2000)]
    variants = [None, [], "malformed", 7, {"version": 2}, {"version": 1},
                {"version": 1, "coverage": None, "audit": None},
                {"version": 1, "coverage": "bad", "audit": {}},
                {"version": 1, "audit": {}, "filtered_route": [points],
                 "reconstructed_route": [points], "lap_splits": [1] * 100}]
    pairs = []
    # Schema reload is asynchronous; wait for its actual computed-field visibility.
    for attempt in range(30):
        try:
            rest("workout_sessions", token, select=columns, id="eq." + workout)
            break
        except AssertionError:
            if attempt == 29:
                raise
            time.sleep(.1)
    if args.legacy_gps:
        rest("workout_sessions", SERVICE, {"gps_analysis": {
            "totalDistanceKm": 1.3, "validDistanceKm": .7,
            "restDurationSec": 30, "validityFlag": "verified",
        }}, "PATCH", 204, id="eq." + workout)
    for archive in variants:
        rest("workout_sessions", SERVICE, {"client_research_result_json": archive},
             "PATCH", 204, id="eq." + workout)
        full = rest("workout_sessions", token, select="*", id="eq." + workout)[0]
        compact = rest("workout_sessions", token, select=columns, id="eq." + workout)[0]
        projected = compact["client_research_result_json"]
        expected = ({k: v for k, v in archive.items()
                     if k not in ("filtered_route", "reconstructed_route", "lap_splits")}
                    if isinstance(archive, dict) else archive)
        assert projected == expected
        for key in compact:
            if key != "client_research_result_json":
                assert compact[key] == full.get(key), key
        pairs.append({"full": full, "compact": compact})
    before = len(json.dumps(pairs[-1]["full"]).encode())
    after = len(json.dumps(pairs[-1]["compact"]).encode())
    assert after < before * .6
    if args.parity_output:
        args.parity_output.write_text(json.dumps(pairs))
    print(f"PASS: real PostgREST JSON type/null/key parity (9 variants); fixture bytes {before} -> {after}")
    assert rest("workout_sessions", state["other_token"], select=columns, id="eq." + workout) == []
    print("PASS: computed projection preserves cross-owner RLS")
    if args.legacy_gps:
        assert pairs[-1]["compact"]["gps_analysis"]["validDistanceKm"] == .7
        print("PASS: optional legacy GPS audit survives explicit history projection")

    assert sql("select count(*) from pg_indexes where schemaname='public' and indexname in "
               "('idx_user_profiles_user_id','idx_user_goals_user_id','idx_user_recovery_emails_user_id');") == "0"
    assert sql("select count(*) from pg_constraint where contype='u' and conname in "
               "('user_profiles_user_id_unique','user_goals_user_id_unique','user_recovery_emails_user_id_unique');") == "3"
    print("PASS: exactly 3 redundant indexes removed, 3 owner uniqueness constraints retained")
    sql(MIGRATION.read_text())
    again = rest("workout_ai_insights", SERVICE, id="in.(" + ",".join(original_ids) + ")")
    assert {row["id"] for row in again} == original_ids
    assert [row["id"] for row in again if row["cache_key"] is not None] == [expected_winner["id"]]
    print("PASS: migration rerun preserves historical rows and canonical winner")
