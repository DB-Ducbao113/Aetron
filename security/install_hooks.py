#!/usr/bin/env python3
"""Safely install fail-closed pre-commit and pre-push hooks in Git common dir.

Git hooks are local and bypassable. They cover all linked worktrees of this
repository, but never substitute for server-side branch/secret protection.
"""
from pathlib import Path
import os
import shlex
import subprocess
import sys

MARKER = "AETRON_SOURCE_PROTECTION_MANAGED_V1"
SCRIPT = Path(__file__).resolve().with_name("source_protection.py")


def common_hooks(repo: Path) -> Path:
    existing = subprocess.run(
        ["git", "-C", str(repo), "config", "--get", "core.hooksPath"],
        capture_output=True, text=True, check=False
    )
    if existing.returncode == 0 and existing.stdout.strip():
        raise ValueError("core.hooksPath already configured; refuse to override existing hook manager")
    location = subprocess.run(
        ["git", "-C", str(repo), "rev-parse", "--git-common-dir"],
        capture_output=True, text=True, check=True
    ).stdout.strip()
    return (repo / location).resolve() / "hooks"


def make_hook(mode: str, script: Path) -> str:
    assert mode in ("staged", "push")
    # Git runs hooks from the affected worktree root. The guard is installed
    # in one stable checkout and reads staged blobs from that worktree.
    command = ("exec python3 " + shlex.quote(str(script)) + " " + mode +
               ' --repo "$(git rev-parse --show-toplevel)"')
    if mode == "push":
        command += ' --remote-url "$2"'
    return "#!/bin/sh\n# " + MARKER + "\n" + command + "\n"


def install(repo: Path, script: Path = SCRIPT) -> list[Path]:
    if not script.is_file():
        raise FileNotFoundError(script)
    hooks = common_hooks(repo.resolve())
    hooks.mkdir(parents=True, exist_ok=True)
    desired = {
        hooks / "pre-commit": make_hook("staged", script),
        hooks / "pre-push": make_hook("push", script),
    }
    # Validate everything before mutating anything.
    for path, content in desired.items():
        if path.exists() and path.read_text() != content:
            raise ValueError(f"Refusing to replace pre-existing custom Git hook: {path}")
    for path, content in desired.items():
        if not path.exists():
            path.write_text(content)
        path.chmod(path.stat().st_mode | 0o111)
    return list(desired)


def main() -> int:
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=Path.cwd())
    args = parser.parse_args()
    try:
        paths = install(args.repo)
    except (ValueError, FileNotFoundError, OSError, subprocess.SubprocessError) as error:
        print("SOURCE_HOOK_INSTALL_BLOCKED:", str(error), file=sys.stderr)
        return 2
    for path in paths:
        print("SOURCE_HOOK_INSTALLED:", path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
