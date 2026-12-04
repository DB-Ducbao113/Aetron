"""Reference reproduction scaffold for Casado et al. (2020) [P17].

Citation:
  Casado, F. E., Rodriguez, G., Iglesias, R., Regueiro, C. V., Barro, S., &
  Canedo-Rodriguez, A. (2020). Walking Recognition in Mobile Devices.
  Sensors, 20(4), 1189. DOI: 10.3390/s20041189

Dataset:
  CiTIUS Walking Recognition Dataset (CC BY 4.0, 77 participants, 100 Hz)
  https://citius.gal/en/transfer/datasets/walking-recognition-dataset/
  https://gitlab.citius.gal/fernando.estevez/walking-recognition-dataset

Implements:
  1. Causal sliding window segmentation (N=250 samples @ 100 Hz = 2.5 s,
     50% overlap -> hop=125 samples = 1.25 s).
  2. Causal time-domain and frequency-domain inertial feature extraction
     over 3-axis accelerometer (m/s^2) and 3-axis gyroscope (rad/s).
  3. CiTIUS dataset reader matching the verified GitLab directory schema.
  4. Pure-stdlib logistic regression trainer for participant-disjoint
     development fitting (empirical fitting gated on supervisor approval).
"""

from __future__ import annotations

import csv
import math
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Tuple

from .p19_kang_gyro_walking import rfft_freqs, rfft_magnitudes

SAMPLE_HZ: float = 100.0
WINDOW_SAMPLES: int = 250  # 2.5 s at 100 Hz
HOP_SAMPLES: int = 125  # 50% overlap -> 1.25 s prediction interval


@dataclass(frozen=True)
class P17FeatureVector:
    window_start_sec: float
    window_end_sec: float
    features: Dict[str, float]


def _mean(xs: Sequence[float]) -> float:
    return sum(xs) / len(xs) if xs else 0.0


def _std(xs: Sequence[float], mu: float) -> float:
    if len(xs) < 2:
        return 0.0
    return math.sqrt(sum((x - mu) ** 2 for x in xs) / len(xs))


def _quantile(sorted_xs: Sequence[float], q: float) -> float:
    if not sorted_xs:
        return 0.0
    pos = q * (len(sorted_xs) - 1)
    lo = int(math.floor(pos))
    hi = min(len(sorted_xs) - 1, lo + 1)
    frac = pos - lo
    return sorted_xs[lo] * (1.0 - frac) + sorted_xs[hi] * frac


def _zero_crossings(xs: Sequence[float], center: float) -> float:
    if len(xs) < 2:
        return 0.0
    crossings = 0
    prev = xs[0] - center
    for v in xs[1:]:
        cur = v - center
        if (prev < 0.0 <= cur) or (prev > 0.0 >= cur):
            crossings += 1
        prev = cur
    return crossings / (len(xs) - 1)


def _spectral_features(signal: Sequence[float], sample_hz: float) -> Dict[str, float]:
    n = len(signal)
    mu = _mean(signal)
    centered = [x - mu for x in signal]
    # Pad to next power of 2 (256 for N=250) for fast exact radix-2 FFT
    n_fft = 1
    while n_fft < n:
        n_fft <<= 1
    padded = centered + [0.0] * (n_fft - n)
    mags = rfft_magnitudes(padded)
    freqs = rfft_freqs(n_fft, sample_hz)
    powers = [m * m for m in mags]
    total_power = sum(powers[1:]) + 1e-12

    walk_power = sum(p for f, p in zip(freqs, powers) if 0.6 <= f <= 2.5)
    run_power = sum(p for f, p in zip(freqs, powers) if 2.0 <= f <= 4.0)
    high_power = sum(p for f, p in zip(freqs, powers) if f > 4.0)

    # Dominant frequency in 0.5 - 6.0 Hz
    band_indices = [i for i, f in enumerate(freqs) if 0.5 <= f <= 6.0]
    if band_indices:
        dom_idx = max(band_indices, key=lambda i: powers[i])
        dom_freq = freqs[dom_idx]
        peak_ratio = powers[dom_idx] / total_power
    else:
        dom_freq = 0.0
        peak_ratio = 0.0

    # Normalized spectral entropy
    entropy = 0.0
    for p in powers[1:]:
        prob = p / total_power
        if prob > 1e-12:
            entropy -= prob * math.log2(prob)
    max_entropy = math.log2(max(2, len(powers) - 1))
    norm_entropy = entropy / max_entropy

    return {
        "dom_freq_hz": dom_freq,
        "walk_band_ratio": walk_power / total_power,
        "run_band_ratio": run_power / total_power,
        "high_band_ratio": high_power / total_power,
        "peak_power_ratio": peak_ratio,
        "spectral_entropy": norm_entropy,
        "total_ac_power": total_power / n_fft,
    }


def extract_window_features(
    acc_xyz: Sequence[Tuple[float, float, float]],
    gyro_xyz: Optional[Sequence[Tuple[float, float, float]]] = None,
    *,
    sample_hz: float = SAMPLE_HZ,
    window_start_sec: float = 0.0,
) -> P17FeatureVector:
    """Extract causal statistical and spectral features from one 2.5 s window."""
    n = len(acc_xyz)
    acc_mag = [math.sqrt(x * x + y * y + z * z) for x, y, z in acc_xyz]
    mu_a = _mean(acc_mag)
    sd_a = _std(acc_mag, mu_a)
    sorted_a = sorted(acc_mag)
    iqr_a = _quantile(sorted_a, 0.75) - _quantile(sorted_a, 0.25)
    sma_a = sum(abs(x) + abs(y) + abs(z) for x, y, z in acc_xyz) / max(1, n)
    zcr_a = _zero_crossings(acc_mag, mu_a)
    spec_a = _spectral_features(acc_mag, sample_hz)

    feats: Dict[str, float] = {
        "acc_mag_mean": mu_a,
        "acc_mag_std": sd_a,
        "acc_mag_iqr": iqr_a,
        "acc_mag_range": (sorted_a[-1] - sorted_a[0]) if sorted_a else 0.0,
        "acc_sma": sma_a,
        "acc_zcr": zcr_a,
        **{f"acc_{k}": v for k, v in spec_a.items()},
    }

    if gyro_xyz is not None and len(gyro_xyz) == n:
        gyro_mag = [math.sqrt(x * x + y * y + z * z) for x, y, z in gyro_xyz]
        mu_g = _mean(gyro_mag)
        sd_g = _std(gyro_mag, mu_g)
        sorted_g = sorted(gyro_mag)
        # Use dominant signed gyroscope axis (avoids 2x frequency-doubling from norm rectification)
        l1_axes = [
            sum(abs(g[k]) for g in gyro_xyz) for k in range(3)
        ]
        dom_g_axis = max(range(3), key=lambda k: l1_axes[k])
        dom_g_sig = [g[dom_g_axis] for g in gyro_xyz]
        spec_g = _spectral_features(dom_g_sig, sample_hz)
        feats.update(
            {
                "gyro_available": 1.0,
                "gyro_mag_mean": mu_g,
                "gyro_mag_std": sd_g,
                "gyro_mag_max": sorted_g[-1] if sorted_g else 0.0,
                "gyro_zcr": _zero_crossings(dom_g_sig, _mean(dom_g_sig)),
                **{f"gyro_{k}": v for k, v in spec_g.items()},
            }
        )
    else:
        feats["gyro_available"] = 0.0

    return P17FeatureVector(
        window_start_sec=window_start_sec,
        window_end_sec=window_start_sec + (max(0, n - 1) / sample_hz),
        features=feats,
    )


def load_citius_recording(record_dir: Path, record_id: str) -> Dict[str, object]:
    """Load one CiTIUS Walking Recognition Dataset recording directory.

    Expected files per verified CiTIUS GitLab README:
      - {record_id}@main_ACC.csv
      - {record_id}@main_GYRO.csv
      - {record_id}@GTBinary.csv
      - {record_id}@GT.csv (optional step peak/valley ground truth)
    """
    acc_path = record_dir / f"{record_id}@main_ACC.csv"
    gyro_path = record_dir / f"{record_id}@main_GYRO.csv"
    gt_bin_path = record_dir / f"{record_id}@GTBinary.csv"

    def _read_sensor_csv(path: Path) -> Tuple[List[float], List[Tuple[float, float, float]]]:
        ts: List[float] = []
        xyz: List[Tuple[float, float, float]] = []
        with path.open("r", encoding="utf-8", errors="replace") as f:
            reader = csv.reader(f)
            for row in reader:
                if len(row) < 5:
                    continue
                try:
                    t_val = float(row[0])
                    x, y, z = float(row[2]), float(row[3]), float(row[4])
                except ValueError:
                    continue
                ts.append(t_val)
                xyz.append((x, y, z))
        return ts, xyz

    acc_t, acc_xyz = _read_sensor_csv(acc_path)
    gyro_t, gyro_xyz = _read_sensor_csv(gyro_path) if gyro_path.exists() else ([], [])
    gt_labels: List[Tuple[float, int]] = []
    if gt_bin_path.exists():
        with gt_bin_path.open("r", encoding="utf-8", errors="replace") as f:
            for row in csv.reader(f):
                if len(row) < 2:
                    continue
                try:
                    gt_labels.append((float(row[0]), int(float(row[1]))))
                except ValueError:
                    continue

    return {
        "record_id": record_id,
        "acc_timestamps": acc_t,
        "acc_xyz": acc_xyz,
        "gyro_timestamps": gyro_t,
        "gyro_xyz": gyro_xyz,
        "gt_binary": gt_labels,
    }
