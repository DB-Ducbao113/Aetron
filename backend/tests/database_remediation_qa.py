"""Exercise the real local Auth, REST and insight Edge function after trust cutover.

Run on the dedicated .aetron-e2e-db-remediation-* fixture from QA-REPRO.
Never links a project, calls a hosted service or uses real provider credentials.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import contextlib
import hashlib
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import tempfile
import time
import tomllib
import urllib.error
import urllib.parse
import urllib.request
import uuid

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("workspace", type=Path)
args = parser.parse_args()
qa = args.workspace.resolve()
if not __debug__:
    raise SystemExit("Run QA with assertions enabled")
if qa.parent != ROOT or not qa.name.startswith(".aetron-e2e-db-remediation-"):
    raise SystemExit("Requires a disposable local remediation workspace")
if (qa / "supabase/.temp/project-ref").exists():
    raise SystemExit("Linked projects are not local QA targets")
config = tomllib.loads((qa / "supabase/config.toml").read_text())
project = config["project_id"]
assert project == qa.name.lstrip(".")
api_port = config["api"]["port"]
base = f"http://127.0.0.1:{api_port}"
state = json.loads((qa / "http-baseline-fixture.json").read_text())
assert state["project"] == project and state["api"] == base
pg = "supabase_db_" + project
docker = json.loads(subprocess.check_output(["docker", "inspect", pg], text=True))[0]
assert docker["Name"] == "/" + pg
assert docker["State"]["Running"]
assert docker["NetworkSettings"]["Networks"].keys() == {f"supabase_network_{project}"}
for entries in docker["NetworkSettings"]["Ports"].values():
    for entry in entries or []:
        assert entry["HostIp"] in ("127.0.0.1", "::1")
local = json.loads(subprocess.check_output(
    ["supabase", "status", "--workdir", str(qa), "-o", "json"], text=True,
    stderr=subprocess.DEVNULL))
assert local["API_URL"] == base
anon, service = local["ANON_KEY"], local["SERVICE_ROLE_KEY"]
a, b = state["owner_a"], state["owner_b"]
wa, wb = state["workout_a"], state["workout_b"]
deno = shutil.which("deno") or str(Path.home() / ".deno/bin/deno")
class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), NoRedirect())


def sql(statement):
    return subprocess.check_output(
        ["docker", "exec", "-i", pg, "psql", "-XAtq", "-v", "ON_ERROR_STOP=1",
         "-U", "postgres", "-d", "postgres"], input=statement, text=True).strip()


def request(url, expected, token=None, body=None, method="GET", code=None, prefer=None):
    assert url.startswith(base + "/") or url.startswith("http://127.0.0.1:8000/")
    headers = {"apikey": anon, "Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    if prefer:
        headers["Prefer"] = prefer
    data = body if isinstance(body, bytes) else json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with opener.open(req, timeout=20) as response:
            status, raw, response_headers = response.status, response.read(), response.headers
    except urllib.error.HTTPError as error:
        status, raw, response_headers = error.code, error.read(), error.headers
    value = json.loads(raw) if raw else None
    assert status == expected, f"{method} {urllib.parse.urlsplit(url).path}: {status} != {expected}"
    if code:
        assert value["code"] == code, f"Expected {code}, got {value.get('code')}"
    return value, response_headers


def rest(token, expected=200, body=None, method="GET", code=None, prefer=None, **filters):
    return request(base + "/rest/v1/workout_ai_insights?" + urllib.parse.urlencode(filters),
                   expected, token, body, method, code, prefer)[0]


def login(user_id):
    user, _ = request(base + "/auth/v1/admin/users/" + user_id, 200, service)
    assert user["id"] == user_id and user["email"].endswith("@aetron.local")
    link, _ = request(base + "/auth/v1/admin/generate_link", 200, service,
                      {"type": "magiclink", "email": user["email"]}, "POST")
    session, _ = request(base + "/auth/v1/verify", 200, None,
                         {"type": "magiclink", "token_hash": link["hashed_token"]}, "POST")
    assert session["user"]["id"] == user_id
    return session["access_token"]


def payload(owner, workout, key):
    return {"user_id": owner, "workout_id": workout, "payload_hash": key,
            "source": "llm", "insight_json": {"headline": "synthetic QA"}, "confidence": .95}


# The baseline rows are retained, but no historical claim is certified.
baseline_ids = [row["id"] for row in state["baseline_rows"]]
baseline = rest(service, id="in.(" + ",".join(baseline_ids) + ")")
assert len(baseline) == len(baseline_ids)
assert all(row["cache_provenance"] == "legacy_unverified" and row["cache_key"] is None
           for row in baseline)
ta, tb = login(a), login(b)
# Expire only the two disposable synthetic fixture windows so the exact
# rate-limit test remains repeatable after a failed test run.
fixture_hashes = [hashlib.sha256(f"workout_insight_user:{uid}".encode()).hexdigest()
                  for uid in (a, b)]
sql("update public.api_rate_limits set window_started_at = now() - interval '2 hours' "
    "where scope = 'workout_insight_user' and key_hash in ('" + "','".join(fixture_hashes) + "');")
assert {row["id"] for row in rest(ta, id="in.(" + ",".join(baseline_ids) + ")")} == {
    row["id"] for row in state["baseline_rows"] if row["cache_owner"] == a and row["workout_owner"] == a}
assert {row["id"] for row in rest(tb, id="in.(" + ",".join(baseline_ids) + ")")} == {
    row["id"] for row in state["baseline_rows"] if row["cache_owner"] == b and row["workout_owner"] == b}
rest(None, 401, code="42501")
rest("invalid-jwt", 401)
print("PASS: real Auth owner history; legacy mismatched row hidden; anon denied", flush=True)

key = uuid.uuid4().hex * 2
trusted = rest(service, 201, payload(a, wa, key), "POST", prefer="return=representation")[0]
assert trusted["cache_provenance"] == "server" and trusted["cache_key"] == key
before = rest(service, id="eq." + trusted["id"])
for token, status in ((ta, 403), (tb, 403), (None, 401)):
    for owner, workout in ((a, wa), (b, wa), (b, wb)):
        forged = {**payload(owner, workout, key), "cache_provenance": "server", "cache_key": "forged"}
        rest(token, status, forged, "POST", "42501")
        rest(token, status, forged, "POST", "42501",
             "resolution=merge-duplicates", on_conflict="user_id,workout_id,cache_key")
    rest(token, status, {"insight_json": {"headline": "forged"}}, "PATCH", "42501",
         id="eq." + trusted["id"])
    rest(token, status, method="DELETE", code="42501", id="eq." + trusted["id"])
assert rest(service, id="eq." + trusted["id"]) == before
assert len(rest(service, payload_hash="eq." + key)) == 1
assert rest(tb, id="eq." + trusted["id"]) == []
for owner, workout in ((b, wa), (a, str(uuid.uuid4()))):
    rest(service, 409, payload(owner, workout, key), "POST", "23503")
rest(service, 409, {**payload(a, wa, key), "cache_key": "forged"}, "POST", "23505")
rest(service, 400, {"cache_provenance": "server"}, "PATCH", "23514",
     id="eq." + baseline_ids[0])
print("PASS: actual REST INSERT/upsert/PATCH/DELETE denial, trusted association, uniqueness and legacy promotion", flush=True)

race_key = uuid.uuid4().hex * 2


def race(i):
    row = {**payload(a, wa, race_key), "insight_json": {"headline": f"candidate-{i}"}}
    rest(service, 201, row, "POST", prefer="resolution=ignore-duplicates,return=representation",
         on_conflict="user_id,workout_id,cache_key")
    winner, = rest(service, user_id="eq." + a, workout_id="eq." + wa,
                   cache_key="eq." + race_key, cache_provenance="eq.server")
    return winner


with ThreadPoolExecutor(max_workers=8) as pool:
    winners = list(pool.map(race, range(8)))
assert all(row == winners[0] for row in winners)
print("PASS: eight real concurrent trusted writes return identical stored content", flush=True)


edge_events = []


@contextlib.contextmanager
def edge(cache_failure=False, provider=None, mock_result=None):
    # Inject a local transport error only on cache access, not on Auth/ownership/rate-limit.
    # The original handler, authorization and real database are exercised.
    with socket.socket() as probe:
        probe.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        probe.bind(("127.0.0.1", 8000))
    env = {k: v for k, v in os.environ.items() if k in ("PATH", "HOME", "TMPDIR", "DENO_DIR", "LANG")}
    env.update(SUPABASE_URL=base, SUPABASE_ANON_KEY=anon, SUPABASE_SERVICE_ROLE_KEY=service,
               AETRON_ENVIRONMENT="test")
    entry = ROOT / "supabase/functions/generate-workout-insight/index.ts"
    command = [deno, "run", "--cached-only", "--allow-env",
               f"--allow-net=127.0.0.1:8000,127.0.0.1:{api_port}"]
    if provider is not None:
        assert provider in ("gemini", "openai") and mock_result is not None
        env["GEMINI_API_KEY" if provider == "gemini" else "OPENAI_API_KEY"] = "local-mock-only"
    with tempfile.TemporaryFile() as logs:
        # Bind every test listener to loopback, including the real transport path.
        # Simulated provider responses stay in memory, never on the network.
        wrapper = """
const realFetch = globalThis.fetch;
const realServe = Deno.serve;
Deno.serve = (handler) => realServe({hostname:"127.0.0.1",port:8000}, handler);
const failCache = FAIL_CACHE;
const provider = MOCK_PROVIDER;
const mockResult = MOCK_RESULT;
globalThis.fetch = (input, init) => {
  const url = new URL(input instanceof Request ? input.url : String(input));
  if (failCache && url.pathname === "/rest/v1/workout_ai_insights") {
    return Promise.resolve(new Response(JSON.stringify({code:"42703",message:"test missing provenance"}), {
      status:400,headers:{"content-type":"application/json"}
    }));
  }
  if ((provider === "gemini" && url.hostname === "generativelanguage.googleapis.com") ||
      (provider === "openai" && url.hostname === "api.openai.com")) {
    const result = JSON.stringify(mockResult);
    const body = provider === "gemini"
      ? {candidates:[{content:{parts:[{text:result}]}}]}
      : {choices:[{message:{content:result}}]};
    return Promise.resolve(new Response(JSON.stringify(body), {
      status:200,headers:{"content-type":"application/json"}
    }));
  }
  return realFetch(input,init);
};
await import(ENTRY);
""".replace("ENTRY", json.dumps(entry.as_uri())).replace(
                "FAIL_CACHE", json.dumps(cache_failure)).replace(
                "MOCK_PROVIDER", json.dumps(provider)).replace("MOCK_RESULT", json.dumps(mock_result))
        process = subprocess.Popen(command + ["--ext=ts", "-"], stdin=subprocess.PIPE,
                                   stdout=logs, stderr=logs, text=True, env=env)
        process.stdin.write(wrapper)
        process.stdin.close()
        try:
            for _ in range(100):
                assert process.poll() is None, "Insight Edge stopped during startup"
                try:
                    with socket.create_connection(("127.0.0.1", 8000), timeout=.2):
                        break
                except OSError:
                    time.sleep(.1)
            else:
                raise AssertionError("Insight Edge startup timeout")
            yield "http://127.0.0.1:8000/"
        finally:
            process.terminate()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()
            logs.seek(0)
            for line in logs.read().decode(errors="replace").splitlines():
                if line.startswith("{"):
                    event = json.loads(line)
                    if "event" in event:
                        assert set(event) <= {"level", "event", "request_id", "timestamp",
                                              "source", "duration_ms"}
                        edge_events.append(event["event"])


# New independent test workout keeps the baseline cache row data untouched.
wid = str(uuid.uuid4())
workout = {"id": wid, "user_id": a, "activity_type": "running", "mode": "outdoor",
           "started_at": "2026-01-01T00:00:00Z", "duration_sec": 600, "distance_km": 1.2}
request(base + "/rest/v1/workout_sessions", 201, service, workout, "POST")
signals = dict(pace_fatigue_slope=.02, pace_consistency_cv=.06, rest_ratio=.02,
               gps_reliability_score=.95, baseline_pace_zscore=0, baseline_distance_zscore=0,
               goal_alignment="on_track", recent_7d_volume_km=15)
hash_data = dict(workout_id=wid, activity_type="running", distance_km=1.2, duration_sec=600,
                 language="en", signals=signals)
forged_hash = hashlib.sha256(json.dumps(hash_data, separators=(",", ":")).encode()).hexdigest()
# Explicit synthetic historical setup in this disposable DB, restoring trigger atomically.
legacy_id = str(uuid.uuid4())
sql(f"""begin;
alter table public.workout_ai_insights disable trigger set_workout_insight_cache_key;
insert into public.workout_ai_insights(id,workout_id,user_id,source,insight_json,payload_hash)
values ('{legacy_id}','{wid}','{a}','llm','{{"headline":"untrusted historical text"}}','{forged_hash}');
alter table public.workout_ai_insights enable trigger set_workout_insight_cache_key;
commit;""")
with edge() as url:
    request(url, 405)
    request(url, 401, body={"workout_id": wid}, method="POST")
    request(url, 401, "invalid-jwt", {"workout_id": wid}, "POST")
    request(url, 400, ta, b"{", "POST")
    request(url, 413, ta, b"x" * 65537, "POST")
    request(url, 400, ta, {"workout_id": "bad"}, "POST")
    request(url, 400, ta, {"workout_id": wid, "signals": {**signals, "rest_ratio": 2}}, "POST")
    request(url, 404, tb, {"workout_id": wid}, "POST")
    first, _ = request(url, 200, ta, {"workout_id": wid, "user_id": b}, "POST")
    assert first["user_id"] == a and first["workout_id"] == wid
    assert first["payload_hash"] == forged_hash and first["id"] != legacy_id
    assert first["cache_provenance"] == "server" and first["source"] == "fallback_rule"
    warm, _ = request(url, 200, ta, {"workout_id": wid}, "POST")
    assert warm == first
    assert len(rest(service, workout_id="eq." + wid, payload_hash="eq." + forged_hash)) == 2
    assert rest(service, id="eq." + legacy_id)[0]["insight_json"]["headline"] == "untrusted historical text"
print("PASS: actual Edge validation, ownership, legacy same-hash miss, trusted cold/warm", flush=True)

with edge(cache_failure=True) as url:
    fresh, _ = request(url, 200, ta, {"workout_id": wid, "language": "vi"}, "POST")
    assert fresh["source"] == "fallback_rule" and fresh["user_id"] == a
    assert "id" not in fresh and "created_at" not in fresh
    assert rest(service, workout_id="eq." + wid, payload_hash="eq." + fresh["payload_hash"]) == []
print("PASS: injected cache failure returns fresh 200 without fake persistence", flush=True)
with edge() as url:
    # Three accepted A requests above consumed quota; exercise remaining quota and 429.
    for _ in range(7):
        request(url, 200, ta, {"workout_id": wid}, "POST")
    rejected, headers = request(url, 429, ta, {"workout_id": wid}, "POST")
    assert rejected["error"] == "AI insight rate limit exceeded" and int(headers["Retry-After"]) > 0
print("PASS: actual 10/hour rate limit includes warm requests", flush=True)

# Test both existing provider adapters without external requests or actual keys.
# Distinct signals give each synthetic request a distinct cache identity.
mock = {"headline": " Mock result ", "main_insight": "Pacing observation",
        "strengths": ["<b>synthetic text</b>", "fixture"], "watchouts": ["diagnosis"],
        "next_session_suggestion": {"recommended_activity": "RUNNING",
                                    "target_duration_min": 150.2,
                                    "target_intensity": "AEROBIC", "reason": "Fixture"}}
mock_run = uuid.uuid4().hex[:8]
with edge(provider="gemini", mock_result=mock) as url:
    llm, _ = request(url, 200, tb, {"workout_id": wb,
                     "signals": {**signals, "goal_alignment": "mock_gemini_" + mock_run}}, "POST")
    assert llm["source"] == "llm" and llm["cache_provenance"] == "server"
    assert llm["insight_json"]["headline"] == "Mock result"
    assert llm["insight_json"]["next_session_suggestion"]["target_duration_min"] == 120
    # Existing validator does not blacklist the arrays; characterize, do not
    # misrepresent the current guardrail as a complete medical-content filter.
    assert llm["insight_json"]["watchouts"] == ["diagnosis"]
    assert llm["insight_json"]["strengths"][0] == "<b>synthetic text</b>"
with edge(provider="gemini", mock_result={**mock, "headline": "medical diagnosis"}) as url:
    rejected, _ = request(url, 200, tb, {"workout_id": wb,
                          "signals": {**signals, "goal_alignment": "mock_guard_" + mock_run}}, "POST")
    assert rejected["source"] == "fallback_rule" and rejected["fallback_reason"] == "medical_keyword"
with edge(provider="openai", mock_result=mock, cache_failure=True) as url:
    uncached, _ = request(url, 200, tb, {"workout_id": wb,
                          "signals": {**signals, "goal_alignment": "mock_openai_" + mock_run}}, "POST")
    assert uncached["source"] == "llm" and "id" not in uncached and "created_at" not in uncached
    assert rest(service, workout_id="eq." + wb, payload_hash="eq." + uncached["payload_hash"]) == []
assert "workout_insight_cache_failed" in edge_events and "workout_insight_generated" in edge_events
print("PASS: mock Gemini guardrail and OpenAI uncached LLM; scoped structured log fields", flush=True)
assert rest(service, id="in.(" + ",".join(baseline_ids) + ")",
            order="id.asc") == sorted(baseline, key=lambda row: row["id"])
print("PASS: original historical rows unchanged throughout runtime checks", flush=True)

