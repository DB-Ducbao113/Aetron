"""Faithful reference reproduction of Kang, Huang & Qi (2018) [P19].

Citation:
  Kang, X., Huang, B., & Qi, G. (2018). A Novel Walking Detection and Step
  Counting Algorithm Using Unconstrained Smartphones. Sensors, 18(1), 297.
  DOI: 10.3390/s18010297 (PMC5796454)

Reproduces Section 4, Eqs. (1)-(5) and Table 3 using pure Python stdlib
(exact radix-2 FFT / one-sided DFT matching numpy.fft.rfft within 1e-12),
aligned with existing tooling/benchmark/kang_gyro_replay.py.
"""

from __future__ import annotations

import cmath
import math
from dataclasses import dataclass
from typing import List, Sequence, Tuple

SAMPLE_HZ: float = 20.0
WINDOW_LENGTH: int = 64  # 3.2 s at 20 Hz
HOP_LENGTH: int = 24  # 1.2 s at 20 Hz (Table 3)
LOW_BAND_MAX_HZ: float = 0.6
WALK_BAND_MIN_HZ: float = 0.6
WALK_BAND_MAX_HZ: float = 2.0
GAIT_AMPLITUDE_THRESHOLD: float = 10.0  # rad/s one-sided DFT mean magnitude


@dataclass(frozen=True)
class KangWindowResult:
    window_start_sec: float
    window_end_sec: float
    dominant_axis: int
    low_band_mean: float
    gait_band_mean: float
    is_walking: bool
    dominant_freq_hz: float
    spectral_concentration: float


def _radix2_fft(x: Sequence[complex]) -> List[complex]:
    """Exact Cooley-Tukey radix-2 FFT for power-of-two length N."""
    n = len(x)
    if n == 1:
        return [complex(x[0])]
    if n & (n - 1) != 0:
        # Fallback direct DFT for non-power-of-two lengths
        out: List[complex] = []
        for k in range(n):
            acc = 0j
            angle_base = -2.0 * math.pi * k / n
            for t in range(n):
                acc += x[t] * cmath.exp(1j * angle_base * t)
            out.append(acc)
        return out
    even = _radix2_fft(x[0::2])
    odd = _radix2_fft(x[1::2])
    out = [0j] * n
    for k in range(n // 2):
        twiddle = cmath.exp(-2j * math.pi * k / n) * odd[k]
        out[k] = even[k] + twiddle
        out[k + n // 2] = even[k] - twiddle
    return out


def rfft_magnitudes(signal: Sequence[float]) -> List[float]:
    """One-sided DFT magnitudes matching numpy.fft.rfft(signal)."""
    n = len(signal)
    spectrum = _radix2_fft([complex(v, 0.0) for v in signal])
    return [abs(spectrum[k]) for k in range(n // 2 + 1)]


def rfft_freqs(n: int, sample_hz: float) -> List[float]:
    return [k * sample_hz / n for k in range(n // 2 + 1)]


def _interp_1d(grid: Sequence[float], times: Sequence[float], values: Sequence[float]) -> List[float]:
    """Piecewise-linear interpolation matching numpy.interp."""
    out: List[float] = []
    n = len(times)
    j = 0
    for g in grid:
        if g <= times[0]:
            out.append(values[0])
            continue
        if g >= times[-1]:
            out.append(values[-1])
            continue
        while j + 1 < n and times[j + 1] < g:
            j += 1
        t0, t1 = times[j], times[j + 1]
        v0, v1 = values[j], values[j + 1]
        if t1 == t0:
            out.append(v0)
        else:
            frac = (g - t0) / (t1 - t0)
            out.append(v0 + frac * (v1 - v0))
    return out


def _deduplicate_sorted(
    times: Sequence[float], gyro_xyz: Sequence[Tuple[float, float, float]]
) -> Tuple[List[float], List[Tuple[float, float, float]]]:
    paired = sorted(zip(times, gyro_xyz), key=lambda p: p[0])
    out_t: List[float] = []
    out_g: List[Tuple[float, float, float]] = []
    last_t: float | None = None
    for t, g in paired:
        if last_t is None or t > last_t:
            out_t.append(t)
            out_g.append(g)
            last_t = t
    return out_t, out_g


def classify_kang_windows(
    times_sec: Sequence[float],
    gyro_xyz: Sequence[Tuple[float, float, float]],
    *,
    sample_hz: float = SAMPLE_HZ,
    window_length: int = WINDOW_LENGTH,
    hop_length: int = HOP_LENGTH,
    amplitude_threshold: float = GAIT_AMPLITUDE_THRESHOLD,
) -> List[KangWindowResult]:
    """Faithful Kang et al. (2018) Section 4 Eqs. (1)-(5) window classifier.

    Gap guard: never bridges idle gaps >= window_length / sample_hz (3.2 s).
    """
    if not times_sec:
        return []
    times, gyro = _deduplicate_sorted(times_sec, gyro_xyz)
    if len(times) < 2:
        return []

    gap_limit = window_length / sample_hz
    segments: List[Tuple[List[float], List[Tuple[float, float, float]]]] = []
    seg_start = 0
    for i in range(1, len(times)):
        if times[i] - times[i - 1] >= gap_limit:
            segments.append((times[seg_start:i], gyro[seg_start:i]))
            seg_start = i
    segments.append((times[seg_start:], gyro[seg_start:]))

    freqs = rfft_freqs(window_length, sample_hz)
    low_indices = [i for i, f in enumerate(freqs) if f < LOW_BAND_MAX_HZ]
    gait_indices = [i for i, f in enumerate(freqs) if WALK_BAND_MIN_HZ <= f <= WALK_BAND_MAX_HZ]

    results: List[KangWindowResult] = []
    dt = 1.0 / sample_hz

    for seg_t, seg_g in segments:
        if len(seg_t) < 2:
            continue
        grid: List[float] = []
        t_cur = seg_t[0]
        t_end = seg_t[-1] + 1e-9
        while t_cur <= t_end:
            grid.append(t_cur)
            t_cur += dt
        if len(grid) < window_length:
            continue

        xs = _interp_1d(grid, seg_t, [g[0] for g in seg_g])
        ys = _interp_1d(grid, seg_t, [g[1] for g in seg_g])
        zs = _interp_1d(grid, seg_t, [g[2] for g in seg_g])
        axes = (xs, ys, zs)

        for start in range(0, len(grid) - window_length + 1, hop_length):
            end = start + window_length
            l1_sums = [sum(abs(axis[k]) for k in range(start, end)) for axis in axes]
            dom_axis = max(range(3), key=lambda idx: l1_sums[idx])
            window = axes[dom_axis][start:end]
            mags = rfft_magnitudes(window)

            low_mean = sum(mags[i] for i in low_indices) / len(low_indices)
            gait_mean = sum(mags[i] for i in gait_indices) / len(gait_indices)
            is_walk = (gait_mean > low_mean) and (gait_mean > amplitude_threshold)

            # Diagnostic metadata (not used in original Kang decision rule)
            ac_mags = mags[1:]
            total_ac = sum(ac_mags) + 1e-12
            peak_idx = 1 + max(range(len(ac_mags)), key=lambda i: ac_mags[i])
            dom_freq = freqs[peak_idx]
            peak_conc = mags[peak_idx] / total_ac

            results.append(
                KangWindowResult(
                    window_start_sec=grid[start],
                    window_end_sec=grid[end - 1],
                    dominant_axis=dom_axis,
                    low_band_mean=low_mean,
                    gait_band_mean=gait_mean,
                    is_walking=is_walk,
                    dominant_freq_hz=dom_freq,
                    spectral_concentration=peak_conc,
                )
            )
    return results
