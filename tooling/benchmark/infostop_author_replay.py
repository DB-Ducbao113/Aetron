"""Run author Infostop defaults and preprint settings on the POSMIT inputs."""

import argparse
from collections import defaultdict
from pathlib import Path

from infostop import Infostop
import numpy as np

from posmit_author_replay import input_rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("hervanta_zip", type=Path)
    parser.add_argument("pedroam", type=Path)
    args = parser.parse_args()
    tracks = defaultdict(list)
    for name, timestamp_ms, lat, lon in input_rows(args.hervanta_zip, args.pedroam):
        tracks[name].append((float(lat), float(lon), int(timestamp_ms) / 1000))

    # Figures 3–5 of the preprint use these values. Infostop expects seconds.
    settings = {
        "default": {},
        "preprint": dict(r1=20, r2=20, min_staying_time=600, max_time_between=86400),
    }
    for configuration, options in settings.items():
        for name, rows in tracks.items():
            track = np.array(rows)
            track[:, 2] -= track[0, 2]
            try:
                labels = Infostop(**options).fit_predict(track)
                stop_count = int(np.count_nonzero(labels >= 0))
            except Exception as error:
                if not str(error).startswith("No stop events found."):
                    raise
                stop_count = 0
            print(f"{configuration} {name} {stop_count}/{len(track)}")


if __name__ == "__main__":
    main()
