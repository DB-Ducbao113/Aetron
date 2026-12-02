"""Faithful Scientific Reproduction of Casado et al. (2020) [P17] — V2-02.

Citation:
  Casado, F. E., Rodriguez, G., Iglesias, R., Regueiro, C. V., Barro, S., &
  Canedo-Rodriguez, A. (2020). Walking Recognition in Mobile Devices.
  Sensors, 20(4), 1189. DOI: 10.3390/s20041189 (PMC7071017)

Implements Sections 3, 4.1.1, and 5.2.1 using numpy, scipy, and scikit-learn:
  - Sec 3.1-3.2 (Eqs. 1-10): 100 Hz 6D IMU -> Madgwick IMU quaternion ->
    Earth-frame projected acceleration a_{E,t} (or CiTIUS @main_ACCQ.csv).
  - Sec 3.3 (Eqs. 11-12): 9D time series s_t = [a_t, a_{E,t}, w_t] ->
    10th-order causal Butterworth low-pass filter at 3 Hz ->
    causal moving-average DC-bias removal (N=250).
  - Sec 4.1.1 (Eqs. 13-18): Exact 21 RFE+CFS selected features (15 time-domain
    + 6 frequency-domain) on N=250 (2.5 s) sliding windows, 50% overlap (hop=125).
  - Sec 5.2.1 (Table 3): Random Forest (n_estimators=400, min_samples_leaf=1)
    and RBF SVM, with 75%-purity window labeling and balanced training sampling.

Maintains strictly separate identities:
  - P17_ORIG_REPRO_DEVVAL : Original balanced-window protocol restricted to
    authorized Dev+Val participants (Protected Z3 is NEVER accessed).
  - P17_TRANSFER_DISJOINT : Strict participant-disjoint Dev (45) -> Val (12).
  - C1_AETRON_ADAPT       : Lightweight mobile RF (n_estimators=40, max_depth=10).
"""

from __future__ import annotations

import csv
import math
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Tuple

import numpy as np
from scipy import signal, stats
from sklearn.ensemble import RandomForestClassifier
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import StandardScaler
from sklearn.svm import SVC

SAMPLE_HZ: float = 100.0
WINDOW_N: int = 250
HOP_N: int = 125
BUTTER_ORDER: int = 10
BUTTER_CUTOFF_HZ: float = 3.0
PURITY_THRESHOLD: float = 0.75

FEATURE_NAMES_21: Tuple[str, ...] = (
    # 15 Time-domain features (Sec 4.1.1)
    "E_aEz",
    "E_w",
    "var_w",
    "std_ax",
    "std_ay",
    "std_az",
    "std_aEx",
    "std_aEy",
    "std_aEz",
    "ZCR_a",
    "P_a",
    "P_aEz",
    "skew_aEz",
    "skew_w",
    "kurt_aEz",
    # 6 Frequency-domain features (Sec 4.1.1)
    "mu_fE",
    "sigma_fE",
    "Md_fE",
    "Mo_fE",
    "Mo_f",
    "kurt_fE",
)


def madgwick_project_earth_accel(
    acc: np.ndarray,
    gyro: np.ndarray,
    sample_hz: float = SAMPLE_HZ,
    beta: float = 0.041,
) -> np.ndarray:
    """Causal Madgwick IMU attitude filter (Sec 3.1-3.2, Eqs. 2-10) -> a_{E,t}."""
    n = len(acc)
    dt = 1.0 / sample_hz
    q = np.array([1.0, 0.0, 0.0, 0.0], dtype=np.float64)
    a_earth = np.zeros((n, 3), dtype=np.float64)

    for i in range(n):
        ax, ay, az = acc[i]
        gx, gy, gz = gyro[i]
        q0, q1, q2, q3 = q

        # Gyroscope quaternion derivative (Eq. 4)
        qdot0 = 0.5 * (-q1 * gx - q2 * gy - q3 * gz)
        qdot1 = 0.5 * (q0 * gx + q2 * gz - q3 * gy)
        qdot2 = 0.5 * (q0 * gy - q1 * gz + q3 * gx)
        qdot3 = 0.5 * (q0 * gz + q1 * gy - q2 * gx)

        # Accelerometer gradient descent correction (Eqs. 7-9)
        anorm = math.sqrt(ax * ax + ay * ay + az * az)
        if anorm > 1e-9:
            axn, ayn, azn = ax / anorm, ay / anorm, az / anorm
            f1 = 2.0 * (q1 * q3 - q0 * q2) - axn
            f2 = 2.0 * (q0 * q1 + q2 * q3) - ayn
            f3 = 2.0 * (0.5 - q1 * q1 - q2 * q2) - azn
            s0 = -2.0 * q2 * f1 + 2.0 * q1 * f2
            s1 = 2.0 * q3 * f1 + 2.0 * q0 * f2 - 4.0 * q1 * f3
            s2 = -2.0 * q0 * f1 + 2.0 * q3 * f2 - 4.0 * q2 * f3
            s3 = 2.0 * q1 * f1 + 2.0 * q2 * f2
            snorm = math.sqrt(s0 * s0 + s1 * s1 + s2 * s2 + s3 * s3)
            if snorm > 1e-12:
                qdot0 -= beta * (s0 / snorm)
                qdot1 -= beta * (s1 / snorm)
                qdot2 -= beta * (s2 / snorm)
                qdot3 -= beta * (s3 / snorm)

        q = np.array([q0 + qdot0 * dt, q1 + qdot1 * dt, q2 + qdot2 * dt, q3 + qdot3 * dt])
        qn = np.linalg.norm(q)
        if qn > 1e-12:
            q /= qn

        # Project a_t into Earth frame: q * [0, ax, ay, az] * q* (Eq. 10)
        q0, q1, q2, q3 = q
        rx = (1 - 2 * (q2 * q2 + q3 * q3)) * ax + 2 * (q1 * q2 - q0 * q3) * ay + 2 * (q1 * q3 + q0 * q2) * az
        ry = 2 * (q1 * q2 + q0 * q3) * ax + (1 - 2 * (q1 * q1 + q3 * q3)) * ay + 2 * (q2 * q3 - q0 * q1) * az
        rz = 2 * (q1 * q3 - q0 * q2) * ax + 2 * (q2 * q3 + q0 * q1) * ay + (1 - 2 * (q1 * q1 + q2 * q2)) * az
        a_earth[i] = (rx, ry, rz)

    return a_earth


def preprocess_p17_9d(
    acc: np.ndarray,
    gyro: np.ndarray,
    *,
    acc_earth: Optional[np.ndarray] = None,
    sample_hz: float = SAMPLE_HZ,
) -> np.ndarray:
    """Casado et al. (2020) Section 3.3 preprocessing (Eqs. 11-12).

    1. Build 9D time series s_t = [a_t, a_{E,t}, w_t].
    2. Apply 10th-order causal Butterworth low-pass filter at 3 Hz.
    3. Apply causal N=250 moving-average DC-bias removal (Eq. 12).
    """
    if acc_earth is None:
        acc_earth = madgwick_project_earth_accel(acc, gyro, sample_hz=sample_hz)

    s9 = np.hstack([acc, acc_earth, gyro]).astype(np.float64)
    sos = signal.butter(BUTTER_ORDER, BUTTER_CUTOFF_HZ, btype="low", fs=sample_hz, output="sos")
    filtered = signal.sosfilt(sos, s9, axis=0)

    # Causal moving-average DC-bias removal (Eq. 12): mean of previous N=250 samples
    n = len(filtered)
    cumsum = np.vstack([np.zeros((1, 9), dtype=np.float64), np.cumsum(filtered, axis=0)])
    centered = np.empty_like(filtered)
    for t in range(n):
        lo = max(0, t - WINDOW_N)
        cnt = max(1, t - lo)
        mean_prev = (cumsum[t] - cumsum[lo]) / cnt if t > 0 else filtered[0]
        centered[t] = filtered[t] - mean_prev
    return centered


def _count_local_maxima(x: np.ndarray) -> float:
    if len(x) < 3:
        return 0.0
    return float(np.sum((x[1:-1] > x[:-2]) & (x[1:-1] >= x[2:])))


def _safe_skew(x: np.ndarray) -> float:
    if np.std(x) < 1e-12:
        return 0.0
    val = float(stats.skew(x, bias=False))
    return val if math.isfinite(val) else 0.0


def _safe_kurtosis(x: np.ndarray) -> float:
    if np.std(x) < 1e-12:
        return 0.0
    val = float(stats.kurtosis(x, bias=False))
    return val if math.isfinite(val) else 0.0


def extract_p17_21_features(win_9d: np.ndarray, sample_hz: float = SAMPLE_HZ) -> np.ndarray:
    """Extract the exact 21 RFE+CFS features from Casado et al. (2020) Sec 4.1.1."""
    ax, ay, az = win_9d[:, 0], win_9d[:, 1], win_9d[:, 2]
    aex, aey, aez = win_9d[:, 3], win_9d[:, 4], win_9d[:, 5]
    wx, wy, wz = win_9d[:, 6], win_9d[:, 7], win_9d[:, 8]

    a_norm = np.sqrt(ax * ax + ay * ay + az * az)
    w_norm = np.sqrt(wx * wx + wy * wy + wz * wz)

    # Time-domain (15 features)
    e_aez = float(np.mean(np.abs(aez)))
    e_w = float(np.mean(w_norm))
    var_w = float(np.var(w_norm))
    std_ax, std_ay, std_az = float(np.std(ax)), float(np.std(ay)), float(np.std(az))
    std_aex, std_aey, std_aez = float(np.std(aex)), float(np.std(aey)), float(np.std(aez))

    # Zero-crossing rate of centered acceleration norm (Eqs. 16-18)
    a_norm_c = a_norm - np.mean(a_norm)
    signs = (a_norm_c >= 0.0).astype(np.float64)
    zcr_a = float(0.5 * np.mean(np.abs(np.diff(signs))))

    p_a = _count_local_maxima(a_norm)
    p_aez = _count_local_maxima(aez)
    skew_aez = _safe_skew(aez)
    skew_w = _safe_skew(w_norm)
    kurt_aez = _safe_kurtosis(aez)

    # Frequency-domain (6 features) via rFFT
    freqs = np.fft.rfftfreq(len(win_9d), d=1.0 / sample_hz)
    spec_aez = np.abs(np.fft.rfft(aez))
    spec_a = np.abs(np.fft.rfft(a_norm_c))

    # Exclude DC bin 0 for spectral distribution
    f_ac = freqs[1:]
    p_e = spec_aez[1:]
    p_a_s = spec_a[1:]
    sum_pe = float(np.sum(p_e))
    if sum_pe > 1e-12:
        w_prob = p_e / sum_pe
        mu_fe = float(np.sum(f_ac * w_prob))
        sigma_fe = float(np.sqrt(np.sum(((f_ac - mu_fe) ** 2) * w_prob)))
        cdf = np.cumsum(w_prob)
        md_fe = float(f_ac[int(np.searchsorted(cdf, 0.5))])
        mo_fe = float(f_ac[int(np.argmax(p_e))])
        kurt_fe = _safe_kurtosis(p_e)
    else:
        mu_fe = sigma_fe = md_fe = mo_fe = kurt_fe = 0.0

    mo_f = float(f_ac[int(np.argmax(p_a_s))]) if float(np.sum(p_a_s)) > 1e-12 else 0.0

    return np.array(
        [
            e_aez, e_w, var_w,
            std_ax, std_ay, std_az,
            std_aex, std_aey, std_aez,
            zcr_a, p_a, p_aez,
            skew_aez, skew_w, kurt_aez,
            mu_fe, sigma_fe, md_fe, mo_fe, mo_f, kurt_fe,
        ],
        dtype=np.float64,
    )


def build_p17_rf_original(random_state: int = 42) -> RandomForestClassifier:
    """Casado et al. (2020) Sec 5.2.1 optimal RF: 400 trees, min_samples_leaf=1."""
    return RandomForestClassifier(
        n_estimators=400,
        min_samples_leaf=1,
        random_state=random_state,
        n_jobs=-1,
    )


def build_p17_svm_rbf(random_state: int = 42) -> Pipeline:
    """Casado et al. (2020) Sec 5.2.1 RBF SVM comparator."""
    return Pipeline(
        [
            ("scaler", StandardScaler()),
            ("svm", SVC(kernel="rbf", probability=True, random_state=random_state)),
        ]
    )


def build_c1_aetron_lightweight(random_state: int = 42) -> RandomForestClassifier:
    """C1_AETRON_ADAPT: Lightweight mobile RF (40 trees, max_depth=10)."""
    return RandomForestClassifier(
        n_estimators=40,
        max_depth=10,
        min_samples_leaf=2,
        random_state=random_state,
        n_jobs=-1,
    )
