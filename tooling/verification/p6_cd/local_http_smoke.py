"""Minimal PostgREST/PostgreSQL smoke test inside a private Docker network namespace."""
import argparse
import base64
import hashlib
import hmac
import json
import subprocess
import time

from sql_replay import OWNER, OTHER, invoke

WORKOUT = "00000000-0000-4000-8000-000000000094"
OBSERVATION = "70000000-0000-4000-8000-000000000094"


def segment(blob):
    return base64.urlsafe_b64encode(blob).decode().rstrip("=")


def token(role, actor):
    header = segment(b'{"alg":"HS256","typ":"JWT"}')
    claim = segment(json.dumps({
        "role": role, "sub": actor, "exp": int(time.time()) + 300,
    }).encode())
    origin = f"{header}.{claim}"
    key = b"cd-review-synthetic-jwt-local-only-20261201"
    signature = hmac.new(key, origin.encode(), hashlib.sha256).digest()
    return f"{origin}.{segment(signature)}"


def call(container, method, body, jwt):
    stdout = subprocess.check_output(
        ["docker", "exec", "-i", container, "curl", "-sS", "--max-time", "10",
         "-H", f"Authorization: Bearer {jwt}", "-H", "Content-Type: application/json",
         "-w", "\n%{http_code}", "--data-binary", "@-",
         f"http://127.0.0.1:3099/rpc/{method}"],
        input=json.dumps(body), encoding="utf-8",
    )
    payload, status = stdout.rsplit("\n", 1)
    return int(status), json.loads(payload)


def exercise(container):
    invoke(container, f"insert into public.workout_sessions values ('{WORKOUT}', '{OWNER}');")
    upload = {
        "workout": WORKOUT, "observation_id": OBSERVATION,
        "capture_wire": "2026-01-01T00:00:00.123456Z",
        "receipt_wire": "2026-01-01T00:00:00.123457Z",
        "lat": 0.00002, "lon": 0, "height": None, "ground_speed": None,
        "horizontal_accuracy": 2.0, "course": None, "source_tag": "synthetic",
        "clock": "utc_wall_paired", "admission_state": "ordinary", "is_recovery": False,
    }
    owner = token("authenticated", OWNER)
    other = token("authenticated", OTHER)
    reader = token("service_role", OWNER)
    status, ack = call(container, "p6_review_upload_observation", upload, owner)
    assert status == 200, (status, ack)
    assert ack["capture_us"] == "1767225600123456" and ack["event_id"] == OBSERVATION
    assert call(container, "p6_review_upload_observation", upload, owner) == (200, ack)
    status, denied = call(container, "p6_review_upload_observation", upload, other)
    assert status == 403 and denied["code"] == "42501"
    member = {"event_id": OBSERVATION, "raw_id": ack["raw_id"]}
    assert call(container, "p6_review_seal_observations", {
        "workout": WORKOUT, "expected_members": [member],
    }, owner) == (200, True)
    status, snapshot = call(container, "p6_review_read_custody", {"workout": WORKOUT}, reader)
    assert status == 200, (status, snapshot)
    assert snapshot["sealed"] and snapshot["owner_id"] == OWNER
    assert len(snapshot["archive"]) == len(snapshot["observations"]) == 1
    status, _ = call(container, "p6_review_read_custody", {"workout": WORKOUT}, owner)
    assert status in (403, 404)
    print("HTTP PASS: JWT owner upload, exact retry and seal, foreign-owner rejection, service-only readback")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("container")
    exercise(parser.parse_args().container)
