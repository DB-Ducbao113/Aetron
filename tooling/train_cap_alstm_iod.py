#!/usr/bin/env python3
"""
CAP-ALSTM Indoor/Outdoor Detection Training, Exact Shapley (Eq. 6) & Validation Suite

Faithful implementation of:
  Bakirtzis, Qiu, Wassell, Fiore, & Zhang (2022),
  "Deep Learning-based Multivariate Time Series Classification for Indoor/Outdoor Detection",
  IEEE Internet of Things Journal, DOI: 10.1109/JIOT.2022.3190555.

Dataset:
  Cambridge CIOD (Bakirtzis et al. 2022, DOI: 10.17863/CAM.82668, CC BY-NC-SA 4.0)
  Strict canonical session split:
    - Train:    Sessions 00..59 (60 sessions; outlier clip + min-max scaler fit ONLY here)
    - Val:      Sessions 60..71 (12 sessions; early stopping, w selection, threshold & HMM tuning)
    - Held-Out: Sessions 72..84 (13 sessions, 201,731 epochs; untouched until final evaluation)

Target convention (aligned with Aetron IOD subsystem):
  y = 1.0 -> Outdoor (CIOD IO == 0.0)
  y = 0.0 -> Indoor  (CIOD IO == 1.0)
"""

import argparse
import csv
import hashlib
import json
import math
import os
import random
import time
from typing import Dict, List, Optional, Sequence, Tuple

import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F
from torch.utils.data import DataLoader, TensorDataset

ALL_CIOD_FEATURES = ["RSRP", "RSRQ", "Light", "Mag", "Acc", "Sound", "Proximity", "Daytime"]

FEATURE_PRESETS: Dict[str, List[str]] = {
    "8ch_full": ["RSRP", "RSRQ", "Light", "Mag", "Acc", "Sound", "Proximity", "Daytime"],
    "7ch_nosound": ["RSRP", "RSRQ", "Light", "Mag", "Acc", "Proximity", "Daytime"],
    "6ch_android_motionfree": ["RSRP", "RSRQ", "Light", "Mag", "Proximity", "Daytime"],
    "4ch_mobile": ["Light", "Mag", "Acc", "Daytime"],
    "3ch_mobile_motionfree": ["Light", "Mag", "Daytime"],
    "3ch_ios_lightfree": ["Mag", "Acc", "Daytime"],
    "2ch_ios_motionfree": ["Mag", "Daytime"],
}


def set_seed(seed: int = 42) -> None:
    random.seed(seed)
    np.random.seed(seed)
    torch.manual_seed(seed)
    if torch.cuda.is_available():
        torch.cuda.manual_seed_all(seed)


def get_device(prefer_mps: bool = True) -> torch.device:
    if torch.cuda.is_available():
        return torch.device("cuda")
    if prefer_mps and torch.backends.mps.is_available():
        return torch.device("mps")
    return torch.device("cpu")


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def load_ciod_sessions(csv_path: str) -> List[Dict[str, np.ndarray]]:
    """Parses CIOD CSV into 85 isolated sessions preserving exact sequence boundaries."""
    if not os.path.exists(csv_path):
        raise FileNotFoundError(f"CIOD CSV not found: {csv_path}")

    sessions: List[Dict[str, np.ndarray]] = []
    cur_x: List[List[float]] = []
    cur_y: List[float] = []

    with open(csv_path, "r", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row in reader:
            if row["New_Recording"].strip() == "1" and len(cur_x) > 0:
                sessions.append({
                    "x": np.array(cur_x, dtype=np.float32),
                    "y": np.array(cur_y, dtype=np.float32),
                })
                cur_x, cur_y = [], []
            cur_x.append([float(row[c]) for c in ALL_CIOD_FEATURES])
            cur_y.append(1.0 if float(row["IO"]) == 0.0 else 0.0)

    if len(cur_x) > 0:
        sessions.append({
            "x": np.array(cur_x, dtype=np.float32),
            "y": np.array(cur_y, dtype=np.float32),
        })
    return sessions


def fit_train_scaler(
    train_sessions: Sequence[Dict[str, np.ndarray]],
    feature_indices: Sequence[int],
    clip_top_1pct: bool = True,
) -> Dict[str, List[float]]:
    """
    Fits outlier upper-clip (99th percentile, Section III-A of Bakirtzis 2022)
    and Min-Max [0, 1] normalization strictly on training sessions.
    Binary indicators (Daytime, Proximity if 2-valued) remain in [0, 1].
    """
    train_mat = np.concatenate([s["x"][:, feature_indices] for s in train_sessions], axis=0)
    clip_hi = np.max(train_mat, axis=0).astype(np.float64)
    if clip_top_1pct:
        for j, col_idx in enumerate(feature_indices):
            col_name = ALL_CIOD_FEATURES[col_idx]
            if col_name in ("Daytime", "Proximity"):
                continue
            clip_hi[j] = float(np.percentile(train_mat[:, j], 99.0))
    clipped = np.minimum(train_mat.astype(np.float64), clip_hi)
    f_min = np.min(clipped, axis=0)
    f_max = np.max(clipped, axis=0)
    f_range = np.where((f_max - f_min) > 1e-8, f_max - f_min, 1.0)
    return {
        "features": [ALL_CIOD_FEATURES[i] for i in feature_indices],
        "feature_indices": list(feature_indices),
        "clip_top_1pct": clip_top_1pct,
        "clip_hi": clip_hi.tolist(),
        "min": f_min.tolist(),
        "range": f_range.tolist(),
    }


def transform_session(
    x_full: np.ndarray,
    scaler: Dict[str, List[float]],
) -> np.ndarray:
    idx = scaler["feature_indices"]
    clip_hi = np.array(scaler["clip_hi"], dtype=np.float32)
    f_min = np.array(scaler["min"], dtype=np.float32)
    f_range = np.array(scaler["range"], dtype=np.float32)
    x = x_full[:, idx].astype(np.float32)
    x = np.minimum(x, clip_hi)
    x = (x - f_min) / f_range
    return np.clip(x, 0.0, 1.0)


def build_causal_windows_for_session(
    x_norm: np.ndarray,
    y: np.ndarray,
    window_size: int,
    stride: int = 1,
    prefix_pad: bool = True,
) -> Tuple[np.ndarray, np.ndarray]:
    """
    Constructs causal sliding windows X[t] = x[t - w + 1 : t + 1].
    If prefix_pad=True, pads the beginning of the session by repeating x[0]
    so every single epoch t in [0..n-1] gets a causal prediction (matching Aetron
    uncapped 201,731-row protocol). If prefix_pad=False, emits only t >= w - 1.
    """
    n, m = x_norm.shape
    if prefix_pad:
        pad = np.repeat(x_norm[:1], window_size - 1, axis=0)
        x_padded = np.concatenate([pad, x_norm], axis=0)
        idx = np.arange(0, n, stride)
        # sliding_window_view shape: (n, window_size, m)
        views = np.lib.stride_tricks.sliding_window_view(x_padded, window_size, axis=0)
        # sliding_window_view puts window axis at the end: (n, m, w) -> transpose to (n, w, m)
        windows = np.transpose(views[idx], (0, 2, 1)).copy()
        labels = y[idx].copy()
        return windows, labels
    else:
        if n < window_size:
            return np.zeros((0, window_size, m), dtype=np.float32), np.zeros((0,), dtype=np.float32)
        views = np.lib.stride_tricks.sliding_window_view(x_norm, window_size, axis=0)
        idx = np.arange(0, views.shape[0], stride)
        windows = np.transpose(views[idx], (0, 2, 1)).copy()
        labels = y[window_size - 1 + idx].copy()
        return windows, labels


class CapAlstmNet(nn.Module):
    """
    CAP-ALSTM: Convolutional Atrous Spatial Pyramid Pooling Attention LSTM
    Exact architecture from Bakirtzis et al., IEEE IoT J 2022 (Section III-C, Fig. 3-4, IV-A, IV-C).

    - Block 1: Conv1d(M -> 32, k=3, pad=1, ReLU) -> Conv1d(32 -> 64, k=3, pad=1, ReLU)
               + MaxPool1d(2) x num_pools (0 for w<=12, 1 for w=25, 2 for w=50)
    - Block 2 (ASPP): 4 parallel Conv1d(64 -> 64, k=3, dilation=r, pad=r, ReLU) for r in [1,2,3,4]
                      -> Concatenate(256) -> Conv1d(256 -> 32, k=1, ReLU)
    - Block 3 (ALSTM): LSTM1(32 -> 32, return_sequences=True)
                       -> Intermediate Bahdanau Self-Attention:
                          e_{t,j} = v_a^T tanh(W_a h'_{t-1} + U_a h_j + b_a)
                          a_{t,j} = softmax_j(e_{t,j}), ec_t = sum_j a_{t,j} h_j
                       -> LSTMCell2(32 -> 32) over t=1..T
    - Block 4 (MLP): Linear(32 -> 32, ReLU) -> Linear(32 -> 1) [logit; Sigmoid applied at inference]
    """

    def __init__(self, in_features: int, window_size: int):
        super().__init__()
        self.in_features = in_features
        self.window_size = window_size
        if window_size <= 12:
            self.num_pools = 0
        elif window_size <= 30:
            self.num_pools = 1
        else:
            self.num_pools = 2

        # Block 1
        self.conv1 = nn.Conv1d(in_features, 32, kernel_size=3, padding=1)
        self.conv2 = nn.Conv1d(32, 64, kernel_size=3, padding=1)
        self.pool = nn.MaxPool1d(kernel_size=2)

        # Block 2: ASPP (r = 1, 2, 3, 4)
        self.aspp1 = nn.Conv1d(64, 64, kernel_size=3, padding=1, dilation=1)
        self.aspp2 = nn.Conv1d(64, 64, kernel_size=3, padding=2, dilation=2)
        self.aspp3 = nn.Conv1d(64, 64, kernel_size=3, padding=3, dilation=3)
        self.aspp4 = nn.Conv1d(64, 64, kernel_size=3, padding=4, dilation=4)
        self.aspp_fuse = nn.Conv1d(256, 32, kernel_size=1)

        # Block 3: 2-layer LSTM with Bahdanau intermediate self-attention (32 units)
        self.lstm1 = nn.LSTM(input_size=32, hidden_size=32, batch_first=True)
        self.attn_w = nn.Linear(32, 32, bias=True)   # W_a * h'_{t-1} + b_a
        self.attn_u = nn.Linear(32, 32, bias=False)  # U_a * h_j
        self.attn_v = nn.Linear(32, 1, bias=False)   # v_a^T * tanh(...)
        self.lstm2_cell = nn.LSTMCell(input_size=32, hidden_size=32)

        # Block 4: MLP
        self.dense1 = nn.Linear(32, 32)
        self.out = nn.Linear(32, 1)

    def forward_logits(self, x: torch.Tensor) -> torch.Tensor:
        # x: (B, W, M) -> (B, M, W)
        h = x.transpose(1, 2)
        h = F.relu(self.conv1(h))
        if self.num_pools >= 1:
            h = self.pool(h)
        h = F.relu(self.conv2(h))
        if self.num_pools >= 2:
            h = self.pool(h)

        # ASPP
        a1 = F.relu(self.aspp1(h))
        a2 = F.relu(self.aspp2(h))
        a3 = F.relu(self.aspp3(h))
        a4 = F.relu(self.aspp4(h))
        h = torch.cat([a1, a2, a3, a4], dim=1)
        h = F.relu(self.aspp_fuse(h))  # (B, 32, T)

        # LSTM 1
        seq = h.transpose(1, 2)  # (B, T, 32)
        h_enc, _ = self.lstm1(seq)  # (B, T, 32)
        uh = self.attn_u(h_enc)     # (B, T, 32)

        # LSTM 2 with Bahdanau intermediate self-attention
        bsz, seq_len, _ = h_enc.shape
        h_dec = torch.zeros(bsz, 32, device=x.device, dtype=x.dtype)
        c_dec = torch.zeros(bsz, 32, device=x.device, dtype=x.dtype)
        for _ in range(seq_len):
            wh = self.attn_w(h_dec).unsqueeze(1)          # (B, 1, 32)
            scores = self.attn_v(torch.tanh(wh + uh))     # (B, T, 1)
            alpha = F.softmax(scores, dim=1)              # (B, T, 1)
            context = torch.sum(alpha * h_enc, dim=1)     # (B, 32)
            h_dec, c_dec = self.lstm2_cell(context, (h_dec, c_dec))

        z = F.relu(self.dense1(h_dec))
        return self.out(z).squeeze(1)

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        return torch.sigmoid(self.forward_logits(x))


def causal_hmm_forward(p_out: np.ndarray, p_stay_in: float, p_stay_out: float) -> np.ndarray:
    """Causal 2-state HMM forward filter (Zhu et al. 2019, Sensors 19(4), 786)."""
    n = len(p_out)
    post = np.empty(n, dtype=np.float64)
    a_in = 0.5
    a_out = 0.5
    for t in range(n):
        b_out = min(max(float(p_out[t]), 1e-4), 1.0 - 1e-4)
        b_in = 1.0 - b_out
        p_in = a_in * p_stay_in + a_out * (1.0 - p_stay_out)
        p_o = a_in * (1.0 - p_stay_in) + a_out * p_stay_out
        a_in = p_in * b_in
        a_out = p_o * b_out
        norm = a_in + a_out
        a_in /= norm
        a_out /= norm
        post[t] = a_out
    return post


def compute_transition_delays(
    y_true_sessions: Sequence[np.ndarray],
    y_pred_sessions: Sequence[np.ndarray],
) -> Dict[str, Optional[float]]:
    """
    Computes environment transition detection delay d (seconds) per Bakirtzis 2022 Section IV-A:
    for each true transition at index t_gt in a session, measures the delay until the predicted
    label matches the new post-transition class (causal forward search within session).
    """
    delays: List[int] = []
    missed = 0
    total_trans = 0
    for yt, yp in zip(y_true_sessions, y_pred_sessions):
        change_idx = np.where(yt[1:] != yt[:-1])[0] + 1
        for idx in change_idx:
            total_trans += 1
            target_cls = yp_target = int(yt[idx])
            # end of current ground-truth segment
            next_changes = change_idx[change_idx > idx]
            seg_end = int(next_changes[0]) if len(next_changes) > 0 else len(yt)
            matched = np.where(yp[idx:seg_end] == target_cls)[0]
            if len(matched) > 0:
                delays.append(int(matched[0]))
            else:
                missed += 1
    if len(delays) == 0:
        return {"total_transitions": total_trans, "detected": 0, "missed": missed, "mean_s": None, "std_s": None, "median_s": None}
    arr = np.array(delays, dtype=np.float64)
    return {
        "total_transitions": total_trans,
        "detected": len(delays),
        "missed": missed,
        "mean_s": float(np.mean(arr)),
        "std_s": float(np.std(arr)),
        "median_s": float(np.median(arr)),
    }


def compute_metrics(y_true: np.ndarray, y_pred: np.ndarray) -> Dict[str, float]:
    tp_out = int(np.sum((y_true == 1) & (y_pred == 1)))
    tn_in = int(np.sum((y_true == 0) & (y_pred == 0)))
    fp_out = int(np.sum((y_true == 0) & (y_pred == 1)))
    fn_out = int(np.sum((y_true == 1) & (y_pred == 0)))
    total = len(y_true)
    acc = (tp_out + tn_in) / max(total, 1)
    prec_out = tp_out / max(tp_out + fp_out, 1)
    rec_out = tp_out / max(tp_out + fn_out, 1)
    f1_out = 2 * prec_out * rec_out / max(prec_out + rec_out, 1e-12)
    prec_in = tn_in / max(tn_in + fn_out, 1)
    rec_in = tn_in / max(tn_in + fp_out, 1)
    f1_in = 2 * prec_in * rec_in / max(prec_in + rec_in, 1e-12)
    macro_f1 = 0.5 * (f1_in + f1_out)
    return {
        "samples": total,
        "accuracy": float(acc),
        "macro_f1": float(macro_f1),
        "indoor_f1": float(f1_in),
        "outdoor_f1": float(f1_out),
        "indoor_recall": float(rec_in),
        "indoor_precision": float(prec_in),
        "outdoor_recall": float(rec_out),
        "outdoor_precision": float(prec_out),
        "tp_out": tp_out,
        "tn_in": tn_in,
        "fp_out": fp_out,
        "fn_out": fn_out,
    }


@torch.no_grad()
def predict_sessions(
    model: CapAlstmNet,
    sessions_norm: Sequence[np.ndarray],
    sessions_y: Sequence[np.ndarray],
    window_size: int,
    device: torch.device,
    prefix_pad: bool = True,
    batch_size: int = 2048,
) -> Tuple[List[np.ndarray], List[np.ndarray]]:
    model.eval()
    prob_list: List[np.ndarray] = []
    gt_list: List[np.ndarray] = []
    for xn, y in zip(sessions_norm, sessions_y):
        wins, ys = build_causal_windows_for_session(xn, y, window_size, stride=1, prefix_pad=prefix_pad)
        if len(wins) == 0:
            prob_list.append(np.zeros((0,), dtype=np.float32))
            gt_list.append(np.zeros((0,), dtype=np.float32))
            continue
        preds = []
        for s in range(0, len(wins), batch_size):
            xb = torch.from_numpy(wins[s : s + batch_size]).to(device)
            p = model(xb).cpu().numpy()
            preds.append(p)
        prob_list.append(np.concatenate(preds, axis=0))
        gt_list.append(ys)
    return prob_list, gt_list


def tune_on_validation(
    val_probs: Sequence[np.ndarray],
    val_gts: Sequence[np.ndarray],
) -> Dict[str, float]:
    """Selects optimal threshold & Causal HMM transition stay probabilities ONLY on Validation."""
    y_val = np.concatenate(val_gts).astype(int)
    p_val_raw = np.concatenate(val_probs)

    best_raw_th = 0.5
    best_raw_f1 = -1.0
    for th in np.linspace(0.25, 0.75, 21):
        mf1 = compute_metrics(y_val, (p_val_raw >= th).astype(int))["macro_f1"]
        if mf1 > best_raw_f1:
            best_raw_f1 = mf1
            best_raw_th = float(th)

    best_hmm = {"p_stay_in": 0.98, "p_stay_out": 0.98, "threshold": 0.5, "val_macro_f1": -1.0}
    for p_stay in (0.90, 0.95, 0.98, 0.99, 0.995):
        p_hmm = np.concatenate([causal_hmm_forward(p, p_stay, p_stay) for p in val_probs])
        for th in np.linspace(0.25, 0.75, 21):
            mf1 = compute_metrics(y_val, (p_hmm >= th).astype(int))["macro_f1"]
            if mf1 > best_hmm["val_macro_f1"]:
                best_hmm = {
                    "p_stay_in": float(p_stay),
                    "p_stay_out": float(p_stay),
                    "threshold": float(th),
                    "val_macro_f1": float(mf1),
                }
    return {
        "raw_threshold": best_raw_th,
        "raw_val_macro_f1": float(best_raw_f1),
        "raw_val_macro_f1_at_05": float(compute_metrics(y_val, (p_val_raw >= 0.5).astype(int))["macro_f1"]),
        **best_hmm,
    }


@torch.no_grad()
def compute_exact_shapley(
    model: CapAlstmNet,
    train_norm: Sequence[np.ndarray],
    val_norm: Sequence[np.ndarray],
    val_gts: Sequence[np.ndarray],
    window_size: int,
    feature_names: Sequence[str],
    device: torch.device,
    n_eval: int = 256,
    n_bg: int = 16,
    seed: int = 42,
) -> Dict[str, float]:
    """
    Exact Shapley Values per Eq. (6) of Bakirtzis et al. (2022):
      phi_i(f, x) = sum_{z' subset x' \\ {i}} [|z'|!(M-|z'|-1)!/M!] * [f(z') - f(z'\\i)]
    For M <= 8, 2^M <= 256 coalitions is evaluated exhaustively (zero approximation).
    Absent features are replaced with random windows drawn from the Train set (Section III-D, p. 7).
    """
    rng = np.random.default_rng(seed)
    m = len(feature_names)
    assert m <= 8, "Exact 2^M Shapley intended for M <= 8"

    # Build background pool from train & evaluation pool from validation
    bg_wins = []
    for xn in train_norm[:20]:
        w, _ = build_causal_windows_for_session(xn, np.zeros(len(xn), dtype=np.float32), window_size, stride=50, prefix_pad=False)
        if len(w) > 0:
            bg_wins.append(w)
    bg_pool = np.concatenate(bg_wins, axis=0)
    bg_samples = bg_pool[rng.choice(len(bg_pool), size=min(n_bg, len(bg_pool)), replace=False)]  # (B_bg, W, M)

    ev_wins = []
    for xn, y in zip(val_norm, val_gts):
        w, _ = build_causal_windows_for_session(xn, y, window_size, stride=30, prefix_pad=False)
        if len(w) > 0:
            ev_wins.append(w)
    ev_pool = np.concatenate(ev_wins, axis=0)
    ev_samples = ev_pool[rng.choice(len(ev_pool), size=min(n_eval, len(ev_pool)), replace=False)]  # (N_ev, W, M)

    model.eval()
    n_c = 1 << m
    # Precompute f(coalition) averaged over background for all 2^M coalitions and all n_eval samples
    coal_preds = np.zeros((n_c, len(ev_samples)), dtype=np.float64)
    ev_t = torch.from_numpy(ev_samples).to(device)      # (N_ev, W, M)
    bg_t = torch.from_numpy(bg_samples).to(device)      # (B_bg, W, M)

    for mask_int in range(n_c):
        mask = torch.tensor([(mask_int >> j) & 1 for j in range(m)], device=device, dtype=torch.bool)
        # Mix ev_t (where mask=1) and bg_t (where mask=0) -> (N_ev, B_bg, W, M)
        acc = torch.zeros(len(ev_samples), device=device, dtype=torch.float32)
        for b_idx in range(len(bg_samples)):
            mixed = torch.where(mask.view(1, 1, m), ev_t, bg_t[b_idx : b_idx + 1])
            acc += model(mixed)
        coal_preds[mask_int] = (acc / len(bg_samples)).cpu().numpy()

    contributions = shapley_contributions(coal_preds)
    return dict(zip(feature_names, map(float, np.mean(np.abs(contributions), axis=1))))


def shapley_contributions(coalition_predictions: np.ndarray) -> np.ndarray:
    """Apply Eq. 6 to predictions indexed by each feature bit mask."""
    coalitions, samples = coalition_predictions.shape
    m = coalitions.bit_length() - 1
    if m < 1 or (1 << m) != coalitions:
        raise ValueError("Expected all 2**features coalition predictions")
    fact = [math.factorial(k) for k in range(m + 1)]
    contributions = np.zeros((m, samples), dtype=np.float64)
    for i in range(m):
        bit = 1 << i
        for mask_int in range(coalitions):
            if mask_int & bit:
                continue
            s_size = mask_int.bit_count()
            weight = (fact[s_size] * fact[m - s_size - 1]) / fact[m]
            contributions[i] += weight * (
                coalition_predictions[mask_int | bit] - coalition_predictions[mask_int]
            )
    return contributions


def export_model_json(
    model: CapAlstmNet,
    scaler: Dict,
    val_tuning: Dict,
    meta: Dict,
    out_path: str,
) -> None:
    sd = model.cpu().state_dict()
    payload = {
        "architecture": "CAP-ALSTM (Bakirtzis et al., IEEE IoT J 2022, DOI: 10.1109/JIOT.2022.3190555)",
        "in_features": model.in_features,
        "window_size": model.window_size,
        "num_pools": model.num_pools,
        "target_convention": "P(Outdoor) where CIOD IO==0.0 is 1.0 (Outdoor) and IO==1.0 is 0.0 (Indoor)",
        "scaler": scaler,
        "validation_tuning": val_tuning,
        "metadata": meta,
        "weights": {
            "conv1_w": sd["conv1.weight"].numpy().tolist(),
            "conv1_b": sd["conv1.bias"].numpy().tolist(),
            "conv2_w": sd["conv2.weight"].numpy().tolist(),
            "conv2_b": sd["conv2.bias"].numpy().tolist(),
            "aspp1_w": sd["aspp1.weight"].numpy().tolist(),
            "aspp1_b": sd["aspp1.bias"].numpy().tolist(),
            "aspp2_w": sd["aspp2.weight"].numpy().tolist(),
            "aspp2_b": sd["aspp2.bias"].numpy().tolist(),
            "aspp3_w": sd["aspp3.weight"].numpy().tolist(),
            "aspp3_b": sd["aspp3.bias"].numpy().tolist(),
            "aspp4_w": sd["aspp4.weight"].numpy().tolist(),
            "aspp4_b": sd["aspp4.bias"].numpy().tolist(),
            "aspp_fuse_w": sd["aspp_fuse.weight"].numpy().tolist(),
            "aspp_fuse_b": sd["aspp_fuse.bias"].numpy().tolist(),
            "lstm1_w_ih": sd["lstm1.weight_ih_l0"].numpy().tolist(),
            "lstm1_w_hh": sd["lstm1.weight_hh_l0"].numpy().tolist(),
            "lstm1_b_ih": sd["lstm1.bias_ih_l0"].numpy().tolist(),
            "lstm1_b_hh": sd["lstm1.bias_hh_l0"].numpy().tolist(),
            "attn_w_w": sd["attn_w.weight"].numpy().tolist(),
            "attn_w_b": sd["attn_w.bias"].numpy().tolist(),
            "attn_u_w": sd["attn_u.weight"].numpy().tolist(),
            "attn_v_w": sd["attn_v.weight"].numpy().tolist(),
            "lstm2_w_ih": sd["lstm2_cell.weight_ih"].numpy().tolist(),
            "lstm2_w_hh": sd["lstm2_cell.weight_hh"].numpy().tolist(),
            "lstm2_b_ih": sd["lstm2_cell.bias_ih"].numpy().tolist(),
            "lstm2_b_hh": sd["lstm2_cell.bias_hh"].numpy().tolist(),
            "dense1_w": sd["dense1.weight"].numpy().tolist(),
            "dense1_b": sd["dense1.bias"].numpy().tolist(),
            "out_w": sd["out.weight"].numpy().squeeze(0).tolist(),
            "out_b": float(sd["out.bias"].numpy()[0]),
        },
    }
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(payload, f)


def train_and_evaluate(
    sessions: Sequence[Dict[str, np.ndarray]],
    preset_name: str,
    window_size: int,
    train_stride: int,
    epochs: int,
    patience: int,
    batch_size: int,
    lr: float,
    weighted_bce: bool,
    clip_top_1pct: bool,
    seed: int,
    out_dir: str,
    run_shap: bool = False,
) -> Dict:
    set_seed(seed)
    device = get_device()
    feat_names = FEATURE_PRESETS[preset_name]
    feat_idx = [ALL_CIOD_FEATURES.index(c) for c in feat_names]

    train_sess = sessions[0:60]
    val_sess = sessions[60:72]
    test_sess = sessions[72:85]

    scaler = fit_train_scaler(train_sess, feat_idx, clip_top_1pct=clip_top_1pct)
    train_norm = [transform_session(s["x"], scaler) for s in train_sess]
    val_norm = [transform_session(s["x"], scaler) for s in val_sess]
    test_norm = [transform_session(s["x"], scaler) for s in test_sess]

    # Build train windows
    tr_wins, tr_ys = [], []
    for xn, s in zip(train_norm, train_sess):
        w, y = build_causal_windows_for_session(xn, s["y"], window_size, stride=train_stride, prefix_pad=False)
        if len(w) > 0:
            tr_wins.append(w)
            tr_ys.append(y)
    X_tr = np.concatenate(tr_wins, axis=0)
    y_tr = np.concatenate(tr_ys, axis=0)

    # Validation windows (stride=1 valid windows for early stopping)
    va_wins, va_ys = [], []
    for xn, s in zip(val_norm, val_sess):
        w, y = build_causal_windows_for_session(xn, s["y"], window_size, stride=1, prefix_pad=True)
        va_wins.append(w)
        va_ys.append(y)
    X_va = np.concatenate(va_wins, axis=0)
    y_va = np.concatenate(va_ys, axis=0)

    pos_rate = float(np.mean(y_tr))
    pos_weight_val = (1.0 - pos_rate) / max(pos_rate, 1e-6) if weighted_bce else 1.0

    model = CapAlstmNet(in_features=len(feat_idx), window_size=window_size).to(device)
    param_count = sum(p.numel() for p in model.parameters())
    optimizer = torch.optim.Adam(model.parameters(), lr=lr)
    criterion = nn.BCEWithLogitsLoss(pos_weight=torch.tensor([pos_weight_val], device=device))

    train_loader = DataLoader(
        TensorDataset(torch.from_numpy(X_tr), torch.from_numpy(y_tr)),
        batch_size=batch_size,
        shuffle=True,
        drop_last=False,
    )
    val_loader = DataLoader(
        TensorDataset(torch.from_numpy(X_va), torch.from_numpy(y_va)),
        batch_size=2048,
        shuffle=False,
    )

    best_val_f1 = -1.0
    best_state = None
    best_epoch = 0
    no_improve = 0
    t0 = time.time()

    for ep in range(1, epochs + 1):
        model.train()
        total_loss = 0.0
        for xb, yb in train_loader:
            xb = xb.to(device)
            yb = yb.to(device)
            optimizer.zero_grad()
            logits = model.forward_logits(xb)
            loss = criterion(logits, yb)
            loss.backward()
            optimizer.step()
            total_loss += float(loss.item()) * len(yb)

        model.eval()
        vp = []
        with torch.no_grad():
            for xb, _ in val_loader:
                vp.append(model(xb.to(device)).cpu().numpy())
        v_probs = np.concatenate(vp)
        val_f1 = compute_metrics(y_va.astype(int), (v_probs >= 0.5).astype(int))["macro_f1"]

        if val_f1 > best_val_f1:
            best_val_f1 = val_f1
            best_epoch = ep
            best_state = {k: v.detach().cpu().clone() for k, v in model.state_dict().items()}
            no_improve = 0
        else:
            no_improve += 1

        if ep == 1 or ep % 5 == 0 or no_improve == 0:
            print(
                f"  [{preset_name} w={window_size}] ep={ep:03d} loss={total_loss/len(y_tr):.4f} "
                f"val_macro_f1@0.5={val_f1*100:.2f}% best={best_val_f1*100:.2f}% (ep={best_epoch})"
            )
        if no_improve >= patience:
            print(f"  Early stopping at epoch {ep} (best_epoch={best_epoch})")
            break

    train_time_s = time.time() - t0
    assert best_state is not None
    model.load_state_dict(best_state)
    model.to(device)
    model.eval()

    # Validation tuning (strictly sessions 60..71)
    val_probs, val_gts = predict_sessions(model, val_norm, [s["y"] for s in val_sess], window_size, device, prefix_pad=True)
    val_tuning = tune_on_validation(val_probs, val_gts)

    # Optional Exact Shapley (Eq. 6) on Validation
    shap_scores = None
    if run_shap:
        shap_scores = compute_exact_shapley(
            model, train_norm, val_norm, [s["y"] for s in val_sess],
            window_size, feat_names, device, n_eval=256, n_bg=16, seed=seed,
        )

    # Frozen Evaluation on Held-Out CIOD Sessions 72..84 (prefix-padded 201,731 AND valid-only)
    test_probs_pad, test_gts_pad = predict_sessions(model, test_norm, [s["y"] for s in test_sess], window_size, device, prefix_pad=True)
    test_probs_val, test_gts_val = predict_sessions(model, test_norm, [s["y"] for s in test_sess], window_size, device, prefix_pad=False)

    y_te_pad = np.concatenate(test_gts_pad).astype(int)
    p_te_pad = np.concatenate(test_probs_pad)
    y_te_val = np.concatenate(test_gts_val).astype(int)
    p_te_val = np.concatenate(test_probs_val)

    raw_05_metrics = compute_metrics(y_te_pad, (p_te_pad >= 0.5).astype(int))
    raw_th_metrics = compute_metrics(y_te_pad, (p_te_pad >= val_tuning["raw_threshold"]).astype(int))

    p_hmm_pad_list = [causal_hmm_forward(p, val_tuning["p_stay_in"], val_tuning["p_stay_out"]) for p in test_probs_pad]
    p_hmm_pad = np.concatenate(p_hmm_pad_list)
    hmm_metrics = compute_metrics(y_te_pad, (p_hmm_pad >= val_tuning["threshold"]).astype(int))

    valid_05_metrics = compute_metrics(y_te_val, (p_te_val >= 0.5).astype(int))

    delay_raw = compute_transition_delays(
        [g.astype(int) for g in test_gts_pad],
        [(p >= val_tuning["raw_threshold"]).astype(int) for p in test_probs_pad],
    )
    delay_hmm = compute_transition_delays(
        [g.astype(int) for g in test_gts_pad],
        [(p >= val_tuning["threshold"]).astype(int) for p in p_hmm_pad_list],
    )

    # Latency benchmark on CPU (single window)
    model_cpu = model.cpu().eval()
    sample_x = torch.from_numpy(X_va[:1])
    with torch.no_grad():
        for _ in range(10):
            _ = model_cpu(sample_x)
        t_lat = time.perf_counter()
        for _ in range(200):
            _ = model_cpu(sample_x)
        single_ms = (time.perf_counter() - t_lat) * 1000.0 / 200.0

    tag = f"cap_alstm_{preset_name}_w{window_size}_{'wbce' if weighted_bce else 'bce'}"
    meta = {
        "tag": tag,
        "preset": preset_name,
        "features": feat_names,
        "window_size": window_size,
        "train_stride": train_stride,
        "weighted_bce": weighted_bce,
        "pos_weight": pos_weight_val,
        "clip_top_1pct": clip_top_1pct,
        "param_count": param_count,
        "best_epoch": best_epoch,
        "train_time_sec": round(train_time_s, 2),
        "single_pred_cpu_ms": round(single_ms, 3),
        "shapley_abs_mean": shap_scores,
        "test_201k_raw_05": raw_05_metrics,
        "test_201k_raw_valth": raw_th_metrics,
        "test_201k_hmm_valth": hmm_metrics,
        "test_valid_windows_raw_05": valid_05_metrics,
        "delay_raw_valth": delay_raw,
        "delay_hmm_valth": delay_hmm,
    }

    ckpt_path = os.path.join(out_dir, f"{tag}.json")
    export_model_json(model_cpu, scaler, val_tuning, meta, ckpt_path)
    return meta


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--csv", default="/Users/baobungbu/Aetron/tooling/data/ciod/Data_Supporting_IOD_DL_MTSC_JIoT.csv")
    parser.add_argument("--preset", default="8ch_full", choices=list(FEATURE_PRESETS.keys()))
    parser.add_argument("--window", type=int, default=12)
    parser.add_argument("--stride", type=int, default=2)
    parser.add_argument("--epochs", type=int, default=35)
    parser.add_argument("--patience", type=int, default=8)
    parser.add_argument("--batch-size", type=int, default=512)
    parser.add_argument("--lr", type=float, default=1e-3)
    parser.add_argument("--weighted-bce", action="store_true")
    parser.add_argument("--no-clip", action="store_true")
    parser.add_argument("--shap", action="store_true")
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--out-dir", default="/Users/baobungbu/Aetron/tooling/data/cap_alstm_weights")
    args = parser.parse_args()

    print(f"Loading CIOD from {args.csv}...")
    sessions = load_ciod_sessions(args.csv)
    print(f"Loaded {len(sessions)} sessions. Device={get_device()}")
    meta = train_and_evaluate(
        sessions=sessions,
        preset_name=args.preset,
        window_size=args.window,
        train_stride=args.stride,
        epochs=args.epochs,
        patience=args.patience,
        batch_size=args.batch_size,
        lr=args.lr,
        weighted_bce=args.weighted_bce,
        clip_top_1pct=not args.no_clip,
        seed=args.seed,
        out_dir=args.out_dir,
        run_shap=args.shap,
    )
    print("\n=== SUMMARY ===")
    print(json.dumps(meta, indent=2))


if __name__ == "__main__":
    main()
