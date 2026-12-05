# Environment development calibration — negative transfer result

Date: 2026-12-05. Exposed development calibration only; no independent benchmark, paper reproduction or physical accuracy claim.

The synchronized classifier in `core/services/environment_detector.dart` remains selected. The absolute magnetic-magnitude alternative is **not adopted**: its worst-source result does not support transfer or source-control authority. No fitted threshold is installed in Record.

## Sources and method

IODetector (Zhou et al., 2012, [DOI 10.1145/2426656.2426668](https://doi.org/10.1145/2426656.2426668)) supplies a daytime strong-light indication above 2,000 lux. This experiment uses `>=` at that boundary, an Aetron variant. MagIO (Ashraf et al., 2018, [DOI 10.3390/mi9100534](https://doi.org/10.3390/mi9100534)) motivates magnetic features but supplies **no universal magnitude cutoff** for this rule. No unlicensed demo code was ported.

The [registered protocol](ADAPTIVE_CALIBRATION_PROTOCOL.md) defines grouped development splits, equal dataset/profile Macro F1, abstentions as misses and quantile bounds. Each source supplies five training quantiles (0.10/0.25/0.50/0.75/0.90); the 15-value union forms ordered magnetic cutoffs. Light cutoffs: 500/1,000/2,000/5,000 lux; 480 configurations. High magnetic magnitude votes Indoor; low magnitude or observed daytime strong light votes Outdoor. Conflicts and missing votes abstain. The light-only 2,000-lux comparator is scoped, not full IODetector.

CIOD recordings 0–59 fit, 60–71 development validation; old test recordings 72 onward excluded. HAR-PMD splits by subject/cluster modulo three. ADVIO splits by whole scenario. Exact groups, input SHA-256s, missing-channel coverage, baseline confusion matrices and scores are in [the aggregate receipt](adaptive_environment_development_20261205.json). HAR-PMD/ADVIO normalized `daytime` is imposed, so it was ignored. No raw recordings are committed.

## Actual result

Best grid point: magnetic Outdoor maximum **54.775616 µT**, Indoor minimum **54.775616 µT**, daytime light **2,000 lux**. These are development-derived only. Equal dataset/profile validation Macro F1: **0.417308**.

| Dataset | Fit / validation rows | Accuracy | Macro F1 | Indoor precision / recall | Outdoor precision / recall |
|---|---:|---:|---:|---:|---:|
| CIOD | 1,046,997 / 224,559 | 0.5113 | 0.4925 | 0.6953 / 0.2756 | 0.4567 / 0.8342 |
| HAR-PMD | 21,636 / 9,614 | 0.6382 | 0.6196 | 0.7479 / 0.4168 | 0.5959 / 0.8596 |
| ADVIO | 912 / 707 | 0.1627 | 0.1399 | 0.1627 / 1.0000 | N/A / 0.0000 |

Both observed-channel and light-free profiles were evaluated. The receipt records nearest-grid one-parameter sensitivity and 12 leading configurations. The poor ADVIO score is retained. High decision coverage does not establish correctness. N/A precision means no predictions for that class.

## Limits and verification

Magnitude varies by hardware, calibration and location. This experiment does not fit the selected classifier’s one-second magnetic-variance features and cannot supply those thresholds. Walking/Running/Cycling-specific accuracy, timestamped doorway transition latency and source-switch correctness remain unavailable on these inputs. Exposed calibration data cannot support an independent-testing claim.

```sh
python3 tooling/verification/adaptive_tracking/calibrate_environment.py --data-root /path/to/exposed/tooling/data --output /tmp/environment-search.json
python3 -m unittest discover -s tooling/verification/adaptive_tracking -p "test_calibrate_environment.py" -v
```

Actual verification: all three scoring tests pass (abstention accounting, absent-daytime behavior, class-absence handling). They verify the tool, not physical sensor accuracy. NumPy version is recorded in the receipt.
