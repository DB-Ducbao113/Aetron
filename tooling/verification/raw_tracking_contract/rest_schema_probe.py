"""Read-only check of the actual authenticated PostgREST schema cache.

Never prints tokens or data. No real workout identifiers, uploads or mutations.
"""
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request


def main():
    url = os.environ["SUPABASE_URL"].rstrip("/")
    ref = os.environ["SUPABASE_PROJECT_REF"]
    if not re.fullmatch(r"[a-z0-9]{20}", ref) or url != f"https://{ref}.supabase.co":
        raise ValueError("Release API URL and catalog project must match")
    headers = {
        "apikey": os.environ["SUPABASE_ANON_KEY"],
        "Authorization": "Bearer " + os.environ["AETRON_RELEASE_AUTH_JWT"],
        "Content-Type": "application/json",
    }
    with open(sys.argv[1], encoding="utf-8") as source:
        fields = json.load(source)

    def request(path, payload=None):
        req = urllib.request.Request(
            url + path, headers=headers,
            data=None if payload is None else json.dumps(payload).encode(),
        )
        with urllib.request.urlopen(req, timeout=20) as response:
            return json.load(response)

    # Verify the JWT against Auth; a public anon key alone cannot satisfy this gate.
    user = request("/auth/v1/user")
    if not isinstance(user, dict) or not user.get("id") or user.get("role") != "authenticated":
        raise ValueError("A current authenticated QA account token is required")
    for table, key in [("raw_gps_points", "gps"), ("raw_step_intervals", "steps")]:
        query = urllib.parse.urlencode({"select": ",".join(fields[key]), "limit": 0})
        if request(f"/rest/v1/{table}?{query}") != []:
            raise ValueError("Schema probe returned unexpected rows")
    result = request("/rest/v1/rpc/verify_raw_gps_identities", {
        "p_workout_id": "00000000-0000-0000-0000-000000000000",
        "p_identities": [{"timestamp": "2026-01-01T00:00:00Z", "latitude": 0, "longitude": 0}],
    })
    if result != []:
        raise ValueError("Identity RPC returned unexpected synthetic result")
    print("Authenticated REST schema and acknowledgement RPC cache: PASS")


if __name__ == "__main__":
    try:
        main()
    except urllib.error.HTTPError as error:
        print(f"REST schema probe failed: HTTP {error.code}", file=sys.stderr)
        sys.exit(1)
    except (KeyError, ValueError, OSError) as error:
        print(f"REST schema probe failed: {type(error).__name__}", file=sys.stderr)
        sys.exit(1)
