#!/usr/bin/env python3
"""Reproduce *new* independent PyTorch parity fixtures from frozen checkpoints.

No retraining, parameter tuning, Dart inference or original-fixture claims.
Uses the existing Python reference architecture and canonical CIOD split.
Outputs must be absent: never replace original research evidence.
"""

import argparse
import hashlib
import json
from pathlib import Path
import sys

import numpy as np
import torch


ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tooling"))
from train_cap_alstm_iod import (  # noqa: E402
    CapAlstmNet, fit_train_scaler, load_ciod_sessions, transform_session,
)

MODELS = (
    "cap_alstm_7ch_nosound_w12_wbce", "cap_alstm_6ch_android_motionfree_w12_wbce",
    "cap_alstm_4ch_mobile_w12_wbce", "cap_alstm_3ch_ios_lightfree_w12_wbce",
)


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def frozen_model(checkpoint):
    model = CapAlstmNet(checkpoint["in_features"], checkpoint["window_size"])
    assert model.num_pools == checkpoint["num_pools"]
    weights = checkpoint["weights"]
    mapping = {}
    for layer in ("conv1", "conv2", "aspp1", "aspp2", "aspp3", "aspp4",
                  "aspp_fuse", "attn_w", "dense1", "out"):
        mapping[layer + ".weight"] = layer + "_w"
        mapping[layer + ".bias"] = layer + "_b"
    mapping.update({"attn_u.weight": "attn_u_w", "attn_v.weight": "attn_v_w"})
    for suffix in ("ih", "hh"):
        for name, short in (("weight", "w"), ("bias", "b")):
            mapping[f"lstm1.{name}_{suffix}_l0"] = f"lstm1_{short}_{suffix}"
            mapping[f"lstm2_cell.{name}_{suffix}"] = f"lstm2_{short}_{suffix}"
    state = model.state_dict()
    assert set(mapping) == set(state) and set(mapping.values()) == set(weights)
    for target, source in mapping.items():
        value = torch.tensor(weights[source], dtype=state[target].dtype)
        # Only the exported scalar output bias and squeezed output weights
        # differ in rank from the original PyTorch state dict.
        if target == "out.weight" or target == "out.bias":
            value = value.reshape(state[target].shape)
        assert value.shape == state[target].shape
        assert torch.isfinite(value).all()
        state[target] = value
    model.load_state_dict(state, strict=True)
    return model.eval()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--csv", type=Path, required=True)
    parser.add_argument("--models", type=Path, default=ROOT / "assets/models/iod")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    targets = [args.output / ("parity_" + name + ".json") for name in MODELS]
    if any(p.exists() for p in targets):
        raise SystemExit("Refusing to overwrite a parity fixture")
    torch.set_num_threads(1)
    sessions = load_ciod_sessions(str(args.csv))
    assert len(sessions) == 85
    assert sum(len(s["x"]) for s in sessions[72:]) == 201731
    # Uniform sample of valid causal windows, before seeing any model output.
    # The same 500 positions are used for each preset; no cross-session window.
    positions = [(session, end) for session in range(72, 85)
                 for end in range(11, len(sessions[session]["x"]))]
    selected = np.random.default_rng(42).choice(len(positions), 500, replace=False)
    coordinates = [positions[int(i)] for i in selected]
    dataset_hash = digest(args.csv)
    args.output.mkdir(parents=True, exist_ok=True)
    for name, output in zip(MODELS, targets):
        source = args.models / (name + ".json")
        checkpoint = json.loads(source.read_text())
        assert checkpoint["metadata"]["tag"] == name and checkpoint["window_size"] == 12
        scaler = checkpoint["scaler"]
        indices = scaler["feature_indices"]
        # Ensure that the historical input and train-only normalization match.
        refit = fit_train_scaler(sessions[:60], indices, scaler["clip_top_1pct"])
        assert refit["features"] == scaler["features"]
        for key in ("clip_hi", "min", "range"):
            np.testing.assert_allclose(refit[key], scaler[key], rtol=1e-7, atol=1e-7)
        model = frozen_model(checkpoint)
        normalized = {i: transform_session(sessions[i]["x"], scaler)
                      for i in range(72, 85)}
        raw = np.stack([sessions[i]["x"][end - 11:end + 1, :][:, indices]
                        for i, end in coordinates])
        norm = np.stack([normalized[i][end - 11:end + 1] for i, end in coordinates])
        with torch.inference_mode():
            logits = model.forward_logits(torch.from_numpy(norm))
            probs = torch.sigmoid(logits)
        assert torch.isfinite(logits).all() and torch.isfinite(probs).all()
        vectors = [{"session_index": i, "end_index": end,
                    "raw_window": raw[j].tolist(), "norm_window": norm[j].tolist(),
                    "pytorch_logit": float(logits[j]), "pytorch_prob": float(probs[j])}
                   for j, (i, end) in enumerate(coordinates)]
        receipt = {"provenance": "new_independent_frozen_checkpoint_parity_not_original_fixture",
                   "dataset_sha256": dataset_hash, "checkpoint_sha256": digest(source),
                   "reference_source_sha256": digest(ROOT / "tooling/train_cap_alstm_iod.py"),
                   "seed": 42, "held_out_session_range": [72, 84],
                   "sampling": "uniform without replacement, valid causal windows",
                   "pytorch": torch.__version__, "numpy": np.__version__,
                   "dtype": "float32", "vectors": vectors}
        with output.open("x") as f:
            json.dump(receipt, f, separators=(",", ":"), allow_nan=False)
            f.write("\n")
        print(name, "500 independent frozen-checkpoint vectors", digest(output), flush=True)


if __name__ == "__main__":
    main()
