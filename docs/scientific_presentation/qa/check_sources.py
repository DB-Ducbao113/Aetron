#!/usr/bin/env python3
"""Check that the presentation only references traceable local evidence."""
import json
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
EVIDENCE = ROOT / "evidence"
GIT_LINK = re.compile(r"https://github.com/DB-Ducbao113/Aetron/blob/([0-9a-f]{7,40})/([^#]+)(?:#L(\d+)(?:-L(\d+))?)?")


def read(name):
    return json.loads((EVIDENCE / (name + ".json")).read_text())


def verify_source(url):
    match = GIT_LINK.fullmatch(url)
    if not match:
        return False
    pin, file, low, high = match.groups()
    result = subprocess.check_output(["git", "show", f"{pin}:{file}"], cwd=ROOT)
    if low:
        assert 1 <= int(low) <= int(high or low) <= len(result.splitlines()), url
    return True


def ids(rows):
    index = {row["id"]: row for row in rows}
    assert len(index) == len(rows), "Duplicate identifiers"
    return index


def main():
    registry = read("benchmark-registry")
    entries = ids(registry["entries"])
    charts = ids(registry["charts"])
    wps = ids(read("work-packages"))
    citations = ids(read("citation-registry"))
    implementations = ids(read("implementation-registry"))
    runs = ids(read("reproduction-registry"))
    entry_fields = """
id work_package method evidence_tier source_citation source_doi source_locator
dataset sample_count metric unit value comparison_direction protocol_identity
comparison_eligible runtime_status decision evidence_commit evidence_url limitations
""".split()
    assert registry["protected_membership"] == []
    assert {row["id"] for row in wps.values()} == {f"WP-{i:02d}" for i in range(1, 17)}
    for record in entries.values():
        assert all(field in record for field in entry_fields), record["id"]
        assert record["evidence_commit"] in record["evidence_url"], record["id"]
    for figure in charts.values():
        for group in figure["groups"]:
            assert set(group["entries"]).issubset(entries), figure["id"]
    for wp in wps.values():
        for keys, reference in (("citations", citations), ("implementations", implementations), ("reproductions", runs)):
            assert set(wp[keys]).issubset(reference), wp["id"]
        assert len(wp["matrix"]) == 19, wp["id"]
        for field in wp["matrix"].values():
            assert set(re.findall(r"@([A-Za-z0-9_-]+)", str(field))).issubset(entries), wp["id"]
    all_urls = {row["evidence_url"] for row in entries.values()} | {row["evidence_url"] for row in runs.values()}
    all_urls |= {row["evidence_url"] for row in wps.values()} | {row["url"] for row in implementations.values()}
    verified = sum(verify_source(url) for url in sorted(all_urls) if url)
    for row in implementations.values():
        original = subprocess.check_output(["git", "show", f"{row['commit']}:{row['path']}"], cwd=ROOT).decode().splitlines()
        start, end = row["excerpt_start"], row["excerpt_end"]
        assert row["start"] <= start <= end <= row["end"], row["id"]
        assert row["excerpt"].rstrip("\n") == "\n".join(original[start-1:end]).rstrip("\n"), row["id"]
    print(f"{len(wps)} WPs, {len(entries)} scalar entries, {len(charts)} figures, {len(citations)} citations, "
          f"{len(implementations)} exact code slices, {len(runs)} recipes, {verified} unique immutable object links")


if __name__ == "__main__":
    main()
