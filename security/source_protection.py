#!/usr/bin/env python3
"""AETRON source protection: local staged, remote push and tracked-tree gates.

This guard checks actual staged Git blobs, not untrusted working-tree copies.
It enforces the repository visibility configured in source-protection-policy.json
("private-only" or "public-allowed") and scans staged/tracked files for secrets
and protected paths. It is a defensive mistake-prevention control, not DRM.
"""
from __future__ import annotations

import argparse
import fnmatch
import json
from pathlib import Path
import re
import subprocess
import sys

POLICY = Path(__file__).resolve().with_name("source-protection-policy.json")
HIGH_CONFIDENCE = (
    ("private key material", re.compile(rb"-----BEGIN (?:RSA |EC |DSA |OPENSSH )?PRIVATE KEY-----")),
    ("GitHub token", re.compile(rb"\b(?:ghp|gho|ghu|ghs|ghr)_[a-zA-Z0-9]{25,}\b|\bgithub_pat_[a-zA-Z0-9_]{50,}\b")),
    ("OpenAI secret key", re.compile(rb"\bsk-(?:proj-)?[A-Za-z0-9_-]{30,}\b")),
    ("AWS access key ID", re.compile(rb"\b(?:AKIA|ASIA)[A-Z0-9]{16}\b")),
    ("Google API key", re.compile(rb"\bAIza[0-9A-Za-z_-]{35}\b")),
    ("Supabase secret key", re.compile(rb"\bsb_secret_[a-zA-Z0-9_-]{20,}\b")),
    ("Stripe live secret key", re.compile(rb"\bsk_live_[a-zA-Z0-9]{20,}\b")),
)
REMOTE_URL = re.compile(
    r"^(?:https://github\.com/|git@github\.com:|ssh://git@github\.com/)"
    r"(?P<owner>[A-Za-z0-9_.-]+)/(?P<repo>[A-Za-z0-9_.-]+?)(?:\.git)?/?$"
)


def run_git(repo: Path, *args: str, check: bool = True) -> subprocess.CompletedProcess[bytes]:
    return subprocess.run(
        ["git", "-C", str(repo), *args], capture_output=True,
        timeout=30, check=check
    )


VALID_VISIBILITIES = ("private-only", "public-allowed")


def load_policy(path: Path = POLICY) -> dict:
    data = json.loads(path.read_text(encoding="utf-8"))
    if (
        data.get("schema_version") != 1
        or data.get("repository_visibility") not in VALID_VISIBILITIES
    ):
        raise ValueError("Expected schema v1 with valid repository_visibility policy")
    if not isinstance(data.get("protected_paths"), list) or not data["protected_paths"]:
        raise ValueError("Empty protected path policy is forbidden")
    return data


def is_protected(path: str, policy: dict) -> bool:
    path = path.replace("\\", "/")
    if path.startswith("/") or any(segment == ".." for segment in path.split("/")):
        return True
    # fnmatch's '*' matches slashes; apply both whole path and path segments
    # to support simple globs without a third-party dependency.
    if any(fnmatch.fnmatchcase(path, pattern) for pattern in policy["protected_paths"]):
        return True
    lower = path.lower()
    name = lower.rsplit("/", 1)[-1]
    if name == ".env" or name.startswith(".env."):
        return True
    if name in ("id_rsa", "id_ed25519", "service-account.json", "service_account.json"):
        return True
    if name.endswith((".map", ".map.json", ".pem", ".p12", ".pfx", ".jks", ".keystore", ".zip")):
        return True
    if "/.ssh/" in "/" + lower:
        return True
    return False


def scan_secret(content: bytes) -> list[str]:
    return [name for name, expression in HIGH_CONFIDENCE if expression.search(content)]


def index_paths(repo: Path, mode: str) -> list[str]:
    if mode == "staged":
        data = run_git(repo, "diff", "--cached", "--name-only", "-z",
                       "--diff-filter=ACMR").stdout
    elif mode == "tracked":
        data = run_git(repo, "ls-files", "--cached", "-z").stdout
    else:
        raise ValueError("mode must be staged or tracked")
    return sorted(set(part.decode("utf-8", errors="surrogateescape")
                      for part in data.split(b"\0") if part))


def scan_index(repo: Path, policy: dict, mode: str) -> list[str]:
    problems = []
    for path in index_paths(repo, mode):
        if is_protected(path, policy):
            problems.append(f"PROTECTED_PATH {path}")
            continue
        blob = run_git(repo, "cat-file", "blob", ":" + path, check=False)
        if blob.returncode != 0:
            problems.append(f"UNREADABLE_STAGED_BLOB {path}")
            continue
        # Proprietary archives and large unexpected text bundles cannot be
        # safely attested by the built-in narrow detector.
        if len(blob.stdout) > policy["max_text_scan_bytes"]:
            if b"\0" not in blob.stdout[:8192]:
                problems.append(f"OVERSIZED_TEXT_BLOB {path}")
            continue
        for kind in scan_secret(blob.stdout):
            # Never print secret bytes in logs/reviews.
            problems.append(f"SUSPECTED_SECRET ({kind}) {path}")
    return problems


def github_slug(url: str) -> str | None:
    match = REMOTE_URL.fullmatch(url.strip())
    if not match:
        return None
    return match.group("owner") + "/" + match.group("repo")


def remote_is_private(url: str, *, timeout: int = 20) -> tuple[bool, str]:
    slug = github_slug(url)
    if slug is None:
        return False, "UNKNOWN_OR_UNSUPPORTED_REMOTE — only verified GitHub private repositories are permitted"
    try:
        command = subprocess.run(
            ["gh", "api", "repos/" + slug, "--jq", ".private"],
            text=True, capture_output=True, timeout=timeout, check=False
        )
    except (OSError, subprocess.TimeoutExpired):
        return False, "REMOTE_VISIBILITY_UNVERIFIED — GitHub CLI unavailable or timed out"
    if command.returncode or command.stdout.strip().lower() != "true":
        return False, "REMOTE_NOT_CONFIRMED_PRIVATE " + slug
    return True, slug


def check_push(repo: Path, policy: dict, remote_url: str | None) -> list[str]:
    visibility = policy.get("repository_visibility")
    if visibility not in VALID_VISIBILITIES:
        return ["PUSH_POLICY_INVALID"]
    if not remote_url:
        result = run_git(repo, "remote", "get-url", "origin", check=False)
        if result.returncode:
            return ["REMOTE_URL_NOT_FOUND"]
        remote_url = result.stdout.decode(errors="replace").strip()
    slug = github_slug(remote_url)
    if slug is None:
        return ["UNKNOWN_OR_UNSUPPORTED_REMOTE — only verified GitHub remotes are permitted"]
    issues = scan_index(repo, policy, "tracked")
    if visibility == "private-only":
        allowed, reason = remote_is_private(remote_url)
        if not allowed:
            issues.append(reason)
    return issues


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("staged", "tracked", "push"))
    parser.add_argument("--repo", type=Path, default=Path.cwd())
    parser.add_argument("--remote-url", default="")
    args = parser.parse_args(argv)
    try:
        policy = load_policy()
        repo = args.repo.resolve()
        problems = (check_push(repo, policy, args.remote_url)
                    if args.mode == "push" else scan_index(repo, policy, args.mode))
    except (ValueError, OSError, subprocess.SubprocessError, KeyError) as exc:
        print("SOURCE_PROTECTION_BLOCKED: guard could not verify repository and policy (" +
              type(exc).__name__ + ")", file=sys.stderr)
        return 2
    if problems:
        for issue in problems[:40]:
            print("SOURCE_PROTECTION_BLOCKED:", issue, file=sys.stderr)
        if len(problems) > 40:
            print(f"SOURCE_PROTECTION_BLOCKED: {len(problems)-40} more findings", file=sys.stderr)
        return 2
    print("SOURCE_PROTECTION_PASS:", args.mode,
          "(no exposure detected by the scoped gate; not proof of secrecy)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
