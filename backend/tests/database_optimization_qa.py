"""Verify database optimization in a dedicated disposable localhost Supabase.

Historical migration 001 (dedicated pre-001 workspace):
  --prepare -> --apply -> --verify
Trusted remediation (same disposable fixture, ONLY after historical --verify):
  --apply-final -> --verify-final

The historical canonical-winner assertions are intentionally pre-002 only.
The final phase must never rerun migration 001 by itself (it would re-key
preserved legacy rows). Neither phase targets the shared remediation QA stack,
hosted Supabase, production, or an external AI provider.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import re
import shutil
import sys
import subprocess
import time
import tomllib
import urllib.error
import urllib.parse
import urllib.request
import uuid

if sys.flags.optimize or not __debug__:
    raise SystemExit("Refusing Python -O/-OO: optimization would remove test assertions")

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("workspace", type=Path)
parser.add_argument("--prepare", action="store_true")
parser.add_argument("--apply", action="store_true")
parser.add_argument("--verify", action="store_true")
parser.add_argument("--apply-final", action="store_true",
                    help="Apply 002 then 003 to the dedicated post-001 fixture")
parser.add_argument("--verify-final", action="store_true",
                    help="Verify 002+003, trusted service writes and original history")
parser.add_argument("--legacy-gps", action="store_true",
                    help="Exercise the optional GPS audit column from manual legacy schemas")
parser.add_argument("--parity-output", type=Path)
args = parser.parse_args()
if sum((args.prepare, args.apply, args.verify, args.apply_final, args.verify_final)) != 1:
    parser.error("Choose exactly one preparation/application/verification stage")
qa = args.workspace.resolve()
if qa.parent != ROOT or not qa.name.startswith(".aetron-e2e-db-opt-"):
    raise SystemExit("Requires a dedicated backend/.aetron-e2e-db-opt-* workspace")
config = tomllib.loads((qa / "supabase/config.toml").read_text())
if config["project_id"] != qa.name.removeprefix("."):
    raise SystemExit("Refusing a workspace whose Supabase project_id differs from its opt fixture name")
for marker in ("project-ref", "access-token"):
    if (qa / "supabase/.temp" / marker).exists():
        raise SystemExit(f"Refusing Supabase-linked context marker: {marker}")


def require(condition, reason):
    if not condition:
        raise SystemExit("Unsafe disposable database QA target: " + reason)


def inspect_target():
    """Prove actual Docker project/network/public ports before any Auth or SQL."""
    project = config["project_id"]
    network = "supabase_network_" + project
    listed = subprocess.run(
        ["docker", "ps", "--format", "{{.Names}}"],
        capture_output=True, text=True, check=True,
    ).stdout.splitlines()
    expected_prefix = "supabase_"
    matching = [name for name in listed if name.startswith(expected_prefix)
                and name.endswith("_" + project)]
    expected = {f"supabase_{service}_{project}"
                for service in ("db", "kong", "rest", "auth")}
    require(expected.issubset(set(matching)),
            "missing own database/API/Auth/REST container")
    require(all(name.startswith(expected_prefix) and name.endswith("_" + project)
                for name in matching), "unexpected project container name")
    result = subprocess.run(["docker", "inspect", *matching],
                            capture_output=True, text=True, check=True)
    containers = json.loads(result.stdout)
    configured_ports = {
        section.get("port") for section in config.values()
        if isinstance(section, dict) and isinstance(section.get("port"), int)
    }
    configured_ports.update({
        section.get("shadow_port") for section in config.values()
        if isinstance(section, dict) and isinstance(section.get("shadow_port"), int)
    })
    configured_ports.discard(None)
    published = {}
    for container in containers:
        name = container["Name"].lstrip("/")
        require(container["State"]["Running"], f"{name} is not running")
        networks = container["NetworkSettings"].get("Networks", {})
        require(network in networks and len(networks) == 1,
                f"{name} not exclusively on expected Docker network {network}")
        for bindings in container["NetworkSettings"].get("Ports", {}).values():
            for binding in bindings or []:
                ip, port = binding.get("HostIp"), binding.get("HostPort")
                require(ip in ("127.0.0.1", "::1") and str(port).isdigit(),
                        f"{name} exposes a non-loopback or invalid published port")
                mapped = int(port)
                require(mapped in configured_ports,
                        f"{name} publishes unconfigured port {mapped}")
                require(mapped not in published or published[mapped] == name,
                        f"port {mapped} published by more than one own service")
                published[mapped] = name
    require(published.get(config["api"]["port"]) == f"supabase_kong_{project}",
            "actual API port is not published exclusively by own Kong")
    require(published.get(config["db"]["port"]) == f"supabase_db_{project}",
            "actual DB port is not published exclusively by own Postgres")
    require(not (qa / "supabase/.temp/project-ref").exists(),
            "project linked during inspection")
    return network


NETWORK = inspect_target()
status = subprocess.run(["supabase", "status", "--workdir", str(qa), "-o", "json"],
                        capture_output=True, text=True, check=True)
local = json.loads(status.stdout)
BASE = local["API_URL"]
require(BASE == f"http://127.0.0.1:{config['api']['port']}",
        "Supabase API_URL does not match configured 127.0.0.1 port")
ANON, SERVICE = local["ANON_KEY"], local["SERVICE_ROLE_KEY"]
PG = "supabase_db_" + config["project_id"]
STATE = qa / "database-optimization-fixture.json"
MIGRATION = ROOT / "supabase/migrations/202612080001_database_optimization.sql"
TRUST_MIGRATION = ROOT / "supabase/migrations/202612080002_insight_cache_trust.sql"
DRIFT_MIGRATION = ROOT / "supabase/migrations/202612080003_schema_drift_remediation.sql"
FINAL_STATE = qa / "database-optimization-final-fixture.json"
LEGACY_HASH = "a" * 64


def require_idle_dispatcher():
    """No delayed cron/pg_net or Vault destination may escape this fixture."""
    require(sql("select current_setting('cron.log_run', true);") == "on",
            "cannot prove dispatcher idle: pg_cron run logging is unavailable")
    cron_count = sql("""
        select count(*) from cron.job
        where jobname = 'dispatch-workout-processing-jobs' and active;
    """)
    running_count = sql("""
        select count(*) from cron.job_run_details r
        join cron.job j using (jobid)
        where j.jobname = 'dispatch-workout-processing-jobs'
          and (r.end_time is null or coalesce(r.status, '') not in ('succeeded', 'failed'));
    """)
    vault_count = sql("select count(*) from vault.secrets;")
    queue_exists = sql("select to_regclass('net.http_request_queue') is not null;")
    queue_count = (sql("select count(*) from net.http_request_queue;")
                   if queue_exists == "t" else "0")
    require((cron_count, running_count, vault_count, queue_count) == ("0", "0", "0", "0"),
            "dispatcher scheduled or running, Vault not empty, or pending network request")


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


# Neither HTTP_PROXY/HTTPS_PROXY nor 30x redirection may escape localhost.
LOCAL_HTTP = urllib.request.build_opener(urllib.request.ProxyHandler({}), NoRedirect())


def sql(statement):
    result = subprocess.run(["docker", "exec", "-i", PG, "psql", "-XAtq",
                             "-v", "ON_ERROR_STOP=1", "-U", "postgres", "-d", "postgres"],
                            input=statement, capture_output=True, text=True, check=True)
    return result.stdout.strip()


def verify_owner_index_cleanup():
    assert sql("""
        select count(*) from pg_indexes where schemaname='public' and indexname in
          ('idx_user_profiles_user_id','idx_user_goals_user_id',
           'idx_user_recovery_emails_user_id');
    """) == "0"
    # Constraint names differ on manual-bootstrap databases; verify semantics.
    assert sql("""
        select count(distinct c.conrelid)
        from pg_catalog.pg_constraint c
        join pg_catalog.pg_attribute a on a.attrelid = c.conrelid
          and a.attname = 'user_id' and not a.attisdropped
        join pg_catalog.pg_index i on i.indexrelid = c.conindid
        where c.conrelid in ('public.user_profiles'::regclass,
          'public.user_goals'::regclass, 'public.user_recovery_emails'::regclass)
          and c.contype = 'u' and c.convalidated and not c.condeferrable
          and c.conkey = array[a.attnum]
          and i.indrelid = c.conrelid and i.indisunique and i.indisvalid and i.indisready
          and i.indimmediate
          and i.indnkeyatts = 1 and i.indkey[0] = a.attnum
          and i.indpred is null and i.indexprs is null;
    """) == "3"


require_idle_dispatcher()


def request(path, token=None, body=None, method="GET", expected=200, prefer=None):
    headers = {"apikey": ANON, "Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    if prefer:
        headers["Prefer"] = prefer
    req = urllib.request.Request(BASE + path, method=method, headers=headers,
                                 data=None if body is None else json.dumps(body).encode())
    try:
        with LOCAL_HTTP.open(req, timeout=20) as response:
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


def fresh_tokens(state):
    """Obtain real localhost Auth sessions; do not persist tokens in fixture JSON."""
    tokens = {}
    for name in ("owner", "other"):
        user = request("/auth/v1/admin/users/" + state[name], SERVICE)
        require(user.get("id") == state[name], "Auth lookup returned a different synthetic user")
        link = request("/auth/v1/admin/generate_link", SERVICE,
                       {"type": "magiclink", "email": user["email"]}, "POST")
        session = request("/auth/v1/verify",
                          body={"type": "magiclink", "token_hash": link["hashed_token"]},
                          method="POST")
        require(session.get("user", {}).get("id") == state[name],
                "Fresh Auth session identity does not match requested synthetic fixture owner")
        actual = request("/auth/v1/user", session["access_token"])
        require(actual.get("id") == state[name],
                "Authenticated current JWT belongs to a different synthetic user")
        tokens[name] = session["access_token"]
    return tokens


def assert_code(response, code):
    assert isinstance(response, dict) and response.get("code") == code, (
        f"Expected PostgREST SQLSTATE {code}, got "
        f"{response.get('code') if isinstance(response, dict) else type(response).__name__}"
    )


def run_cache_helper(owner, token, workout, hash_value, *, final,
                     legacy_hash=LEGACY_HASH):
    """Execute real cache.ts with cached Deno dependencies and loopback-only IO."""
    deno = shutil.which("deno") or str(Path.home() / ".deno/bin/deno")
    if not Path(deno).is_file():
        raise AssertionError("Local Deno binary unavailable; actual helper test NOT RUN")
    helper = (ROOT / "supabase/functions/generate-workout-insight/cache.ts").as_uri()
    environment = {key: value for key, value in os.environ.items()
                   if key in ("PATH", "HOME", "TMPDIR", "DENO_DIR", "LANG")}
    environment.update(DB_OPT_URL=BASE, DB_OPT_ANON=ANON,
                       DB_OPT_TOKEN=token, DB_OPT_SERVICE=SERVICE,
                       DB_OPT_PAYLOAD=json.dumps(payload(owner, workout, hash_value)),
                       DB_OPT_LEGACY_HASH=legacy_hash)
    # The actual helper is now a trusted-only reader. Before 002, a schema
    # error is the REQUIRED result; after 002, it must persist via service_role.
    source = f'''
import {{ createClient }} from "https://esm.sh/@supabase/supabase-js@2.105.1";
import {{ findCachedInsight, persistCachedInsight }} from "{helper}";
const url = Deno.env.get("DB_OPT_URL")!;
const owner = JSON.parse(Deno.env.get("DB_OPT_PAYLOAD")!);
const client = createClient(url, Deno.env.get("DB_OPT_ANON")!, {{
  auth: {{ persistSession: false, autoRefreshToken: false }},
  global: {{ headers: {{ Authorization: "Bearer " + Deno.env.get("DB_OPT_TOKEN") }} }}
}});
const before = await findCachedInsight(client, owner.user_id, owner.workout_id,
  Deno.env.get("DB_OPT_LEGACY_HASH")!);
if ({str(final).lower()}) {{
  if (before.error || before.data) throw new Error("Untrusted legacy cache was returned");
  const trusted = createClient(url, Deno.env.get("DB_OPT_SERVICE")!, {{
    auth: {{ persistSession: false, autoRefreshToken: false }}
  }});
  const proposals = Array.from({{ length: 8 }}, (_, i) => ({{
    ...owner, insight_json: {{ headline: "actual-helper-contender-" + i }}
  }}));
  const results = await Promise.all(proposals.map(p => persistCachedInsight(trusted, p)));
  if (results.some(r => r.error || !r.data?.id) ||
      new Set(results.map(r => r.data.id)).size !== 1 ||
      new Set(results.map(r => JSON.stringify(r.data.insight_json))).size !== 1 ||
      results.some(r => r.data.cache_provenance !== "server")) {{
    throw new Error("Actual Edge cache helper did not return one trusted first-writer result");
  }}
  const hit = await findCachedInsight(client, owner.user_id, owner.workout_id,
                                     owner.payload_hash);
  if (hit.error || hit.data?.id !== results[0].data.id)
    throw new Error("Authenticated trusted read disagrees with service helper winner");
  console.log("PASS: trusted actual Edge helper 8-way first-writer/readback and legacy miss");
}} else {{
  if (!before.error || before.data)
    throw new Error("Pre-002 helper accepted a legacy hash without provenance schema");
  console.log("PASS: pre-002 actual helper fails closed on missing provenance");
}}
'''
    runner = subprocess.run([
        deno, "run", "--cached-only",
        "--allow-env=DB_OPT_URL,DB_OPT_ANON,DB_OPT_TOKEN,DB_OPT_SERVICE,DB_OPT_PAYLOAD,DB_OPT_LEGACY_HASH",
        f"--allow-net=127.0.0.1:{config['api']['port']}", "--ext=ts", "-",
    ], input=source, env=environment, capture_output=True, text=True)
    assert runner.returncode == 0, runner.stderr
    print(runner.stdout.strip())


def verify_history_projection(owner, token, workout):
    """Keep historical 001 and final 003 projection, JSON parity and size checks identical."""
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
        expected = ({k: v for k, v in archive.items()
                     if k not in ("filtered_route", "reconstructed_route", "lap_splits")}
                    if isinstance(archive, dict) else archive)
        assert compact["client_research_result_json"] == expected
        for key in compact:
            if key != "client_research_result_json":
                assert compact[key] == full.get(key), key
        pairs.append({"full": full, "compact": compact})
    before = len(json.dumps(pairs[-1]["full"]).encode())
    after = len(json.dumps(pairs[-1]["compact"]).encode())
    assert after < before * .6, f"Projected payload was not compact: {before} -> {after}"
    if args.parity_output:
        args.parity_output.write_text(json.dumps(pairs))
    print(f"PASS: nine real PostgREST JSON type/null/key parity variants; fixture {before} -> {after} bytes")
    if args.legacy_gps:
        assert pairs[-1]["compact"]["gps_analysis"]["validDistanceKm"] == .7
        print("PASS: optional legacy GPS audit retained in explicit history projection")
    return columns


if args.prepare:
    assert sql("select count(*) from information_schema.columns where table_schema='public' "
               "and table_name='workout_ai_insights' and column_name='cache_key';") == "0", \
        "Preparation requires the pre-optimization migration chain"
    owner, _ = signup()
    other, _ = signup()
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
    legacy = payload(owner, workout, LEGACY_HASH)
    original = rest("workout_ai_insights", SERVICE, [legacy, legacy, legacy],
                    "POST", 201, "return=representation")
    assert len(original) == 3
    STATE.write_text(json.dumps({"owner": owner, "other": other, "workout": workout,
                                 "original": original}))
    STATE.chmod(0o600)
    print("RED reproduced: 3 stored rows for one identical cache request; expected 1 canonical row")

if args.apply:
    assert not FINAL_STATE.exists(), "Historical migration 001 cannot rerun after final cutover"
    assert sql("select count(*) from information_schema.columns where table_schema='public' "
               "and table_name='workout_ai_insights' and column_name='cache_provenance';") == "0", (
                   "Never reapply historical 001 after migration 002"
               )
    if args.legacy_gps:
        sql("alter table public.workout_sessions add column if not exists gps_analysis jsonb;")
    sql(MIGRATION.read_text())
    print("PASS: additive migration applied to dedicated disposable database")

if args.verify:
    assert not FINAL_STATE.exists(), "Historical verification must precede final cutover"
    assert sql("select count(*) from information_schema.columns where table_schema='public' "
               "and table_name='workout_ai_insights' and column_name='cache_provenance';") == "0", (
                   "Historical 001 expected before provenance migration 002"
               )
    state = json.loads(STATE.read_text())
    tokens = fresh_tokens(state)
    owner, token, workout = state["owner"], tokens["owner"], state["workout"]
    original_ids = {row["id"] for row in state["original"]}
    rows = rest("workout_ai_insights", SERVICE, user_id="eq." + owner,
                workout_id="eq." + workout, payload_hash="eq." + LEGACY_HASH)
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

    # The Edge helper is trusted-only now; at the historical 001 stage its
    # correct behavior is a missing-provenance error, never a legacy hash hit.
    # Its concurrent first-writer path runs AFTER the 002 trust migration.
    run_cache_helper(owner, token, workout, uuid.uuid4().hex * 2, final=False)

    for forged in [None, "forged-key"]:
        rest("workout_ai_insights", token, {**new, "cache_key": forged}, "POST", 409)
    print("PASS: legacy/plain INSERT and null/forged keys cannot bypass uniqueness")
    assert rest("workout_ai_insights", tokens["other"], workout_id="eq." + workout) == []
    assert rest("workout_ai_insights", workout_id="eq." + workout) == []
    rest("workout_ai_insights", "invalid-jwt", expected=401)
    print("PASS: other owner, anonymous and invalid JWT cannot read owner cache")

    columns = verify_history_projection(owner, token, workout)
    assert rest("workout_sessions", tokens["other"], select=columns, id="eq." + workout) == []
    print("PASS: computed projection preserves cross-owner RLS")

    verify_owner_index_cleanup()
    print("PASS: exactly 3 redundant indexes removed, 3 owner uniqueness constraints retained")
    sql(MIGRATION.read_text())
    again = rest("workout_ai_insights", SERVICE, id="in.(" + ",".join(original_ids) + ")")
    assert {row["id"] for row in again} == original_ids
    assert [row["id"] for row in again if row["cache_key"] is not None] == [expected_winner["id"]]
    print("PASS: migration rerun preserves historical rows and canonical winner")
    state.pop("token", None)
    state.pop("other_token", None)
    state["stage001_verified"] = True
    STATE.write_text(json.dumps(state))
    STATE.chmod(0o600)


if args.apply_final:
    # This is an opt-prefixed disposable workspace with verified migration 001.
    # Do not ever apply the old ranking migration alone after this trust cutover.
    for migration in (TRUST_MIGRATION, DRIFT_MIGRATION):
        if not migration.is_file():
            raise SystemExit(f"Final migration not present; no changes made: {migration.name}")
    state = json.loads(STATE.read_text())
    assert state.get("stage001_verified") is True, (
        "Run --prepare, --apply, --verify for migration 001 before --apply-final"
    )
    assert not FINAL_STATE.exists(), "Final fixture already prepared; inspect rather than reseed"
    assert sql("select count(*) from information_schema.columns where table_schema='public' "
               "and table_name='workout_ai_insights' and column_name='cache_provenance';") == "0", (
                   "Migration 002 already applied or pre-final database is not isolated"
               )
    owner, other, workout = state["owner"], state["other"], state["workout"]
    original_ids = {row["id"] for row in state["original"]}
    original_rows = rest("workout_ai_insights", SERVICE,
                         id="in.(" + ",".join(sorted(original_ids)) + ")")
    assert len(original_rows) == 3
    assert {row["id"] for row in original_rows} == original_ids
    assert len([row for row in original_rows if row["cache_key"] is not None]) == 1, (
        "Historical 001 winner must exist before 002 clears every legacy key"
    )
    preexisting = rest("workout_ai_insights", SERVICE)
    assert all(row["user_id"] == owner and row["workout_id"] == workout
               for row in preexisting), (
                   "Refusing final fixture: unexpected non-synthetic cache owners/workouts"
               )
    other_workout = str(uuid.uuid4())
    rest("workout_sessions", SERVICE, {
        "id": other_workout, "user_id": other, "activity_type": "walking",
        "mode": "outdoor", "started_at": "2026-01-02T00:00:00Z",
        "processing_status": "client_recording", "metrics_version": 2,
    }, "POST", 201, "return=representation")
    # These are deliberate pre-transition forged fixtures, never post-fix client
    # writes. Separate FK validity did not bind the owner/workout pair.
    forged_own = {**payload(owner, workout, uuid.uuid4().hex * 2), "source": "llm"}
    mismatched = {**payload(other, workout, uuid.uuid4().hex * 2), "source": "llm"}
    inserted = rest("workout_ai_insights", SERVICE, [forged_own, mismatched],
                    "POST", 201, "return=representation")
    assert len(inserted) == 2 and inserted[0]["cache_key"] is not None
    assert inserted[1]["user_id"] == other and inserted[1]["workout_id"] == workout
    before = rest("workout_ai_insights", SERVICE, order="id.asc")
    assert len(before) >= len(state["original"]) + 2
    assert all(row["user_id"] in (owner, other) and row["workout_id"] == workout
               for row in before), "Unexpected cache record before final cutover"
    # The final fixture stores synthetic row snapshots, never JWTs or API keys.
    FINAL_STATE.write_text(json.dumps({
        "owner": owner, "other": other, "workout": workout,
        "other_workout": other_workout, "legacy_rows": before,
        "mismatch_id": inserted[1]["id"], "forged_id": inserted[0]["id"],
        "original_ids": sorted(original_ids), "migrations_applied": False,
    }))
    FINAL_STATE.chmod(0o600)
    sql(TRUST_MIGRATION.read_text())
    sql(DRIFT_MIGRATION.read_text())
    saved = json.loads(FINAL_STATE.read_text())
    saved["migrations_applied"] = True
    FINAL_STATE.write_text(json.dumps(saved))
    FINAL_STATE.chmod(0o600)
    print("PASS: staged 002 then 003 on dedicated opt fixture; originals were snapshotted")


if args.verify_final:
    assert TRUST_MIGRATION.is_file() and DRIFT_MIGRATION.is_file(), (
        "Cannot verify final cutover until both forward migration files exist"
    )
    stage = json.loads(FINAL_STATE.read_text())
    assert stage["migrations_applied"] is True, (
        "002+003 did not both complete successfully; do not test a partial cutover"
    )
    tokens = fresh_tokens(stage)
    owner, other, workout = stage["owner"], stage["other"], stage["workout"]
    for attempt in range(30):
        try:
            metadata = rest("workout_ai_insights", SERVICE,
                            select="id,cache_key,cache_provenance", limit="1")
            assert isinstance(metadata, list)
            break
        except AssertionError:
            if attempt == 29:
                raise
            time.sleep(.1)
    assert sql("select count(*) from information_schema.columns where table_schema='public' "
               "and table_name='workout_ai_insights' and column_name='cache_provenance';") == "1"

    before_by_id = {row["id"]: row for row in stage["legacy_rows"]}
    legacy = rest("workout_ai_insights", SERVICE,
                  id="in.(" + ",".join(sorted(before_by_id)) + ")")
    assert len(legacy) == len(before_by_id), "Migration deleted historical cache rows"
    for row in legacy:
        original = before_by_id[row["id"]]
        assert row["cache_key"] is None and row["cache_provenance"] == "legacy_unverified", (
            f"Pre-transition row {row['id']} was promoted or re-keyed"
        )
        for column, value in original.items():
            if column != "cache_key":
                assert row[column] == value, f"Changed historical {column}: {row['id']}"
    assert set(stage["original_ids"]).issubset(before_by_id)
    assert stage["mismatch_id"] in before_by_id and stage["forged_id"] in before_by_id
    print(f"PASS: all {len(legacy)} original rows preserved including 001 canonical winner, "
          "duplicates, forged and mismatched legacy; NULL keys and untrusted provenance")

    def scoped_rows(user_id, session_id, cache_hash, *, provenance="server", token=SERVICE):
        return rest("workout_ai_insights", token, user_id="eq." + user_id,
                    workout_id="eq." + session_id, cache_key="eq." + cache_hash,
                    cache_provenance="eq." + provenance)

    # A re-run can observe the legitimate trusted row produced by a previous
    # --verify-final. Never infer any legacy row itself became trusted.
    previously_trusted = scoped_rows(owner, workout, LEGACY_HASH)
    assert len(previously_trusted) <= 1
    assert not previously_trusted or previously_trusted[0]["id"] not in before_by_id
    assert rest("workout_ai_insights", tokens["other"], id="eq." + stage["mismatch_id"]) == []
    assert rest("workout_ai_insights", tokens["owner"], id="eq." + stage["mismatch_id"]) == []
    own_history = rest("workout_ai_insights", tokens["owner"], user_id="eq." + owner)
    expected_own_legacy = {r["id"] for r in legacy
                           if r["user_id"] == owner and r["workout_id"] == workout}
    assert expected_own_legacy.issubset({r["id"] for r in own_history}), (
        "Owner lost preserved legacy read access"
    )
    print("PASS: legacy history remains owner-readable but cannot be an endpoint trusted hit")

    # The ordinary app credential is not a cache-writer credential. Exercise
    # HTTP error codes and actual row preservation separately.
    denied = [
        (tokens["owner"], {**payload(owner, workout, uuid.uuid4().hex * 2),
                           "cache_provenance": "server", "cache_key": "forged"}, "POST", 403, {}),
        (tokens["other"], payload(other, workout, uuid.uuid4().hex * 2), "POST", 403, {}),
        (None, payload(owner, workout, uuid.uuid4().hex * 2), "POST", 401, {}),
        (tokens["owner"], payload(owner, workout, uuid.uuid4().hex * 2), "POST", 403,
         {"prefer": "resolution=ignore-duplicates,return=representation",
          "on_conflict": "user_id,workout_id,cache_key"}),
    ]
    for user_token, body, method, http, options in denied:
        options = dict(options)
        prefer = options.pop("prefer", None)
        error = rest("workout_ai_insights", user_token, body, method, http, prefer, **options)
        assert_code(error, "42501")
    for method, body in (("PATCH", {"insight_json": {"headline": "forged"}}),
                         ("DELETE", None)):
        error = rest("workout_ai_insights", tokens["owner"], body, method,
                     403, id="eq." + stage["original_ids"][0])
        assert_code(error, "42501")
    for actor in ("anon", "authenticated"):
        for privilege in ("INSERT", "UPDATE", "DELETE", "TRUNCATE", "REFERENCES", "TRIGGER"):
            assert sql("select has_table_privilege(" +
                       f"'{actor}','public.workout_ai_insights','{privilege}');") == "f", (
                           f"Ordinary {actor} retained {privilege}"
                       )
        for privilege in ("INSERT", "UPDATE", "REFERENCES"):
            assert sql("select has_any_column_privilege(" +
                       f"'{actor}','public.workout_ai_insights','{privilege}');") == "f"
        # RLS cannot restrict TRUNCATE. Prove actual SQL denial on the isolated
        # synthetic rows using a rollback-only transaction, not just a catalog
        # ACL assertion.
        sql(f"""
            begin;
            set local role {actor};
            do $plpgsql$
            begin
              begin
                execute 'truncate public.workout_ai_insights';
                raise exception 'Ordinary {actor} TRUNCATE unexpectedly permitted';
              exception when insufficient_privilege then null;
              end;
            end
            $plpgsql$;
            rollback;
        """)
    assert sql("select has_table_privilege('authenticated',"
               "'public.workout_ai_insights','SELECT');") == "t"
    assert sql("select has_table_privilege('anon',"
               "'public.workout_ai_insights','SELECT');") == "f"
    assert_code(rest("workout_ai_insights", expected=401), "42501")
    rest("workout_ai_insights", "invalid-jwt", expected=401)
    print("PASS: ordinary real Auth/anon DML and upsert blocked; "
          "TRUNCATE/REFERENCES/TRIGGER and column privileges denied")

    # The trusted writer independently verifies the parent owner even when
    # the service role bypasses RLS.
    for bad_owner, bad_workout in ((other, workout), (owner, str(uuid.uuid4()))):
        error = rest("workout_ai_insights", SERVICE,
                     payload(bad_owner, bad_workout, uuid.uuid4().hex * 2),
                     "POST", 409, "return=representation")
        assert_code(error, "23503")
    for row_id, marker in ((stage["original_ids"][0], "server"),):
        error = rest("workout_ai_insights", SERVICE,
                     {"cache_provenance": marker}, "PATCH", 400, id="eq." + row_id)
        assert_code(error, "23514")
    print("PASS: privileged owner mismatch/missing-parent 23503 and legacy promotion 23514")

    # Use the isolated historical forged hash, rather than the first legacy
    # sample's hash: a previous verification may already have produced a
    # legitimate new server row under LEGACY_HASH.
    forged_hash = before_by_id[stage["forged_id"]]["payload_hash"]
    assert scoped_rows(owner, workout, forged_hash) == []
    run_cache_helper(owner, tokens["owner"], workout, uuid.uuid4().hex * 2,
                     final=True, legacy_hash=forged_hash)

    # The legacy hash is not a unique-key conflict. An actual trusted result
    # under the same identity must create a different, server-stamped row.
    trusted_legacy = previously_trusted or rest(
        "workout_ai_insights", SERVICE, payload(owner, workout, LEGACY_HASH),
        "POST", 201, "return=representation",
    )
    assert len(trusted_legacy) == 1
    assert trusted_legacy[0]["id"] not in before_by_id
    assert trusted_legacy[0]["cache_key"] == LEGACY_HASH
    assert trusted_legacy[0]["cache_provenance"] == "server"
    assert scoped_rows(owner, workout, LEGACY_HASH)[0]["id"] == trusted_legacy[0]["id"]
    duplicate = rest("workout_ai_insights", SERVICE,
                     payload(owner, workout, LEGACY_HASH),
                     "POST", 409)
    assert_code(duplicate, "23505")
    print("PASS: trusted result for former historical hash gets a new ID and wins cleanly")

    b_hash = uuid.uuid4().hex * 2
    b_row = rest("workout_ai_insights", SERVICE,
                 payload(other, stage["other_workout"], b_hash),
                 "POST", 201, "return=representation")
    assert len(b_row) == 1 and b_row[0]["cache_provenance"] == "server"
    assert rest("workout_ai_insights", tokens["other"], id="eq." + b_row[0]["id"])
    assert rest("workout_ai_insights", tokens["owner"], id="eq." + b_row[0]["id"]) == []

    race_hash = uuid.uuid4().hex * 2
    proposals = [{**payload(owner, workout, race_hash),
                  "insight_json": {"headline": f"contender-{i}"},
                  "cache_key": "forged", "cache_provenance": "legacy_unverified"}
                 for i in range(8)]

    def concurrent_trusted_insert(entry):
        inserted = rest("workout_ai_insights", SERVICE, entry, "POST", 201,
                        "resolution=ignore-duplicates,return=representation",
                        on_conflict="user_id,workout_id,cache_key")
        assert len(inserted) <= 1
        winner = scoped_rows(owner, workout, race_hash)
        assert len(winner) == 1 and winner[0]["cache_key"] == race_hash
        assert winner[0]["cache_provenance"] == "server"
        return winner[0]["id"], winner[0]["insight_json"]

    with ThreadPoolExecutor(max_workers=8) as pool:
        results = list(pool.map(concurrent_trusted_insert, proposals))
    ids = {result[0] for result in results}
    content = {json.dumps(result[1], sort_keys=True) for result in results}
    assert len(ids) == len(content) == 1
    old_content = next(iter(content))
    replay = rest("workout_ai_insights", SERVICE,
                  {**payload(owner, workout, race_hash),
                   "insight_json": {"headline": "must not replace"}},
                  "POST", 201, "resolution=ignore-duplicates,return=representation",
                  on_conflict="user_id,workout_id,cache_key")
    assert len(replay) <= 1 and json.dumps(
        scoped_rows(owner, workout, race_hash)[0]["insight_json"], sort_keys=True
    ) == old_content
    print("PASS: 8 trusted PostgREST contenders converge on one immutable winner")

    columns = verify_history_projection(owner, tokens["owner"], workout)
    assert rest("workout_sessions", tokens["other"], select=columns, id="eq." + workout) == []
    print("PASS: final 003 projection parity/size and unchanged cross-owner history RLS")

    # Check the previous original set has not changed during the tested writes
    # or 003 compatibility/projection changes. Count new canonical rows by
    # independent server-selected provenance instead of trusting client payloads.
    final_legacy = rest("workout_ai_insights", SERVICE,
                        id="in.(" + ",".join(sorted(before_by_id)) + ")")
    assert len(final_legacy) == len(before_by_id)
    for row in final_legacy:
        original = before_by_id[row["id"]]
        assert row["cache_provenance"] == "legacy_unverified" and row["cache_key"] is None
        assert all(row[k] == v for k, v in original.items() if k != "cache_key")
    assert len(scoped_rows(owner, workout, race_hash)) == 1
    assert len(scoped_rows(other, stage["other_workout"], b_hash)) == 1
    verify_owner_index_cleanup()
    print("PASS: no historical mutations, exactly three redundant owner indexes removed, "
          "three uniqueness constraints retained")

    # 003 restores five original nullable, nonnegative metric checks on drifted
    # databases. Exercise the actual constraints with valid zero and invalid
    # negative writes in rollback-only transactions; do not impose a new
    # non-null or finite-value policy.
    for field in ("duration_sec", "distance_km", "avg_speed_kmh",
                  "steps", "calories_kcal"):
        constraint_name = f"workout_sessions_{field}_check"
        sql(f"""
            begin;
            do $plpgsql$
            declare
              updated_rows integer;
              violated_constraint text;
            begin
              update public.workout_sessions set {field} = 0
                where id = '{stage["other_workout"]}';
              get diagnostics updated_rows = row_count;
              if updated_rows <> 1 then
                raise exception 'Expected one existing synthetic workout for {field}, got %',
                  updated_rows;
              end if;
            end
            $plpgsql$;
            do $plpgsql$
            declare
              violated_constraint text;
            begin
              begin
                update public.workout_sessions set {field} = -1
                  where id = '{stage["other_workout"]}';
                raise exception 'Missing nonnegative {field} check';
              exception when check_violation then
                get stacked diagnostics violated_constraint = constraint_name;
                if violated_constraint is distinct from '{constraint_name}' then
                  raise exception 'Unexpected negative metric constraint: %',
                    violated_constraint;
                end if;
              end;
            end
            $plpgsql$;
            rollback;
        """)
    print("PASS: final 003 five nonnegative metric guards reject -1 and accept zero "
          "without modifying stored sessions")
