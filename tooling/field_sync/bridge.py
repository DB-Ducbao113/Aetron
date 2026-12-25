#!/usr/bin/env python3
"""Owner-authorized, append-only transfer between independent Supabase projects.

Both sides authenticate as the real user with their own access tokens. No
service_role credentials, auth tables, deletes, or remote row updates are used.
Preview is the default; --apply requires an explicit destination-host check.
"""

from __future__ import annotations

import argparse
import datetime
import ipaddress
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
import uuid
from dataclasses import dataclass
from pathlib import Path
from typing import Any


SESSION_COLUMNS = (
    "id", "user_id", "activity_type", "mode", "started_at", "ended_at",
    "duration_sec", "moving_time_sec", "distance_km", "avg_speed_kmh",
    "steps", "calories_kcal", "created_at", "lap_splits",
    "filtered_route_json", "client_research_result_json", "processing_status",
    "metrics_version",
)
SESSION_FINGERPRINT = (
    "activity_type", "mode", "started_at", "ended_at", "duration_sec",
    "moving_time_sec", "distance_km", "steps", "calories_kcal",
)
GPS_COLUMNS = (
    "workout_id", "timestamp", "latitude", "longitude", "altitude",
    "speed", "accuracy", "heading", "heading_accuracy", "speed_accuracy",
    "altitude_accuracy", "is_mocked", "device_source", "received_at",
)
STEP_COLUMNS = (
    "workout_id", "interval_start", "interval_end", "steps_count",
    "device_source",
)
RAW_TABLES = (
    ("raw_gps_points", GPS_COLUMNS, ("workout_id", "timestamp", "latitude", "longitude")),
    ("raw_step_intervals", STEP_COLUMNS, ("workout_id", "interval_start", "interval_end")),
)
FINISHED_STATUSES = {"client_finalized", "client_finished_pending_processing"}


def _check_uuid(value: str) -> str:
    parsed = uuid.UUID(value)
    if str(parsed) != value.lower():
        raise ValueError("Expected canonical UUID")
    return value


def _jwt_role(token: str) -> str:
    import base64
    parts = token.split(".")
    if len(parts) != 3:
        raise ValueError("Only a user's signed JWT is accepted as an access token")
    try:
        claims = json.loads(base64.urlsafe_b64decode(parts[1] + "=" * (-len(parts[1]) % 4)))
    except (ValueError, UnicodeError) as error:
        raise ValueError("Malformed access-token claims") from error
    return claims.get("role", "")


@dataclass(frozen=True)
class Owner:
    user_id: str
    verified_email: str


class SupabaseSide:
    def __init__(self, url: str, anon_key: str, access_token: str):
        parsed = urllib.parse.urlsplit(url)
        if parsed.scheme not in ("http", "https") or not parsed.hostname or parsed.username or parsed.password or parsed.query or parsed.fragment or parsed.path not in ("", "/"):
            raise ValueError("Supabase URL must be an origin without credentials or paths")
        if parsed.scheme == "http":
            try:
                private_ip = ipaddress.ip_address(parsed.hostname).is_private
            except ValueError:
                private_ip = parsed.hostname == 'localhost'
            if not private_ip:
                raise ValueError("Plain HTTP is permitted only for private development origins")
        if not anon_key or not access_token:
            raise ValueError("Anon key and user access token are required")
        if _jwt_role(access_token) != "authenticated":
            raise ValueError("Authenticated user JWT required; service_role and anon denied")
        self.url = url.rstrip("/")
        self.host = parsed.netloc
        self.anon_key = anon_key
        self.token = access_token

    def request(self, method: str, path: str, query: dict[str, str] | None = None, payload: Any = None) -> Any:
        url = self.url + path
        if query:
            url += "?" + urllib.parse.urlencode(query, safe="*,.:()")
        headers = {
            "apikey": self.anon_key,
            "Authorization": "Bearer " + self.token,
            "Accept": "application/json",
        }
        body = None
        if payload is not None:
            body = json.dumps(payload, separators=(",", ":"), allow_nan=False).encode()
            headers["Content-Type"] = "application/json"
            headers["Prefer"] = "return=minimal"
        req = urllib.request.Request(url, method=method, data=body, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=25) as response:
                raw = response.read()
                return json.loads(raw) if raw else None
        except urllib.error.HTTPError as error:
            # Do not expose response bodies, which may reflect user data.
            raise RuntimeError(f"{method} {path}: HTTP {error.code}") from error
        except urllib.error.URLError as error:
            raise RuntimeError(f"{method} {path}: connection unavailable") from error

    def owner(self) -> Owner:
        result = self.request("GET", "/auth/v1/user")
        user_id = _check_uuid(result["id"])
        email = result.get("email")
        if not email or not result.get("email_confirmed_at"):
            raise ValueError("Both Supabase accounts must have a verified email")
        return Owner(user_id, email.casefold().strip())

    def rows(self, table: str, columns: tuple[str, ...], filters: dict[str, str]) -> list[dict[str, Any]]:
        found: list[dict[str, Any]] = []
        page = 0
        while True:
            query = {"select": ",".join(columns), "order": "id.asc", "limit": "200", "offset": str(page * 200), **filters}
            if table in ("raw_gps_points", "raw_step_intervals"):
                query["order"] = "id.asc"
            response = self.request("GET", "/rest/v1/" + table, query=query)
            if not isinstance(response, list):
                raise ValueError(f"{table} must return a list")
            found.extend(response)
            if len(response) < 200:
                break
            page += 1
        return found

    def insert(self, table: str, rows: list[dict[str, Any]]) -> None:
        for start in range(0, len(rows), 100):
            self.request("POST", "/rest/v1/" + table, payload=rows[start:start + 100])


def _identity(row: dict[str, Any], keys: tuple[str, ...]) -> tuple[Any, ...]:
    # Archive and PostgREST timestamps can encode the same UTC instant differently.
    return tuple(_normalized_timestamp(row.get(key)) for key in keys)


def _normalized_timestamp(value: Any) -> Any:
    if not isinstance(value, str):
        return value
    try:
        return datetime.datetime.fromisoformat(value.replace('Z', '+00:00')).astimezone(datetime.timezone.utc)
    except ValueError:
        return value


def _equivalent(left: dict[str, Any], right: dict[str, Any], columns: tuple[str, ...]) -> bool:
    return all(_normalized_timestamp(left.get(key)) == _normalized_timestamp(right.get(key)) for key in columns)


def _same_original_workout(left: dict[str, Any], right: dict[str, Any]) -> bool:
    # A processed destination may contain server-corrected metrics. The
    # immutable original client claim is a stronger identity than those
    # server-mutated summary numbers, when both original claims are present.
    source_claim = left.get('client_research_result_json')
    target_claim = right.get('client_research_result_json')
    if (
        isinstance(source_claim, dict) and isinstance(target_claim, dict)
        and source_claim.get('version') == 1
        and source_claim.get('session_id') == left.get('id') == right.get('id')
        and target_claim.get('session_id') == right.get('id')
    ):
        return source_claim == target_claim
    return _equivalent(left, right, SESSION_FINGERPRINT)


class SnapshotSide:
    """Immutable local export from the owner's copied Field Isar snapshot."""

    def __init__(self, path: str):
        raw = json.loads(Path(path).read_text())
        if raw.get('format') != 'aetron_field_owner_snapshot_v1':
            raise ValueError('Unsupported local Field snapshot version')
        self._user_id = _check_uuid(raw['source_user_id'])
        self.url = 'snapshot://field-copied-device'
        self.host = 'field-copied-device'
        self._sessions: list[dict[str, Any]] = []
        self._raw: dict[str, list[dict[str, Any]]] = {t: [] for t, _, _ in RAW_TABLES}
        for item in raw['workouts']:
            session = item['session']
            if not isinstance(session, dict) or session.get('user_id') != self._user_id:
                raise ValueError('Local Field snapshot has multiple or missing owners')
            session_id = _check_uuid(session['id'])
            claim = session.get('client_research_result_json')
            if not isinstance(claim, dict) or claim.get('session_id') != session_id or claim.get('version') != 1:
                raise ValueError('Local Field original client claim mismatches the session')
            self._sessions.append(session)
            for table, columns, _ in RAW_TABLES:
                rows = item[table]
                if not isinstance(rows, list):
                    raise ValueError('Local Field raw samples must be a list')
                for row in rows:
                    if row.get('workout_id') != session_id:
                        raise ValueError('Raw sample belongs to a different workout')
                    self._raw[table].append({key: row.get(key) for key in columns})
        if len({row['id'] for row in self._sessions}) != len(self._sessions):
            raise ValueError('Duplicate local Field workout ID')
        self.is_local_snapshot = True

    def owner(self) -> Owner:
        # A local backup cannot prove the remote account email. Explicit owner
        # selection is required in addition to target login before applying.
        return Owner(self._user_id, '')

    def rows(self, table: str, columns: tuple[str, ...], filters: dict[str, str]) -> list[dict[str, Any]]:
        if table == 'workout_sessions':
            rows = self._sessions
            match = 'user_id'
        else:
            rows = self._raw[table]
            match = 'workout_id'
        return [{key: row.get(key) for key in columns} for row in rows if row.get(match) == filters[match][3:]]

    def counts(self) -> dict[str, int]:
        return {'workouts': len(self._sessions), **{table: len(rows) for table, rows in self._raw.items()}}


def _raw_plan(source: list[dict[str, Any]], dest: list[dict[str, Any]], columns: tuple[str, ...], keys: tuple[str, ...]) -> list[dict[str, Any]]:
    destination = {_identity(row, keys): row for row in dest}
    if len(destination) != len(dest):
        raise ValueError("Duplicate identity in destination raw rows")
    seen: set[tuple[Any, ...]] = set()
    missing: list[dict[str, Any]] = []
    for row in source:
        identity = _identity(row, keys)
        if None in identity or identity in seen:
            raise ValueError("Missing or duplicate source raw identity")
        seen.add(identity)
        if identity in destination:
            if not _equivalent(row, destination[identity], columns):
                raise ValueError("Existing raw sample conflicts with the source")
        else:
            missing.append({key: row.get(key) for key in columns})
    return missing


def plan_transfer(source: SupabaseSide | SnapshotSide, target: SupabaseSide, *, max_sessions: int) -> tuple[dict[str, int], list[tuple[str, list[dict[str, Any]]]]]:
    if source.url == target.url:
        raise ValueError("Source and destination must be distinct projects")
    source_owner, target_owner = source.owner(), target.owner()
    if not getattr(source, 'is_local_snapshot', False) and source_owner.verified_email != target_owner.verified_email:
        raise ValueError("Verified account emails differ between projects")
    source_rows = source.rows("workout_sessions", SESSION_COLUMNS, {"user_id": "eq." + source_owner.user_id})
    if len(source_rows) > max_sessions:
        raise ValueError("The source exceeds the configured session limit")
    existing_rows = target.rows("workout_sessions", SESSION_COLUMNS, {"user_id": "eq." + target_owner.user_id})
    existing = {row["id"]: row for row in existing_rows}
    if len(existing) != len(existing_rows):
        raise ValueError("Target returned duplicate workout IDs")
    insert_sessions: list[dict[str, Any]] = []
    raw_by_table: dict[str, list[dict[str, Any]]] = {table: [] for table, _, _ in RAW_TABLES}
    copied_raw = {table: 0 for table, _, _ in RAW_TABLES}
    skipped = 0
    for row in source_rows:
        workout_id = _check_uuid(row["id"])
        if row.get("user_id") != source_owner.user_id or row.get("processing_status") not in FINISHED_STATUSES:
            # In-progress, deleted and unknown-status sessions must not be promoted.
            raise ValueError("Source has a non-final or incorrectly owned workout")
        old = existing.get(workout_id)
        if old:
            if old.get("user_id") != target_owner.user_id or not _same_original_workout(row, old):
                raise ValueError("Workout UUID already exists with different measurements")
            skipped += 1
        else:
            item = {field: row.get(field) for field in SESSION_COLUMNS if field not in ("user_id", "processing_status", "metrics_version")}
            item["user_id"] = target_owner.user_id
            item["processing_status"] = "client_finished_pending_processing"
            item["metrics_version"] = 1
            insert_sessions.append(item)
        for table, columns, keys in RAW_TABLES:
            source_raw = source.rows(table, columns, {"workout_id": "eq." + workout_id})
            target_raw = target.rows(table, columns, {"workout_id": "eq." + workout_id}) if old else []
            missing = _raw_plan(source_raw, target_raw, columns, keys)
            raw_by_table[table].extend(missing)
            copied_raw[table] += len(missing)
    totals = {"source_workouts": len(source_rows), "new_workouts": len(insert_sessions), "existing_identical_workouts": skipped, **copied_raw}
    ordered = [("workout_sessions", insert_sessions)] + [(t, raw_by_table[t]) for t, _, _ in RAW_TABLES]
    return totals, ordered


def main() -> int:
    parser = argparse.ArgumentParser(description="Preview or apply an append-only owner-authenticated Supabase workout transfer")
    parser.add_argument("--apply", action="store_true", help="Insert only missing workouts and samples")
    parser.add_argument("--confirm-target-host", default="", help="Exact destination hostname:port required for --apply")
    parser.add_argument('--source-snapshot', default='', help='Local Field export from a copied iPhone database, instead of online source Supabase')
    parser.add_argument('--inspect-snapshot', action='store_true', help='Validate and count a local snapshot without connecting to a server')
    parser.add_argument('--confirm-source-owner', default='', help='Original Field user UUID; required for applying a copied-device snapshot')
    parser.add_argument("--max-sessions", type=int, default=1000)
    args = parser.parse_args()
    if args.max_sessions < 1 or args.max_sessions > 10000:
        parser.error("--max-sessions must be 1..10000")
    if args.inspect_snapshot:
        if args.apply or not args.source_snapshot:
            parser.error('--inspect-snapshot requires --source-snapshot and cannot be combined with --apply')
        snap = SnapshotSide(args.source_snapshot)
        print(json.dumps({'mode': 'local_inspection', 'counts': snap.counts()}, indent=2))
        return 0
    source_required = (
        "AETRON_SYNC_SOURCE_URL", "AETRON_SYNC_SOURCE_ANON_KEY", "AETRON_SYNC_SOURCE_ACCESS_TOKEN",
    )
    target_required = ('AETRON_SYNC_TARGET_URL', 'AETRON_SYNC_TARGET_ANON_KEY', 'AETRON_SYNC_TARGET_ACCESS_TOKEN')
    required = target_required if args.source_snapshot else source_required + target_required
    missing = [name for name in required if not os.environ.get(name)]
    if missing:
        parser.error("Missing environment settings: " + ", ".join(missing))
    source = SnapshotSide(args.source_snapshot) if args.source_snapshot else SupabaseSide(*(os.environ[name] for name in source_required))
    target = SupabaseSide(*(os.environ[name] for name in target_required))
    if args.apply and args.confirm_target_host != target.host:
        parser.error("--apply requires exact --confirm-target-host for the destination")
    if args.apply and args.source_snapshot and args.confirm_source_owner != source.owner().user_id:
        parser.error('--apply with a device snapshot requires the exact --confirm-source-owner UUID')
    totals, operations = plan_transfer(source, target, max_sessions=args.max_sessions)
    # Never print credentials, account identifiers, emails, GPS coordinates or raw JSON.
    print(json.dumps({"mode": "apply" if args.apply else "preview", "destination_host": target.host, "counts": totals}, indent=2))
    if not args.apply:
        return 0
    for table, rows in operations:
        if rows:
            target.insert(table, rows)
            print(f"Inserted {len(rows)} rows into {table}")
    # Validation uses a second read-only plan; a non-empty plan is an error.
    after, _ = plan_transfer(source, target, max_sessions=args.max_sessions)
    if any(after[key] for key in ("new_workouts", "raw_gps_points", "raw_step_intervals")):
        raise RuntimeError("Destination reread has an incomplete transfer")
    print("TRANSFER_VERIFIED: owner-scoped inserts acknowledged; no deletes or overwrites")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (RuntimeError, ValueError, KeyError, TypeError) as exc:
        print(f"SYNC_BLOCKED: {exc}", file=sys.stderr)
        raise SystemExit(2)
