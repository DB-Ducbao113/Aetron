"""Enumerate all objects reachable from one local ref and flag publication risks.

Only prints aggregate counts and object identifiers. Never prints candidate
contents, credentials, coordinates or private data. This is a screening tool,
not a certification that arbitrary binary files contain no sensitive data.

Usage: python3 tooling/verification/reachable_git_audit.py HEAD --output build/architecture-audit/reachable-audit.json
"""

import argparse
from collections import Counter
import json
from pathlib import Path
import re
import subprocess
import threading


PATTERNS = {
    "private_key": re.compile(rb"-----BEGIN (?:RSA |EC |OPENSSH |ENCRYPTED )?PRIVATE KEY-----"),
    "jwt": re.compile(rb"\beyJ[A-Za-z0-9_-]{20,}\.eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{8,}\b"),
    "sensitive_assignment": re.compile(
        rb"(?i)(?:service_role(?:_key)?|client_secret|api_secret|private_key|refresh_token)"
        rb"[\s\"']{0,6}[:=][\s\"']{0,6}[A-Za-z0-9_./+\-]{25,}"
    ),
    "location_evidence": re.compile(
        rb"(?i)(?:latitude|lat)[\s\"']{0,4}[:=][\s\"']{0,4}-?\d{1,3}\.\d{4,}.{0,180}"
        rb"(?:longitude|lng|lon)[\s\"']{0,4}[:=][\s\"']{0,4}-?\d{1,3}\.\d{4,}"
    ),
}
RISK_PATH = re.compile(
    r"(?i)(?:^|/)(?:private|secrets?|exports?|backups?|phone|device|field[-_]cases?|credentials?)(?:/|[_\.-])"
    r"|\.(?:isar|sqlite|db|p12|p8|mobileprovision|key|pem|ipa)$"
)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ref", help="One explicitly intended publication ref, e.g. HEAD")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()

    rev_list = subprocess.run(
        ["git", "rev-list", "--objects", args.ref],
        capture_output=True, text=True, check=True,
    ).stdout.splitlines()
    objects = [line.split(" ", 1) for line in rev_list]
    hashes = [entry[0] for entry in objects]
    paths = {entry[0]: entry[1] if len(entry) > 1 else "" for entry in objects}

    proc = subprocess.Popen(
        ["git", "cat-file", "--batch"],
        stdin=subprocess.PIPE, stdout=subprocess.PIPE,
    )

    def send_ids() -> None:
        assert proc.stdin is not None
        for oid in hashes:
            proc.stdin.write((oid + "\n").encode())
        proc.stdin.close()

    writer = threading.Thread(target=send_ids, daemon=True)
    writer.start()
    counts: Counter[str] = Counter()
    flags: list[dict[str, str | int]] = []
    assert proc.stdout is not None
    for expected in hashes:
        header = proc.stdout.readline().decode("ascii", errors="replace").strip().split()
        if len(header) != 3 or header[0] != expected:
            raise RuntimeError("Git object stream mismatch")
        _, kind, length = header
        size = int(length)
        counts[f"type_{kind}"] += 1
        if kind == "blob":
            counts["blob_bytes"] += size
        path = paths[expected]
        reasons = set()
        if path and RISK_PATH.search(path):
            reasons.add("sensitive_path")
        if kind == "blob" and size > 20 * 1024 * 1024:
            reasons.add("large_blob_unclassified")
        remaining = size
        tail = b""
        binary = False
        while remaining:
            data = proc.stdout.read(min(65536, remaining))
            if not data:
                raise RuntimeError("Unexpected end of Git object")
            remaining -= len(data)
            binary |= b"\x00" in data
            combined = tail + data
            if kind in ("blob", "commit", "tag"):
                for label, pattern in PATTERNS.items():
                    if pattern.search(combined):
                        reasons.add(label)
            tail = combined[-512:]
        if proc.stdout.read(1) != b"\n":
            raise RuntimeError("Invalid Git batch delimiter")
        if binary and kind == "blob":
            counts["binary_blobs"] += 1
            if path and RISK_PATH.search(path):
                reasons.add("sensitive_binary_path")
        if reasons:
            counts["flagged_objects"] += 1
            flags.append({
                "object": expected, "path": path,
                "size": size, "flags": ",".join(sorted(reasons)),
            })
            for reason in reasons:
                counts[f"flag_{reason}"] += 1
    writer.join()
    if proc.wait() != 0:
        raise RuntimeError("git cat-file failed")
    report = {
        "revision": subprocess.check_output(
            ["git", "rev-parse", args.ref], text=True,
        ).strip(),
        "objects_enumerated": len(hashes),
        "counts": dict(sorted(counts.items())),
        "flagged_object_metadata_only": flags,
        "publication_safe": False,
        "limitation": "Binary and semantic private data require human review; marker scan cannot certify safe publication.",
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({
        "objects_enumerated": len(hashes),
        "counts": report["counts"],
        "publication_safe": False,
    }))


if __name__ == "__main__":
    main()
