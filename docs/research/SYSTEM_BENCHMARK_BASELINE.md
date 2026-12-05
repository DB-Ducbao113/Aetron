# AETRON System Benchmark — Recorded PRE Baseline Diagnostics

**Purpose:** actually executed, previously exposed historical development evidence. **Not** an official independent benchmark, protected holdout, complete mobile application evaluation or Full Thesis acceptance.

- Run ID: `run-20261205T141438Z-2c3dcd164e20`
- UTC capture: `2026-12-05T14:14:38.127569+00:00`
- Engine: `pre-thesis`
- Source Git SHA: `52b774a877fb0898836e82a51ec6a774a5af9246`
- Algorithm: `Aetron PRE confidence-fixed-alpha @ 52b774a`
- Engine registration: `HISTORICAL_PRE_PROXY`
- Engine configuration SHA-256: `a9b9aa2a314ca9f7d9f45f209d430f0511029a4a3a16ec10fa0d558d5da1058e`
- Data manifest SHA-256: `fbc9e8ddd9a04701d5edb9b62e0e55fc0938e569fe31298efe87586df8afeec1`
- Benchmark version: `1.0.0`
- Scoring source SHA-256: `LEGACY_RECEIPT_UNAVAILABLE`
- Methodology SHA-256: `11401137afcce5edec1fb21b2db88b58718ef9d0948258e2917ee708f2576ac4`
- Designation: `EXPOSED_DEVELOPMENT`
- Execution scope: all locally admitted dataset groups
- Source recording/view units: 460
- Module-level attempted units: 1840
- Module-level EVALUATED: 222
- Module-level NOT_TESTED: 1435
- Module-level UNAVAILABLE: 183
- Module-level ENGINE_FAILURE: 0

The historical PRE pin corresponds to Aetron's 2026-10-13 Fixed Alpha tracking source audited in `FINAL_ALGORITHM_SUMMARY.md`. It is an actual historical revision, but equivalence to the original thesis submission binary has not been independently established. Only a compatible limited host replay of the real Dart domain services was executed.

## Standardized metric support

| Metric | Recorded value | Physical groups | Datasets | Status |
|---|---:|---:|---:|---|
| Outdoor Walking MAPE | 9.5537 | 203 | 2 | AVAILABLE |
| Outdoor Running MAPE | NOT_TESTED | 0 | 0 | NOT_TESTED |
| Outdoor Cycling MAPE | 18.5345 | 4 | 1 | AVAILABLE |
| Indoor Walking MAPE | NOT_TESTED | 0 | 0 | NOT_TESTED |
| Indoor Running MAPE | NOT_TESTED | 0 | 0 | NOT_TESTED |
| Walking step-count error | NOT_TESTED | 0 | 0 | NOT_TESTED |
| Running step-count error | NOT_TESTED | 0 | 0 | NOT_TESTED |
| Environment macro F1 | NOT_TESTED | 0 | 0 | UNAVAILABLE |
| Indoor-to-Outdoor latency | NOT_TESTED | 0 | 0 | NOT_TESTED |
| Outdoor-to-Indoor latency | NOT_TESTED | 0 | 0 | NOT_TESTED |
| Mixed-route distance error | NOT_TESTED | 0 | 0 | NOT_TESTED |

Values are dataset-balanced macro means of physical session/group means, not 203 independent participants or 14 independent cycling rides. A missing value is never interpreted as zero error.

## Per-dataset module support

| Dataset | Module units | Evaluated | Not tested | Unavailable | Engine failures |
|---|---:|---:|---:|---:|---:|
| advio | 32 | 0 | 24 | 8 | 0 |
| caramaschi | 812 | 198 | 614 | 0 | 0 |
| ciod | 340 | 0 | 255 | 85 | 0 |
| har-pmd | 208 | 0 | 156 | 52 | 0 |
| shl-running | 352 | 0 | 314 | 38 | 0 |
| tu-wien-cycling | 56 | 14 | 42 | 0 | 0 |
| tu-wien-walking | 40 | 10 | 30 | 0 | 0 |

## Scoped distance error components

| Activity | MAE (m) | RMSE (m) | Signed bias (m) | Physical groups |
|---|---:|---:|---:|---:|
| Walking | 38.4070 | 38.4070 | -18.7675 | 203 |
| Running | NOT_TESTED | NOT_TESTED | NOT_TESTED | 0 |
| Cycling | 26.2502 | 26.2502 | -7.4288 | 4 |

## Largest supported Walking/Cycling MAPE recordings

| Dataset | Session | Reference tier | MAPE |
|---|---|---|---:|
| tu-wien-cycling | `tu-cycling/phase_code/dataset_05/Google Pixel 7 Pro` | phase_code | 115.888% |
| caramaschi | `11_11` | single | 100.000% |
| caramaschi | `10_13` | single | 95.611% |
| caramaschi | `10_11` | single | 94.209% |
| caramaschi | `11_9` | single | 93.553% |
| caramaschi | `3_8` | single | 91.410% |
| caramaschi | `8_4` | single | 84.638% |
| caramaschi | `3_5` | single | 75.105% |
| caramaschi | `17_0` | single | 70.358% |
| caramaschi | `10_9` | single | 67.432% |

## Scientific and implementation limitations

- All seven sources were previously exposed during development. The independent readiness audit remains `HOLD`; these measurements must not be used as protected acceptance or empirical validation.
- Caramaschi independent wheel lengths are outdoor Walking route references only. They do not validate indoor step distance. Partial streams and unsupported GPS fields are exposed explicitly.
- TU Wien Walking phone windows share physical paths, while TU Wien Cycling has 14 correlated reference views spanning four rides. The aggregate clusters physical group IDs.
- SHL supplies Running activity and some independently annotated scene intervals, but no measured Running route distance. CIOD has ordinal, untimed scene rows. HAR-PMD/ADVIO are normalized environment context streams, not a live mobile workout.
- The historic PRE environment subsystem was not exercised in the scoped Dart host harness. Its classification cells are `UNAVAILABLE` when references exist, never fictitious zero F1.
- No initial historical source has independently counted steps paired with verified native platform input and indoor distance, or physically timestamped Indoor↔Outdoor crossover truth. These measurements remain `NOT_TESTED`.
- Host replay exercises actual Aetron Dart domain components, not OS permissions, complete Record/Isar/cloud worker, or background application execution. These require physical Field Evaluation and complete-system integration evidence.

## Reproduce and inspect

```bash
python3 aetron-benchmark inventory
python3 aetron-benchmark validate
python3 aetron-benchmark run --engine pre-thesis
python3 aetron-benchmark report --run run-20261205T141438Z-2c3dcd164e20
python3 -m unittest discover -s tooling/verification/integrated_benchmark/system_benchmark -p 'test_*.py' -v
```

Run artifacts live under ignored `tooling/data/system_benchmark/results/<run-id>/`. Each attempt receives a new result folder, and JSON/CSV/SVG artifacts have no raw scientific archive copies. A baseline with no scoring-source receipt is retained as a legacy diagnostic and is ineligible for direct method-locked comparison until rerun with the complete SHA-256 receipt.
