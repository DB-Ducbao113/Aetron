"""Recompute the approved Xu contrast bound without running either detector."""

import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
MANIFEST = ROOT / "docs/research/wp08_noise_contrast_g04_manifest_20261201.json"


def main():
    candidate = json.loads(MANIFEST.read_text(encoding="utf-8"))["candidate"]
    model = candidate["derivation"]
    # Normalized sinc and the centered form of the 11-point Hamming window.
    def windowed_low_pass(offset):
        angle = math.pi * offset / 5
        sinc = 1 if offset == 0 else math.sin(angle) / angle
        return sinc * (0.54 + 0.46 * math.cos(angle)) / 5

    raw_taps = [windowed_low_pass(i) for i in range(-5, 6)]
    dc_gain = math.fsum(raw_taps)
    padded = [0.0, 0.0] + [tap / dc_gain for tap in raw_taps] + [0.0, 0.0]
    residual = [tap - 1 / 15 for tap in padded]
    squared_norm = math.fsum(tap * tap for tap in residual)
    opportunities = model["opportunities_upper_bound"]
    alpha = model["provisional_alpha_per_60s"]
    sigma_contrast = model["scalar_sigma_ms2"] * math.sqrt(squared_norm)
    cutoff = sigma_contrast * math.sqrt(2 * (math.log(opportunities) - math.log(alpha)))
    claimed_cutoff = candidate["cutoff_ms2"]
    difference = abs(cutoff - claimed_cutoff)
    tolerance = candidate["numerical_oracle_tolerance_ms2"]
    within_tolerance = difference <= tolerance
    print(json.dumps({
        "residual_weight_sum": math.fsum(residual),
        "squared_residual_norm": squared_norm,
        "declared_squared_residual_norm": model["kernel_squared_sum"],
        "contrast_sd_ms2": sigma_contrast,
        "verified_cutoff_ms2": cutoff,
        "declared_cutoff_ms2": claimed_cutoff,
        "absolute_error_ms2": difference,
        "tolerance_ms2": tolerance,
        "opportunity_limit": opportunities,
        "model_exceedance_bound": alpha,
        "arithmetic_within_tolerance": within_tolerance,
    }, indent=2))
    if not within_tolerance:
        raise SystemExit("Xu cutoff differs from the frozen arithmetic oracle.")


if __name__ == "__main__":
    main()
