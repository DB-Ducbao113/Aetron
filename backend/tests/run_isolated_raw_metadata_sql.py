"""Run integration raw GPS before/after migration SQL on a NEW disposable DB.

Runs only against a local test Postgres Docker container and creates/drops its
own database. Expands psql relative includes from files on the host.
"""

import argparse
import pathlib
import re
import secrets
import subprocess

PG = "supabase_db_aetron-e2e-prefield-20261207"
DB_PREFIX = "aetron_worker4_raw_metadata_"


def cmd(*args, input_text=None):
    return subprocess.run(
        args, input=input_text, check=True, text=True,
        capture_output=True,
    )


def expand(path):
    output = []
    for line in path.read_text().splitlines():
        if line.startswith("\\ir "):
            relative = line.partition(" ")[2].strip()
            output.append(expand((path.parent / relative).resolve()))
        elif not line.startswith("\\set "):
            output.append(line)
    return "\n".join(output)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--integration", type=pathlib.Path, required=True)
    args = parser.parse_args()
    integration = args.integration.resolve()
    sql_path = integration / "backend/tests/raw_gps_device_metadata_test.sql"
    if not sql_path.is_file():
        raise SystemExit("Integration SQL fixture is absent")
    name = DB_PREFIX + secrets.token_hex(4)
    assert re.fullmatch(r"[a-z0-9_]+", name)
    script = expand(sql_path).replace("aetron_raw_metadata_test", name)
    cmd("docker", "exec", PG, "psql", "-X", "-U", "supabase_admin",
        "-d", "postgres", "-v", "ON_ERROR_STOP=1",
        "-c", "create database " + name)
    try:
        result = cmd("docker", "exec", "-i", PG, "psql", "-X", "-q",
                     "-U", "supabase_admin", "-d", name,
                     "-v", "ON_ERROR_STOP=1", input_text=script)
        if "PASS: legacy nulls, metadata, retry idempotency, RLS and audit flags" not in result.stdout:
            raise RuntimeError("SQL fixture completed without PASS sentinel")
        print("PASS standalone raw metadata migration SQL, full before/after assertions")
    finally:
        cmd("docker", "exec", PG, "psql", "-X", "-U", "supabase_admin",
            "-d", "postgres", "-v", "ON_ERROR_STOP=1",
            "-c", "drop database " + name)


if __name__ == "__main__":
    main()
