"""Stage A, B, and C Authorized Empirical Dev/Val Execution Runner (V2-02, V2-06, V2-07).

STRICT CUSTODY ENFORCEMENT:
  - Reads ONLY Development and Validation participants from locked manifests.
  - Protected Z3 participants are NEVER read, normalized, fitted, or scored.
  - Produces machine-readable per-participant results, participant-level
    cluster bootstrap 95% CIs, and frozen SHA-256 model/config hashes.
"""

from __future__ import annotations

import csv
import hashlib
import json
import math
import random
import time
import zipfile
from collections import defaultdict
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Tuple

import joblib
import numpy as np

from .p17_faithful_reproduction import (
    FEATURE_NAMES_21,
    HOP_N,
    PURITY_THRESHOLD,
    SAMPLE_HZ,
    WINDOW_N,
    build_c1_aetron_lightweight,
    build_p17_rf_original,
    build_p17_svm_rbf,
    extract_p17_21_features,
    preprocess_p17_9d,
)
from .p19_kang_gyro_walking import classify_kang_windows


def _parse_time_val(raw: str) -> Optional[float]:
    s = raw.strip()
    if ":" in s:
        parts = s.split(":")
        if len(parts) == 3:
            try:
                return int(parts[0]) * 3600.0 + int(parts[1]) * 60.0 + float(parts[2])
            except ValueError:
                return None
    try:
        v = float(s)
        return v if math.isfinite(v) else None
    except ValueError:
        return None


def _read_citius_csv(path: Path) -> Tuple[np.ndarray, np.ndarray]:
    """Read CiTIUS sensor CSV (global_time HH:MM:SS.mmm, local_ts, x, y, z, [norm])."""
    rows: List[Tuple[float, float, float, float, float]] = []
    with path.open("r", encoding="utf-8", errors="replace") as f:
        for row in csv.reader(f):
            if len(row) < 5:
                continue
            t = _parse_time_val(row[0])
            if t is None:
                continue
            try:
                loc = float(row[1])
                x, y, z = float(row[2]), float(row[3]), float(row[4])
            except ValueError:
                continue
            if not (math.isfinite(loc) and math.isfinite(x) and math.isfinite(y) and math.isfinite(z)):
                continue
            rows.append((t, loc, x, y, z))
    if not rows:
        return np.empty(0, dtype=np.float64), np.empty((0, 3), dtype=np.float64)
    # Sort by global_time (handling occasional out-of-order logging rows) and deduplicate strictly monotonic
    rows.sort(key=lambda r: (r[0], r[1]))
    ts: List[float] = []
    xyz: List[Tuple[float, float, float]] = []
    last_t: Optional[float] = None
    for t, _, x, y, z in rows:
        if last_t is not None and t <= last_t:
            continue
        ts.append(t)
        xyz.append((x, y, z))
        last_t = t
    return np.array(ts, dtype=np.float64), np.array(xyz, dtype=np.float64)


def _read_citius_gt_binary(path: Path) -> Tuple[np.ndarray, np.ndarray]:
    rows: List[Tuple[float, int]] = []
    with path.open("r", encoding="utf-8", errors="replace") as f:
        for row in csv.reader(f):
            if len(row) < 2:
                continue
            t = _parse_time_val(row[0])
            if t is None:
                continue
            try:
                lb = int(round(float(row[1])))
            except ValueError:
                continue
            rows.append((t, 1 if lb > 0 else 0))
    if not rows:
        return np.empty(0, dtype=np.float64), np.empty(0, dtype=np.int32)
    rows.sort(key=lambda r: r[0])
    ts: List[float] = []
    lbls: List[int] = []
    last_t: Optional[float] = None
    for t, lb in rows:
        if last_t is not None and t <= last_t:
            continue
        ts.append(t)
        lbls.append(lb)
        last_t = t
    return np.array(ts, dtype=np.float64), np.array(lbls, dtype=np.int32)


def _resample_to_grid(t: np.ndarray, v: np.ndarray, grid: np.ndarray) -> np.ndarray:
    if v.ndim == 1:
        return np.interp(grid, t, v)
    return np.column_stack([np.interp(grid, t, v[:, k]) for k in range(v.shape[1])])


def load_citius_windows_for_recording(
    rec_dir: Path,
    user_id: str,
    rec_key: str,
) -> Optional[Dict[str, object]]:
    acc_files = list(rec_dir.glob("*@main_ACC.csv"))
    gyro_files = list(rec_dir.glob("*@main_GYRO.csv"))
    gt_files = list(rec_dir.glob("*@GTBinary.csv"))
    accq_files = list(rec_dir.glob("*@main_ACCQ.csv"))
    if not (acc_files and gyro_files and gt_files):
        return None

    t_acc, acc = _read_citius_csv(acc_files[0])
    t_gyro, gyro = _read_citius_csv(gyro_files[0])
    t_gt, gt = _read_citius_gt_binary(gt_files[0])
    if len(t_acc) < WINDOW_N or len(t_gyro) < 50 or len(t_gt) < 50:
        return None

    # Normalize timestamps to seconds if recorded in milliseconds or nanoseconds
    if t_acc[-1] - t_acc[0] > 1e6:
        scale = 1e9 if (t_acc[-1] - t_acc[0]) > 1e8 else 1e3
        t_acc = t_acc / scale
        t_gyro = t_gyro / scale
        t_gt = t_gt / scale

    t0 = max(t_acc[0], t_gyro[0], t_gt[0])
    t1 = min(t_acc[-1], t_gyro[-1], t_gt[-1])
    if t1 - t0 < WINDOW_N / SAMPLE_HZ:
        return None

    grid = np.arange(t0, t1, 1.0 / SAMPLE_HZ, dtype=np.float64)
    if len(grid) < WINDOW_N:
        return None

    acc_100 = _resample_to_grid(t_acc, acc, grid)
    gyro_100 = _resample_to_grid(t_gyro, gyro, grid)
    gt_100 = (np.interp(grid, t_gt, gt.astype(np.float64)) >= 0.5).astype(np.int32)

    accq_100: Optional[np.ndarray] = None
    if accq_files:
        t_aq, aq = _read_citius_csv(accq_files[0])
        if len(t_aq) >= 50:
            if t_aq[-1] - t_aq[0] > 1e6:
                scale_q = 1e9 if (t_aq[-1] - t_aq[0]) > 1e8 else 1e3
                t_aq = t_aq / scale_q
            if t_aq[0] <= t0 + 0.5 and t_aq[-1] >= t1 - 0.5:
                accq_100 = _resample_to_grid(t_aq, aq, grid)

    s9_centered = preprocess_p17_9d(acc_100, gyro_100, acc_earth=accq_100, sample_hz=SAMPLE_HZ)

    feats: List[np.ndarray] = []
    labels: List[int] = []
    purities: List[float] = []
    win_ends: List[float] = []

    for start in range(0, len(grid) - WINDOW_N + 1, HOP_N):
        end = start + WINDOW_N
        w_gt = gt_100[start:end]
        pos_frac = float(np.mean(w_gt))
        purity = max(pos_frac, 1.0 - pos_frac)
        lbl = 1 if pos_frac >= 0.5 else 0
        feats.append(extract_p17_21_features(s9_centered[start:end], sample_hz=SAMPLE_HZ))
        labels.append(lbl)
        purities.append(purity)
        win_ends.append(float(grid[end - 1]))

    # Also compute C3 Kang (2018) predictions causally aligned to each window end
    kang_res = classify_kang_windows(t_gyro.tolist(), [tuple(row) for row in gyro.tolist()])
    kang_preds: List[int] = []  # 1=walk, 0=nonwalk, -1=unknown
    for w_end in win_ends:
        pred = -1
        for kr in kang_res:
            if kr.window_end_sec <= w_end + 1e-6:
                if (w_end - kr.window_end_sec) <= 3.0:
                    pred = 1 if kr.is_walking else 0
                else:
                    pred = -1
            else:
                break
        kang_preds.append(pred)

    return {
        "user_id": user_id,
        "rec_key": rec_key,
        "features": np.vstack(feats),
        "labels": np.array(labels, dtype=np.int32),
        "purities": np.array(purities, dtype=np.float64),
        "kang_preds": np.array(kang_preds, dtype=np.int32),
        "used_accq": accq_100 is not None,
    }


def compute_binary_metrics(y_true: np.ndarray, y_pred: np.ndarray) -> Dict[str, object]:
    """Compute exact confusion matrix & rates with explicit UNKNOWN (-1) abstention accounting."""
    total = int(len(y_true))
    unknown_mask = y_pred < 0
    unknown_count = int(np.sum(unknown_mask))
    known_mask = ~unknown_mask
    yt = y_true[known_mask]
    yp = y_pred[known_mask]

    tp = int(np.sum((yt == 1) & (yp == 1)))
    fp = int(np.sum((yt == 0) & (yp == 1)))
    tn = int(np.sum((yt == 0) & (yp == 0)))
    fn = int(np.sum((yt == 1) & (yp == 0)))
    covered = tp + fp + tn + fn

    sens = tp / (tp + fn) if (tp + fn) > 0 else None
    spec = tn / (tn + fp) if (tn + fp) > 0 else None
    fpr = fp / (tn + fp) if (tn + fp) > 0 else None
    acc = (tp + tn) / covered if covered > 0 else None
    f1 = (2 * tp) / (2 * tp + fp + fn) if (2 * tp + fp + fn) > 0 else None

    return {
        "total_windows": total,
        "covered_windows": covered,
        "unknown_windows": unknown_count,
        "unknown_rate": round(unknown_count / total, 4) if total > 0 else 0.0,
        "tp": tp,
        "fp": fp,
        "tn": tn,
        "fn": fn,
        "sensitivity": round(sens, 4) if sens is not None else None,
        "specificity": round(spec, 4) if spec is not None else None,
        "fpr": round(fpr, 4) if fpr is not None else None,
        "accuracy": round(acc, 4) if acc is not None else None,
        "f1": round(f1, 4) if f1 is not None else None,
    }


def participant_bootstrap_ci(
    per_user_records: Dict[str, Tuple[np.ndarray, np.ndarray]],
    n_boot: int = 1000,
    seed: int = 20261202,
) -> Dict[str, Optional[List[float]]]:
    """Participant-level cluster bootstrap 95% CI (V2-07)."""
    users = sorted(per_user_records.keys())
    if len(users) < 2:
        return {"accuracy_ci95": None, "sensitivity_ci95": None, "specificity_ci95": None}
    rng = random.Random(seed)
    accs, senss, specs = [], [], []
    for _ in range(n_boot):
        sample_u = [rng.choice(users) for _ in range(len(users))]
        yt = np.concatenate([per_user_records[u][0] for u in sample_u])
        yp = np.concatenate([per_user_records[u][1] for u in sample_u])
        m = compute_binary_metrics(yt, yp)
        if m["accuracy"] is not None:
            accs.append(m["accuracy"])
        if m["sensitivity"] is not None:
            senss.append(m["sensitivity"])
        if m["specificity"] is not None:
            specs.append(m["specificity"])

    def ci(vals: List[float]) -> Optional[List[float]]:
        if len(vals) < 10:
            return None
        s = sorted(vals)
        return [round(s[int(0.025 * len(s))], 4), round(s[int(0.975 * len(s))], 4)]

    return {
        "accuracy_ci95": ci(accs),
        "sensitivity_ci95": ci(senss),
        "specificity_ci95": ci(specs),
    }


def evaluate_motionsense_val() -> Dict[str, object]:
    """Evaluate C3 (Walking-only) vs C5_PROTO (Walk+Run) on MotionSense Val (5 unseen iPhone users).

    ACTIVITY RECOGNITION ONLY — NOT STEP-COUNT GROUND TRUTH.
    Protected Z3 users (5) are NEVER accessed.
    """
    from .measurement_authorization import classify_motion_state_c5_spectral_proto

    ms_manifest = json.loads(
        Path("docs/research/v2_locomotion/MOTIONSENSE_SPLIT_CUSTODY_MANIFEST_20261202.json").read_text()
    )
    val_users = set(ms_manifest["splits"]["validation"]["participants"])
    prot_users = set(ms_manifest["splits"]["protected_z3"]["participants"])
    assert len(val_users & prot_users) == 0

    zip_path = Path("tooling/data/v2_datasets/motionsense/data/A_DeviceMotion_data.zip")
    # Activity prefixes in MotionSense: wlk=walking, jog=running/jogging, sit/std=non_locomotion
    class_map = {"wlk": "WALKING", "jog": "RUNNING", "sit": "NON_LOCOMOTION", "std": "NON_LOCOMOTION"}

    per_user_c3: Dict[str, Dict[str, int]] = defaultdict(lambda: defaultdict(int))
    per_user_c5: Dict[str, Dict[str, int]] = defaultdict(lambda: defaultdict(int))
    totals_c3: Dict[str, Dict[str, int]] = defaultdict(lambda: defaultdict(int))
    totals_c5: Dict[str, Dict[str, int]] = defaultdict(lambda: defaultdict(int))

    with zipfile.ZipFile(zip_path, "r") as zf:
        for name in sorted(zf.namelist()):
            if not name.endswith(".csv") or "__MACOSX" in name:
                continue
            parts = name.split("/")
            if len(parts) < 3:
                continue
            trial_dir = parts[-2]
            fname = parts[-1]
            act_prefix = trial_dir.split("_")[0]
            if act_prefix not in class_map:
                continue
            if not fname.startswith("sub_"):
                continue
            uid = int(fname.replace("sub_", "").replace(".csv", ""))
            if uid in prot_users or uid not in val_users:
                continue

            gt_cls = class_map[act_prefix]
            raw = zf.read(name).decode("utf-8", errors="replace").splitlines()
            ts: List[float] = []
            acc: List[Tuple[float, float, float]] = []
            gyro: List[Tuple[float, float, float]] = []
            for idx, line in enumerate(raw[1:]):
                cols = line.split(",")
                if len(cols) < 13:
                    continue
                try:
                    # A_DeviceMotion_data columns: index, attitude(3), gravity(3), rotationRate(3), userAcceleration(3)
                    gx, gy, gz = float(cols[4]), float(cols[5]), float(cols[6])
                    rx, ry, rz = float(cols[7]), float(cols[8]), float(cols[9])
                    ux, uy, uz = float(cols[10]), float(cols[11]), float(cols[12])
                except ValueError:
                    continue
                # Total acceleration in m/s^2 = (gravity + userAcceleration) * 9.80665
                ts.append(idx / 50.0)
                acc.append(((gx + ux) * 9.80665, (gy + uy) * 9.80665, (gz + uz) * 9.80665))
                gyro.append((rx, ry, rz))

            if len(ts) < 160:
                continue

            # C3 Kang (Walking-only)
            for kr in classify_kang_windows(ts, gyro):
                pred = "WALKING" if kr.is_walking else "NON_LOCOMOTION"
                totals_c3[gt_cls][pred] += 1
                per_user_c3[f"sub_{uid}"][f"{gt_cls}->{pred}"] += 1

            # C5_PROTO (Walk + Run)
            for _, st in classify_motion_state_c5_spectral_proto(ts, acc, ts, gyro, sample_hz=50.0):
                totals_c5[gt_cls][st.value] += 1
                per_user_c5[f"sub_{uid}"][f"{gt_cls}->{st.value}"] += 1

    return {
        "dataset_id": "MOTIONSENSE",
        "scope": "ACTIVITY_RECOGNITION_ONLY_NOT_STEP_COUNT_GT",
        "validation_participants": sorted(val_users),
        "protected_z3_accessed": False,
        "c3_kang_confusion": {k: dict(v) for k, v in totals_c3.items()},
        "c5_proto_confusion": {k: dict(v) for k, v in totals_c5.items()},
    }


def main() -> None:
    t_start = time.perf_counter()
    manifest = json.loads(
        Path("docs/research/v2_locomotion/CITIUS_SPLIT_CUSTODY_MANIFEST_20261202.json").read_text()
    )
    dev_users = set(manifest["splits"]["development"]["participants"])
    val_users = set(manifest["splits"]["validation"]["participants"])
    prot_users = set(manifest["splits"]["protected_z3"]["participants"])
    assert len((dev_users | val_users) & prot_users) == 0

    root = Path("tooling/data/v2_datasets/citius_dev_val/DATA")
    dev_recs = []
    val_recs = []

    for split_name, target_list in (("development", dev_recs), ("validation", val_recs)):
        for rec_key in manifest["splits"][split_name]["recordings"]:
            safe_dir = root / rec_key.replace(":", "_")
            user_id = rec_key.split("/")[1]
            assert user_id not in prot_users, f"CUSTODY VIOLATION: {user_id}"
            if not safe_dir.exists():
                continue
            loaded = load_citius_windows_for_recording(safe_dir, user_id, rec_key)
            if loaded is not None:
                target_list.append(loaded)

    print(f"Loaded CiTIUS Dev recordings={len(dev_recs)}, Val recordings={len(val_recs)}")

    # ------------------------------------------------------------------
    # STAGE A: P17_ORIG_REPRO_DEVVAL (Casado 2020 Sec 5.2 balanced window split on authorized Dev+Val only)
    # ------------------------------------------------------------------
    all_auth = dev_recs + val_recs
    X_all = np.vstack([r["features"] for r in all_auth])
    y_all = np.concatenate([r["labels"] for r in all_auth])
    p_all = np.concatenate([r["purities"] for r in all_auth])
    pure_mask = p_all >= PURITY_THRESHOLD
    X_pure, y_pure = X_all[pure_mask], y_all[pure_mask]

    rng = np.random.default_rng(42)
    neg_idx = np.where(y_pure == 0)[0]
    pos_idx = np.where(y_pure == 1)[0]
    rng.shuffle(neg_idx)
    rng.shuffle(pos_idx)
    n_train_neg = int(round(0.70 * len(neg_idx)))
    n_train_pos = min(n_train_neg, len(pos_idx))
    train_idx = np.concatenate([neg_idx[:n_train_neg], pos_idx[:n_train_pos]])
    test_idx = np.concatenate([neg_idx[n_train_neg:], pos_idx[n_train_pos:]])

    rf_orig = build_p17_rf_original(random_state=42)
    rf_orig.fit(X_pure[train_idx], y_pure[train_idx])
    rf_orig_pred = rf_orig.predict(X_pure[test_idx])
    stage_a_rf = compute_binary_metrics(y_pure[test_idx], rf_orig_pred)

    svm_orig = build_p17_svm_rbf(random_state=42)
    svm_orig.fit(X_pure[train_idx], y_pure[train_idx])
    svm_orig_pred = svm_orig.predict(X_pure[test_idx])
    stage_a_svm = compute_binary_metrics(y_pure[test_idx], svm_orig_pred)

    print("STAGE A P17_ORIG_REPRO_DEVVAL RF:", stage_a_rf)
    print("STAGE A P17_ORIG_REPRO_DEVVAL SVM:", stage_a_svm)

    # ------------------------------------------------------------------
    # STAGE B: Strict Participant-Disjoint Dev (45 users) -> Val (12 unseen users)
    # ------------------------------------------------------------------
    X_dev = np.vstack([r["features"] for r in dev_recs])
    y_dev = np.concatenate([r["labels"] for r in dev_recs])
    p_dev = np.concatenate([r["purities"] for r in dev_recs])
    dev_pure = p_dev >= PURITY_THRESHOLD
    Xd_p, yd_p = X_dev[dev_pure], y_dev[dev_pure]

    # Balanced sampling on Dev ONLY (per Casado 2020 Sec 5.2)
    d_neg = np.where(yd_p == 0)[0]
    d_pos = np.where(yd_p == 1)[0]
    rng_b = np.random.default_rng(20261202)
    rng_b.shuffle(d_pos)
    n_bal = min(len(d_neg), len(d_pos))
    bal_idx = np.concatenate([d_neg[:n_bal], d_pos[:n_bal]])

    rf_disjoint = build_p17_rf_original(random_state=20261202)
    rf_disjoint.fit(Xd_p[bal_idx], yd_p[bal_idx])

    svm_disjoint = build_p17_svm_rbf(random_state=20261202)
    svm_disjoint.fit(Xd_p[bal_idx], yd_p[bal_idx])

    c1_adapt = build_c1_aetron_lightweight(random_state=20261202)
    c1_adapt.fit(Xd_p[bal_idx], yd_p[bal_idx])

    # Freeze trained models & compute SHA-256 hashes (V2-07)
    model_dir = Path("tooling/data/v2_models")
    model_dir.mkdir(parents=True, exist_ok=True)
    model_hashes: Dict[str, Dict[str, object]] = {}
    for mname, mobj in (
        ("p17_transfer_disjoint_rf", rf_disjoint),
        ("p17_transfer_disjoint_svm", svm_disjoint),
        ("c1_aetron_adapt_rf40", c1_adapt),
    ):
        mp = model_dir / f"{mname}.joblib"
        joblib.dump(mobj, mp, compress=3)
        model_hashes[mname] = {
            "path": mp.as_posix(),
            "bytes": mp.stat().st_size,
            "sha256": hashlib.sha256(mp.read_bytes()).hexdigest(),
        }

    # Evaluate on ALL 12 unseen Val participants (both all-windows & 75%-purity denominators)
    stage_b_candidates: Dict[str, object] = {}
    for cand_name, pred_fn in (
        ("P17_TRANSFER_DISJOINT_RF", lambda r: rf_disjoint.predict(r["features"])),
        ("P17_TRANSFER_DISJOINT_SVM", lambda r: svm_disjoint.predict(r["features"])),
        ("C1_AETRON_ADAPT", lambda r: c1_adapt.predict(r["features"])),
        ("C3_KANG_P19", lambda r: r["kang_preds"]),
    ):
        per_user_all: Dict[str, Tuple[np.ndarray, np.ndarray]] = {}
        per_user_pure: Dict[str, Tuple[np.ndarray, np.ndarray]] = {}
        per_user_summary: Dict[str, Dict[str, object]] = {}

        for r in val_recs:
            u = r["user_id"]
            yt = r["labels"]
            yp = pred_fn(r)
            pm = r["purities"] >= PURITY_THRESHOLD
            if u not in per_user_all:
                per_user_all[u] = (yt, yp)
                per_user_pure[u] = (yt[pm], yp[pm])
            else:
                per_user_all[u] = (
                    np.concatenate([per_user_all[u][0], yt]),
                    np.concatenate([per_user_all[u][1], yp]),
                )
                per_user_pure[u] = (
                    np.concatenate([per_user_pure[u][0], yt[pm]]),
                    np.concatenate([per_user_pure[u][1], yp[pm]]),
                )

        for u in sorted(per_user_all.keys()):
            per_user_summary[u] = {
                "all_windows": compute_binary_metrics(*per_user_all[u]),
                "pure75_windows": compute_binary_metrics(*per_user_pure[u]),
            }

        yt_all_v = np.concatenate([v[0] for v in per_user_all.values()])
        yp_all_v = np.concatenate([v[1] for v in per_user_all.values()])
        yt_pure_v = np.concatenate([v[0] for v in per_user_pure.values()])
        yp_pure_v = np.concatenate([v[1] for v in per_user_pure.values()])

        user_accs = [
            per_user_summary[u]["all_windows"]["accuracy"]
            for u in per_user_summary
            if per_user_summary[u]["all_windows"]["accuracy"] is not None
        ]
        worst_user = min(
            per_user_summary.keys(),
            key=lambda u: per_user_summary[u]["all_windows"]["accuracy"] or 0.0,
        )

        stage_b_candidates[cand_name] = {
            "pooled_all_windows": compute_binary_metrics(yt_all_v, yp_all_v),
            "pooled_pure75_windows": compute_binary_metrics(yt_pure_v, yp_pure_v),
            "participant_bootstrap_ci95_all": participant_bootstrap_ci(per_user_all),
            "participant_bootstrap_ci95_pure75": participant_bootstrap_ci(per_user_pure),
            "participant_median_accuracy_all": round(float(np.median(user_accs)), 4) if user_accs else None,
            "worst_case_participant": {
                "user_id": worst_user,
                "metrics": per_user_summary[worst_user]["all_windows"],
            },
            "per_participant": per_user_summary,
        }
        print(
            f"STAGE B {cand_name} (12 unseen Val users): all={stage_b_candidates[cand_name]['pooled_all_windows']} "
            f"pure75={stage_b_candidates[cand_name]['pooled_pure75_windows']}"
        )

    # MotionSense Running/Walking/Non-Locomotion Val
    ms_results = evaluate_motionsense_val()
    print("MOTIONSENSE VAL:", json.dumps(ms_results, indent=2))

    # Stage C Local Exposed Oxford WPD channel audit
    ox_dir = Path("tooling/data/oxford_wpd_validation_20261118/validation")
    ox_files = sorted(ox_dir.glob("*.csv"))
    ox_header = ox_files[0].read_text(encoding="utf-8", errors="replace").splitlines()[0] if ox_files else ""

    output = {
        "generated_at": "2026-12-02",
        "elapsed_sec": round(time.perf_counter() - t_start, 2),
        "protected_z3_accessed": False,
        "citius_pinned_commit": manifest["pinned_git_commit"],
        "stage_a_p17_original_repro_devval": {
            "identity": "P17_ORIG_REPRO_DEVVAL",
            "protocol_note": "Exact Casado et al. (2020) Sec 3/4.1.1/5.2.1 (10th-order 3 Hz Butterworth, N=250 DC bias removal, 21 RFE+CFS features, 75%-purity, 70%-neg balanced train) restricted strictly to 57 authorized Dev+Val users so Protected Z3 (20 users) is never compromised.",
            "devval_recordings_used": len(all_auth),
            "pure75_total_windows": int(len(y_pure)),
            "train_windows_balanced": int(len(train_idx)),
            "test_windows": int(len(test_idx)),
            "published_table3_rf": {"accuracy": 0.9531, "sensitivity": 0.9521, "specificity": 0.9634},
            "published_table3_svm_rbf": {"accuracy": 0.9522, "sensitivity": 0.9511, "specificity": 0.9634},
            "reproduced_rf": stage_a_rf,
            "reproduced_svm_rbf": stage_a_svm,
        },
        "stage_b_citius_participant_disjoint_val": {
            "dev_users": len(dev_users),
            "val_users": len(val_users),
            "dev_recordings_loaded": len(dev_recs),
            "val_recordings_loaded": len(val_recs),
            "dev_balanced_train_windows": int(len(bal_idx)),
            "candidates": stage_b_candidates,
        },
        "stage_b_motionsense_running_activity_val": ms_results,
        "stage_c_local_exposed_audit": {
            "oxford_wpd_file_count": len(ox_files),
            "oxford_wpd_header": ox_header,
            "gyroscope_present_in_oxford_wpd": "gyro" in ox_header.lower(),
            "missing_local_exposed_archives": ["ShakeUnlock", "Cambridge", "UCI_HAPT", "Xu_2022"],
            "note": "Only Oxford WPD (accel-only) is present locally in tooling/data/; historical V1 B0/B1 results for ShakeUnlock, Cambridge, HAPT, and Xu are reused from frozen WP07/WP08/WP09 JSONs without fabrication.",
        },
        "frozen_model_hashes": model_hashes,
        "feature_names_21": list(FEATURE_NAMES_21),
    }

    out_path = Path("docs/research/v2_locomotion/empirical_dev_val_results_20261202.json")
    out_path.write_text(json.dumps(output, indent=2) + "\n", encoding="utf-8")
    print(f"WROTE EMPIRICAL RESULTS: {out_path} in {output['elapsed_sec']}s")


if __name__ == "__main__":
    main()
