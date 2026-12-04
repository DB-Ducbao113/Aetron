"""Check the readiness bundle's historical artifacts without running P7."""

import hashlib
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
MANIFEST = ROOT / "docs/research/p7_independent_readiness_manifest_20261201.json"


def main():
    record = json.loads(MANIFEST.read_text(encoding="utf-8"))
    if (
        record["p7_authorized"] is not False
        or record["p7_started"] is not False
        or record["final_build_pin"] is not None
        or record["p6_closure_review"] is not None
        or record["protected_evaluation_authorized"] is not False
        or record["approved_protected_groups"]
    ):
        raise SystemExit("This preparation manifest must retain the closed gates.")
    baseline = record["supervisor_baseline"]
    artifacts = record["baseline_artifacts"]
    for name, expected in artifacts.items():
        frozen = subprocess.check_output(
            ["git", "show", f"{baseline}:{name}"], cwd=ROOT
        )
        if hashlib.sha256(frozen).hexdigest() != expected["sha256"]:
            raise SystemExit(f"Frozen digest mismatch for {name}.")
    print(f"Historical pin check: {len(artifacts)} exact at {baseline}. P7 remains gated.")


if __name__ == "__main__":
    main()
