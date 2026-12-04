"""Exercise the actual Deno finalize HTTP handler against isolated PostgREST."""

import argparse
from contextlib import contextmanager
import hmac
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import secrets
import socket
import struct
import subprocess
from tempfile import NamedTemporaryFile
from threading import Thread
from time import sleep, time
from urllib.error import URLError
from urllib.request import Request, urlopen
from uuid import uuid4

from raw_gps_transport_replay import (
    TRACKS, database,
    CONTAINER, GPS_KEY, ISAR_ARCHIVE_SHA256, ROOT, STEP_KEY, archived_rows,
    create_owner, digest, require, rest, run, token, upload,
)

SOURCE = ROOT / "backend/supabase/functions/deterministic-finalize-worker/index.ts"


class LoopbackRelay(BaseHTTPRequestHandler):
    """Pass HTTP through the Docker exec boundary without publishing PG ports."""

    def forward(self):
        prefix = "/rest/v1/"
        if not self.path.startswith(prefix):
            self.send_error(404)
            return
        data = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        command = ["docker", "exec", "-i", CONTAINER, "curl", "-sS", "--max-time", "10",
                   "-w", "\n%{http_code}", "-X", self.command]
        for name in ("Authorization", "Accept", "Content-Type", "Content-Profile", "Prefer", "Range"):
            if value := self.headers.get(name):
                command.extend(["-H", f"{name}: {value}"])
        if data:
            command.extend(["--data-binary", "@-"])
        command.append("http://127.0.0.1:3000/" + self.path.removeprefix(prefix))
        result = subprocess.run(command, input=data, capture_output=True, timeout=15, check=True)
        response, status = result.stdout.rsplit(b"\n", 1)
        self.send_response(int(status))
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(response)))
        self.end_headers()
        self.wfile.write(response)

    do_GET = do_POST = do_PATCH = do_DELETE = forward

    def log_message(self, *_args):
        pass


@contextmanager
def serve_worker(service, dispatch_secret):
    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        port = listener.getsockname()[1]
    with ThreadingHTTPServer(("127.0.0.1", 0), LoopbackRelay) as relay:
        sender = Thread(target=relay.serve_forever, daemon=True)
        sender.start()
        gateway_port = relay.server_port
        env = {**os.environ, "SUPABASE_URL": f"http://127.0.0.1:{gateway_port}",
               "SUPABASE_SERVICE_ROLE_KEY": service, "AETRON_WORKER_DISPATCH_SECRET": dispatch_secret}
        with NamedTemporaryFile(dir=SOURCE.parent, suffix="_host_probe.ts", mode="w", encoding="utf-8") as probe:
            source = SOURCE.read_text()
            listener_call = "Deno.serve(handleRequest);"
            require(source.count(listener_call) == 1, "Worker listen seam changed")
            probe.write(source.replace(listener_call, f'Deno.serve({{hostname: "127.0.0.1", port: {port}}}, handleRequest);'))
            probe.flush()
            args = ["deno", "run", "--cached-only", f"--allow-net=127.0.0.1:{port},127.0.0.1:{gateway_port}",
                    "--allow-env=SUPABASE_URL,SUPABASE_SERVICE_ROLE_KEY,AETRON_SERVICE_ROLE_KEY,AETRON_WORKER_DISPATCH_SECRET",
                    probe.name]
            with subprocess.Popen(args, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as worker:
                try:
                    url = f"http://127.0.0.1:{port}"
                    for _ in range(40):
                        if worker.poll() is not None:
                            raise RuntimeError(worker.stdout.read().decode())
                        try:
                            with urlopen(Request(url, method="POST", data=b"{}"), timeout=1):
                                raise AssertionError("Unsigned request was accepted")
                        except URLError as error:
                            if getattr(error, "code", None) == 401:
                                break
                        sleep(0.1)
                    else:
                        raise TimeoutError("Deno listener did not return 401 to the unsigned probe")
                    yield url
                finally:
                    worker.terminate()
                    worker.wait(timeout=5)
                    relay.shutdown()
                    sender.join(timeout=5)


def invoke(url, job, secret):
    timestamp = str(int(time()))
    keys = ("job_id", "workout_id", "dispatch_nonce")
    message = "\n".join(("deterministic-finalize-worker", *(job[k] for k in keys), timestamp))
    signature = hmac.digest(secret.encode(), message.encode(), "sha256").hex()
    request = Request(url, data=json.dumps(job).encode(), headers={"Content-Type": "application/json",
                      "X-Aetron-Worker-Timestamp": timestamp, "X-Aetron-Worker-Signature": signature})
    with urlopen(request, timeout=20) as response:
        return json.load(response)


def main(archive, track):
    mode = run(["docker", "inspect", "--format", "{{.HostConfig.NetworkMode}}", CONTAINER]).strip()
    require(mode == "none", "Refusing use of a non-isolated database")
    client = archive / "post-client.jsonl"
    require(digest(client) == ISAR_ARCHIVE_SHA256, "Archived native Isar input differs")
    archived = archived_rows(client)[track]["worker_input"]
    rest_secret = os.environ["AETRON_LOCAL_REST_JWT_SECRET"].encode()
    dispatch_secret = secrets.token_hex(32)
    uid, owner_id = str(uuid4()), str(uuid4())
    create_owner(owner_id)
    owner = token(rest_secret, "authenticated", owner_id)
    service = token(rest_secret, "service_role", owner_id)
    session = {**archived["workout"], "id": uid, "user_id": owner_id}
    claim = {**session["client_research_result_json"], "session_id": uid}
    session["client_research_result_json"] = claim
    rest("POST", "workout_sessions", owner, body=session, expected=201)
    job, = rest("POST", "workout_processing_jobs", owner, expected=201, prefer="return=representation",
                body={"workout_id": uid, "job_type": "deterministic_finalize"})
    job_path = f"workout_processing_jobs?id=eq.{job['id']}"

    def prepare_dispatch():
        nonce = str(uuid4())
        rest("PATCH", job_path, service, body={"dispatch_nonce": nonce}, expected=204)
        return {"workout_id": uid, "job_id": job["id"], "dispatch_nonce": nonce}

    gps = archived["rawGpsPoints"]
    require(gps[0] == gps[1], "Expected an identical first observation")
    upload("raw_gps_points", GPS_KEY, uid, gps[:2], owner)
    with serve_worker(service, dispatch_secret) as url:
        first = prepare_dispatch()
        require(invoke(url, first, dispatch_secret) == {"status": "deferred", "reason": "awaiting_raw_gps_upload"},
                "Incomplete raw evidence did not defer")
        pending, = rest("GET", job_path, service)
        require(pending["status"] == "queued" and pending["attempt_count"] == 1 and pending["dispatch_nonce"] is None,
                "Deferral left incorrect queue state")
        upload("raw_gps_points", GPS_KEY, uid, gps, owner)
        upload("raw_step_intervals", STEP_KEY, uid, archived["rawStepIntervals"], owner)
        second = prepare_dispatch()
        response = invoke(url, second, dispatch_secret)
        require(response["status"] == "completed" and response["job_id"] == job["id"], "Worker did not complete")
        require(invoke(url, second, dispatch_secret) == {"status": "noop", "reason": "job_not_found"},
                "Retry changed completed state")

    final, = rest("GET", f"workout_sessions?id=eq.{uid}", service)
    state, = rest("GET", f"v_workout_processing_status?workout_id=eq.{uid}", service)
    saved_float8 = database(
        f"select encode(float8send(distance_km),'hex') from workout_sessions where id='{uid}'"
    )
    audit = final["route_match_metrics_json"]["client_scientific_reconciliation"]
    require(state["deterministic_job_status"] == "completed" and state["deterministic_attempt_count"] == 2
            and state["metrics_version"] == 2 and state["processing_status"] == "client_finalized"
            and state["deterministic_finished_at"] is not None and state["deterministic_error_message"] is None
            and state["latest_log_event_type"] == "deterministic_finalize_completed"
            and state["raw_gps_point_count"] == len(gps) - 1
            and state["raw_step_interval_count"] == len(archived["rawStepIntervals"])
            and final["client_research_result_json"] == claim
            and saved_float8 == struct.pack("!d", claim["distance_km"]).hex()
            and audit["reason"] == "client_recording_distance_preserved" and audit["exact_replay"] is False
            and final["route_match_metrics_json"]["workout_validity_status"] == "unverified",
            "Missing persisted custody or exact stored float8")
    print(json.dumps({"track": track, "unsigned_status": 401, "first_attempt": "awaiting_raw_gps_upload",
                      "second_attempt": "completed", "signed_duplicate": "job_not_found",
                      "attempt_count": state["deterministic_attempt_count"], "metrics_version": state["metrics_version"],
                      "raw_gps_count": state["raw_gps_point_count"], "raw_step_count": state["raw_step_interval_count"],
                      "rest_readback_km": final["distance_km"], "canonical_float8_hex": saved_float8, "client_km": claim["distance_km"],
                      "reconciliation": audit["reason"], "exact_replay": audit["exact_replay"],
                      "validity": final["route_match_metrics_json"]["workout_validity_status"],
                      "completion_log": state["latest_log_event_type"]}, sort_keys=True))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--track", choices=TRACKS, default="0_9")
    args = parser.parse_args()
    main(args.archive, args.track)
