"""Serve only the two candidate workers in the dedicated local RC stack.

Run from any directory. Does not link, deploy, restart another stack or print
credentials. Use the existing prepare_http_qa.py setup first if necessary.
"""

import argparse
import hashlib
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import tomllib


ROOT = Path(__file__).resolve().parents[1]
PROJECT = "aetron-e2e-final-rc-20261208"
QA = ROOT / ("." + PROJECT)
NAMES = ("_shared", "deterministic-finalize-worker", "route-correction-worker")


def digest_tree(root):
    return {str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in root.rglob("*") if p.is_file()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check-only", action="store_true",
                        help="Verify existing local worker setup without serving")
    args = parser.parse_args()
    config_path = QA / "supabase/config.toml"
    config = tomllib.loads(config_path.read_text())
    if (config["project_id"] != PROJECT or config["api"]["port"] != 57321
            or config["db"]["port"] != 57322):
        raise SystemExit("Refusing non-RC project or unexpected ports")
    status = json.loads(subprocess.check_output(
        ["supabase", "status", "--workdir", str(QA), "-o", "json"],
        stderr=subprocess.DEVNULL))
    if status["API_URL"] != "http://127.0.0.1:57321":
        raise SystemExit("Expected the isolated local stack")
    runtime = QA / "supabase/functions"
    runtime.mkdir(exist_ok=True)
    for name in NAMES:
        src = ROOT / "supabase/functions" / name
        dst = runtime / name
        if dst.exists():
            if digest_tree(src) != digest_tree(dst):
                raise SystemExit(f"Existing local worker copy differs: {name}; inspect before replacing")
        elif args.check_only:
            raise SystemExit(f"Missing local worker source copy: {name}")
        else:
            shutil.copytree(src, dst)
    if {p.name for p in runtime.iterdir()} != set(NAMES):
        raise SystemExit("Unexpected functions in the dedicated worker runtime")
    source_config = config_path.read_text()
    for name in NAMES[1:]:
        expected = {"enabled": True, "verify_jwt": False,
                    "import_map": f"./functions/{name}/deno.json",
                    "entrypoint": f"./functions/{name}/index.ts"}
        existing = config.get("functions", {}).get(name)
        if existing is None and args.check_only:
            raise SystemExit(f"Missing local worker configuration: {name}")
        if existing is None:
            source_config += (f"\n[functions.{name}]\nenabled = true\nverify_jwt = false\n"
                f'import_map = "{expected["import_map"]}"\n'
                f'entrypoint = "{expected["entrypoint"]}"\n')
        elif any(existing.get(k) != v for k, v in expected.items()):
            raise SystemExit(f"Unexpected existing worker configuration: {name}")
    if not args.check_only:
        config_path.write_text(source_config)
    env = QA / "field-worker.env"
    if not env.exists():
        if args.check_only:
            raise SystemExit("Missing local worker secret file")
        fd = os.open(env, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
        with os.fdopen(fd, "w") as f:
            f.write("AETRON_WORKER_DISPATCH_SECRET=" + secrets.token_hex(32) + "\n")
            f.write("ROUTE_MATCH_PROVIDER=stub\n")
    if env.stat().st_mode & 0o077:
        raise SystemExit("Local worker secret file must be private (0600)")
    if args.check_only:
        print("PASS: isolated worker copies and local configuration verified")
        return
    print("Verified isolated candidate worker sources; serving local Edge Runtime", flush=True)
    # The CLI owns the local runtime lifecycle; Ctrl-C stops this serving command.
    os.execvp("supabase", ["supabase", "functions", "serve", "--workdir", str(QA),
               "--env-file", str(env)])


if __name__ == "__main__":
    main()
