"""Download only the position fixes and RTK data needed for Cycling replay."""
import concurrent.futures
import hashlib
import json
from pathlib import Path
import urllib.request

REPO = "JonasBchrt/snapshot-gnss-data-2"
COMMIT = "1e41879abf6bef3190d6f983280af8329c9c5717"
ROOT = Path(__file__).resolve().parents[1] / "data/snappergps_cycling_20261119"
PROVENANCE = Path(__file__).resolve().parent / "results/cycling_snappergps_20261119/source_provenance.json"

def main():
    provenance = json.loads(PROVENANCE.read_text())
    assert provenance["repo"] == REPO and provenance["commit"] == COMMIT
    def retrieve(entry):
        name, digest = entry
        target = ROOT / name
        if target.exists() and hashlib.sha256(target.read_bytes()).hexdigest() == digest:
            return
        with urllib.request.urlopen(f"https://raw.githubusercontent.com/{REPO}/{COMMIT}/{name}", timeout=60) as response:
            content = response.read()
        if hashlib.sha256(content).hexdigest() != digest:
            raise ValueError(f"Source hash mismatch: {name}")
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(content)
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as executor:
        list(executor.map(retrieve, provenance["sha256"].items()))
    (ROOT / "provenance.json").write_text(json.dumps(provenance, indent=2) + "\n")
    print(f"Verified {len(provenance['sha256'])} source files at {ROOT}")

if __name__ == "__main__":
    main()
