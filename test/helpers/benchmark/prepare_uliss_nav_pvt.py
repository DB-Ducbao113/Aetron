"""Extract checksum-validated NAV-PVT position fixes from ULISS V2.1."""

import argparse
import csv
import hashlib
import json
from pathlib import Path

from pyubx2 import UBX_PROTOCOL, UBXReader


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dataset", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    logs = sorted(args.dataset.glob("S?/TEST_0?/raw_measurement/gnss.ubx"))
    if {path.parent.parent.name for path in logs} != {
        f"TEST_{i:02}" for i in range(1, 7)
    } or len(logs) != 6:
        raise ValueError("Expected six ULISS test recordings")
    args.output.mkdir(parents=True, exist_ok=True)
    manifest = {}
    for path in logs:
        session = path.parent.parent.name
        fixes = {}
        with path.open("rb") as stream:
            for _, message in UBXReader(stream, protfilter=UBX_PROTOCOL, quitonerror=0):
                if (
                    message is not None
                    and message.identity == "NAV-PVT"
                    and message.gnssFixOk
                    and message.fixType in (3, 4)
                    and not message.invalidLlh
                    and message.hAcc > 0
                ):
                    fixes[message.iTOW] = (message.lat, message.lon, message.hAcc / 1000)
        if len(fixes) < 100:
            raise ValueError(f"Missing valid NAV-PVT data in {session}")
        with (args.output / f"{session}.csv").open("w", newline="") as stream:
            writer = csv.writer(stream)
            writer.writerow(["tow_ms", "latitude", "longitude", "horizontal_accuracy_m"])
            writer.writerows((time, *fixes[time]) for time in sorted(fixes))
        manifest[session] = {
            "source_sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "valid_position_fixes": len(fixes),
        }
    (args.output / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")


if __name__ == "__main__":
    main()
