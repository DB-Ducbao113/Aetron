#!/usr/bin/env python3
"""Restore checksum-pinned ignored inputs from local Git archives, not remotes."""

import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import zipfile


ROOT = Path(__file__).resolve().parents[2]
MANIFEST = ROOT / "docs/integration/FINAL_SYSTEM_RC_FIXTURES.json"


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def ignored(path):
    return subprocess.run(["git", "check-ignore", "-q", str(path.relative_to(ROOT))],
                          cwd=ROOT).returncode == 0


def main():
    manifest = json.loads(MANIFEST.read_text())
    for entry in manifest["files"]:
        target = (ROOT / entry["path"]).resolve()
        if not target.is_relative_to(ROOT) or not ignored(target):
            raise SystemExit("Refusing a non-ignored or external fixture path")
        if target.exists():
            if digest(target) != entry["sha256"]:
                raise SystemExit(f"Existing fixture differs; refusing overwrite: {entry['path']}")
        else:
            target.parent.mkdir(parents=True, exist_ok=True)
            # Check availability before creating a destination file.
            subprocess.run(["git", "cat-file", "-e", entry["git_blob"] + "^{blob}"],
                           cwd=ROOT, check=True)
            with target.open("xb") as f:
                subprocess.run(["git", "cat-file", "blob", entry["git_blob"]],
                               cwd=ROOT, stdout=f, check=True)
            if digest(target) != entry["sha256"]:
                raise SystemExit(f"Restored fixture hash mismatch: {entry['path']}")
        print("Verified", entry["path"])

    archive = ROOT / "tooling/step_benchmark/pedeval/Data.zip"
    dest = archive.parent / "Data"
    with zipfile.ZipFile(archive) as z:
        for info in z.infolist():
            target = (dest / info.filename).resolve()
            if not target.is_relative_to(dest.resolve()) or not ignored(target):
                raise SystemExit("Unsafe PedEval archive member")
            if info.is_dir():
                target.mkdir(parents=True, exist_ok=True)
                continue
            with z.open(info) as source:
                expected = hashlib.file_digest(source, "sha256").hexdigest()
            if not target.exists():
                target.parent.mkdir(parents=True, exist_ok=True)
                with z.open(info) as source, target.open("xb") as output:
                    shutil.copyfileobj(source, output)
            if digest(target) != expected:
                raise SystemExit("PedEval member hash mismatch; refusing overwrite")
    assert len(list(dest.glob("P[0-9][0-9][0-9]"))) == 30
    assert len(list(dest.rglob("steps.txt"))) == 90
    print("Verified PedEval: 30 subjects, 90 step-reference sessions")


if __name__ == "__main__":
    main()
