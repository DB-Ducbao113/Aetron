"""Compare OpenShoe MV.m with Aetron's acceleration-magnitude variance.

Use the authors' square2.mat in the pinned OpenShoe checkout. The data have
loop closure, but no per-sample stance labels. Report agreement only.
"""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from numpy.lib.stride_tricks import sliding_window_view
from scipy.io import loadmat


def compare(acceleration, window, raw_threshold):
    vectors = sliding_window_view(acceleration, window, axis=0)
    # MV.m subtracts each axis mean and sums the three squared deviations.
    centered = vectors - vectors.mean(axis=-1, keepdims=True)
    vector_variance = np.square(centered).sum(axis=1).mean(axis=-1)
    # The Aetron implementation computes the variance of scalar norms.
    magnitude = np.linalg.norm(acceleration, axis=1)
    magnitude_variance = sliding_window_view(magnitude, window).var(axis=-1)
    vector_dynamic = vector_variance > raw_threshold
    magnitude_dynamic = magnitude_variance > raw_threshold
    return {
        "window_samples": window,
        "comparison_threshold_m2_s4": raw_threshold,
        "windows": len(vector_variance),
        "different_decisions": int(np.count_nonzero(vector_dynamic != magnitude_dynamic)),
        "vector_dynamic_only": int(np.count_nonzero(vector_dynamic & ~magnitude_dynamic)),
        "magnitude_dynamic_only": int(np.count_nonzero(magnitude_dynamic & ~vector_dynamic)),
        "median_vector_variance": float(np.median(vector_variance)),
        "median_magnitude_variance": float(np.median(magnitude_variance)),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mat_file", type=Path)
    args = parser.parse_args()
    u = loadmat(args.mat_file)["u"]
    if u.ndim != 2 or u.shape[0] != 6 or not np.isfinite(u).all():
        raise ValueError("Expected the finite 6×N OpenShoe IMU array")
    # Constant magnitude, changing direction. Only vector variance is nonzero.
    rotating = np.array([[3.0, 0, 0], [0, 3.0, 0], [-3.0, 0, 0]])
    assert compare(rotating, 3, 0.36)["vector_dynamic_only"] == 1
    acc = u[:3].T
    print(json.dumps({
        "source_sha256": hashlib.sha256(args.mat_file.read_bytes()).hexdigest(),
        "input_samples": len(acc),
        # The download defaults to SHOE/GLRT, not MV. This comparison uses
        # the same W and gamma only to hold inputs fixed between operators.
        "openshoe_demo_config_applied_to_both": compare(acc, 3, 100 * 0.01**2),
        "one_second_at_250hz_applied_to_both": compare(acc, 250, 0.36),
    }, indent=2))


if __name__ == "__main__":
    main()
