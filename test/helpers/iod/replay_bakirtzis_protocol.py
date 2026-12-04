"""CIOD Table I reconstruction, with temporal folds and Figure 4 kernels."""

import argparse
import json
import sys
import time
from pathlib import Path

import numpy as np
import torch
from torch import nn
from torch.utils.data import DataLoader, TensorDataset

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "tooling"))
from train_cap_alstm_iod import (  # noqa: E402
    ALL_CIOD_FEATURES,
    CapAlstmNet,
    compute_metrics,
    load_ciod_sessions,
    set_seed,
    shapley_contributions,
)

WINDOW = 6
TRAIN = 590_000
VALIDATION = 196_000
FOLDS = 6
BATCH = 512


def figure4_model():
    """Figure 4 differs from the text about two convolution kernel sizes."""
    model = CapAlstmNet(len(ALL_CIOD_FEATURES), WINDOW)
    model.conv1 = nn.Conv1d(len(ALL_CIOD_FEATURES), 32, 1)
    model.conv2 = nn.Conv1d(32, 64, 1)
    model.aspp1 = nn.Conv1d(64, 64, 1)
    model.aspp_fuse = nn.Sequential(
        model.aspp_fuse, nn.ReLU(), nn.Conv1d(32, 32, 3, padding=1)
    )
    return model


def fold_starts(sample_count):
    # Figure 5 reports approximate offsets. Span the public CSV with six
    # equal-length chronological subsets without crossing its endpoints.
    last = sample_count - TRAIN - VALIDATION
    if last <= 0:
        raise ValueError("CIOD does not have enough samples for Figure 5")
    return [last * index // (FOLDS - 1) for index in range(FOLDS)]


def windows(values, indoor, sessions, minimum, maximum, cutoff):
    scaled = (values - minimum) / np.where(maximum > minimum, maximum - minimum, 1)
    frames_valid = np.all(values <= cutoff, axis=1)
    valid = np.lib.stride_tricks.sliding_window_view(frames_valid, WINDOW).all(axis=1)
    valid &= sessions[:-WINDOW + 1] == sessions[WINDOW - 1:]
    views = np.lib.stride_tricks.sliding_window_view(scaled, WINDOW, axis=0)
    return (
        np.ascontiguousarray(views[valid].transpose(0, 2, 1), dtype=np.float32),
        np.ascontiguousarray(indoor[WINDOW - 1:][valid], dtype=np.float32),
    )


@torch.inference_mode()
def score_shap(model, train, validation, device, seed):
    rng = np.random.default_rng(seed)
    test = torch.from_numpy(validation[rng.choice(len(validation), 32, replace=False)]).to(device)
    background = torch.from_numpy(train[rng.choice(len(train), 8, replace=False)]).to(device)
    features = len(ALL_CIOD_FEATURES)
    masks = torch.arange(1 << features, device=device)[:, None]
    masks = (masks & (1 << torch.arange(features, device=device))) != 0
    coalitions = []
    for chunk in masks.split(8):
        mixed = torch.where(
            chunk[:, None, None, None, :],
            test[None, :, None, :, :],
            background[None, None, :, :, :],
        )
        predictions = model(mixed.flatten(0, 2))
        coalitions.append(predictions.reshape(len(chunk), len(test), len(background)).mean(-1).cpu().numpy())
    predicted = np.concatenate(coalitions).astype(np.float64)
    contributions = shapley_contributions(predicted)
    reconstruction = contributions.sum(axis=0) + predicted[0]
    np.testing.assert_allclose(reconstruction, predicted[-1], rtol=0, atol=1e-12)
    return {
        "evaluation_windows": len(test), "training_background_windows": len(background),
        "coalitions": len(predicted), "probability": "indoor",
        "max_additivity_error": float(np.max(np.abs(reconstruction - predicted[-1]))),
        "mean_absolute_contribution": dict(zip(ALL_CIOD_FEATURES, map(float, np.mean(np.abs(contributions), axis=1)))),
    }


def fit_fold(index, start, x, y, sessions, args):
    split = start + TRAIN
    end = split + VALIDATION
    fit = x[start:split]
    # Remove rows above the per-channel training quantiles before fitting
    # min/max. Binary indicator channels are already discrete.
    cutoff = np.quantile(fit, 0.99, axis=0)
    for feature in ("Daytime", "Proximity"):
        cutoff[ALL_CIOD_FEATURES.index(feature)] = np.inf
    clean = fit[np.all(fit <= cutoff, axis=1)]
    scale = clean.min(axis=0), clean.max(axis=0), cutoff
    x_train, y_train = windows(fit, y[start:split], sessions[start:split], *scale)
    x_test, y_test = windows(x[split:end], y[split:end], sessions[split:end], *scale)
    set_seed(args.seed + index)
    device = torch.device(args.device)
    model = figure4_model().to(device)
    optimizer = torch.optim.Adam(model.parameters(), lr=0.001)
    criterion = nn.BCEWithLogitsLoss()
    batches = DataLoader(
        TensorDataset(torch.from_numpy(x_train), torch.from_numpy(y_train)),
        batch_size=BATCH, shuffle=True,
        generator=torch.Generator().manual_seed(args.seed + index),
    )
    print(json.dumps({"fold": index, "rows": [start, split, end],
                      "train_windows": len(y_train), "validation_windows": len(y_test),
                      "parameters": sum(p.numel() for p in model.parameters())}), flush=True)
    model.train()
    for epoch in range(1, args.epochs + 1):
        started = time.monotonic()
        for x_batch, y_batch in batches:
            optimizer.zero_grad(set_to_none=True)
            loss = criterion(model.forward_logits(x_batch.to(device)), y_batch.to(device))
            loss.backward()
            optimizer.step()
        print(json.dumps({"fold": index, "epoch": epoch, "wall_seconds": time.monotonic() - started,
                          "last_batch_loss": loss.item()}), flush=True)
    model.eval()
    with torch.inference_mode():
        indoor = np.concatenate([
            (model.forward_logits(batch.to(device)) >= 0).cpu().numpy()
            for batch in torch.from_numpy(x_test).split(BATCH)
        ])
    # Aetron's existing scorer expects 1 to mean outdoors.
    metrics = compute_metrics(1 - y_test, np.logical_not(indoor))
    return {"fold": index, "rows": [start, split, end], "metrics": metrics,
            "shap": score_shap(model, x_train, x_test, device, args.seed + index)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ciod_csv", type=Path)
    parser.add_argument("--epochs", default=250, type=int)
    parser.add_argument("--fold", type=int, choices=range(FOLDS))
    parser.add_argument("--device", default="mps" if torch.backends.mps.is_available() else "cpu")
    parser.add_argument("--seed", type=int, default=42)
    args = parser.parse_args()
    if args.epochs < 1:
        parser.error("--epochs must be positive")
    records = load_ciod_sessions(args.ciod_csv)
    features = np.concatenate([r["x"] for r in records])
    indoor = 1 - np.concatenate([r["y"] for r in records])
    sessions = np.repeat(np.arange(len(records)), [len(r["y"]) for r in records])
    starts = fold_starts(len(indoor))
    folds = range(FOLDS) if args.fold is None else [args.fold]
    scores = [fit_fold(i, starts[i], features, indoor, sessions, args) for i in folds]
    print(json.dumps({"epochs": args.epochs, "scores": scores}, indent=2))


if __name__ == "__main__":
    main()
