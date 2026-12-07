# QA-001 — grouped raw-IMU component screening, executed 2026-12-07

**Disposition: EXPLORATORY / REQUEST_CHANGES; QA-001 OPEN; no runtime adoption or native accuracy claim.** The preregistered component experiment was executed on available independent ShakeUnlock and HAPT raw accelerometer/gyroscope traces, with subject-disjoint development/validation/diagnostic groups and all 24 predeclared arms reported. Neither dataset contains the corresponding native cumulative OS step packet boundaries or verified per-footfall timestamps. The experiment **does not solve the recorded WP12 paired native Record integration failure** (second 2.5s native interval credits 5 steps after preceding rotation).

## Sources and exact feature status

| Dataset | Publisher and units | Use | Structural limitations |
|---|---|---|---|
| ShakeUnlock 2014 | [Findling et al., MoMM 2014](https://doi.org/10.1145/2684103.2684122); [publisher raw archive](https://usmile.at/downloads) specifies phone acceleration in m/s², gyro in rad/s and recorded timestamps | Intentional phone shaking while sitting or standing; 580 agreed corrected phone recordings from 29 people | No native count packets, actual footfall labels, neutral stationary-no-shake control or real shake→walk transition; hands hold phone |
| UCI HAPT #341 | [UCI original raw documentation](https://archive.ics.uci.edu/dataset/341/smartphone%2Bbased%2Brecognition%2Bof%2Bhuman%2Bactivities%2Band%2Bpostural%2Btransitions): 50 Hz, body/total acceleration in g, gyro in rad/s, activity labels by 1-based sample intervals | Walking/upstairs/downstairs, sitting/standing/laying; 856 selected intact bouts, 30 people | Waist-mounted Samsung S II; no actual step counts or individual footfall timestamps; no running label; transitions 7–12 excluded |
| Published signal definitions | [Xu et al., Remote Sensing 2022 §2.1](https://doi.org/10.3390/rs14122926) defines acceleration norm `sqrt(ax²+ay²+az²)` and a *different* FFT/peak-based step detector; Aetron `native_motion_validator.dart` defines gyro RMS and vector acceleration variation | Norm is a diagnostic; tests compute gyro RMS, axis-centered vector variation and optional coupling; 2.5s causal windows | **Neither** Xu nor Findling published the 7.5 rad/s, 0.35 ratio and 6.25s native rejection rule. `FROZEN` is a Python *equation proxy*, not execution of Dart runtime on actual native phone packets. |

## Input admission and grouping

The source archive SHA-256s, environment versions and complete arm registry are machine-readable in [`qa001_component_evidence_20261207/receipt.json`](qa001_component_evidence_20261207/receipt.json). The SHA-256 of the ShakeUnlock acceleration archive is `47a6fe4299ad30ded9206738035d9c8e3641da616add32dd06cb9f07fe058ee0` and metadata is `9dcf5a3bb236eb45a6322eab64dc159436f8c180c786d900c4e0ca9a75c67001`, matching the project's earlier manifest. The HAPT original ZIP SHA-256 is `4ac4ae064227c07045a99551876b54d204837e995e298b6488559e209b3deb09`. All external inputs were **read only**; no raw traces or raw member filenames were placed in the artifacts.

An initial strict-source parser improperly rejected every trace containing any equal/reversed timestamp: **519/580 shake trials** rejected, **60** without matching gyro and **one** with incomplete support. It produced **zero eligible ShakeUnlock paired records** and no valid shake comparison. This failed run is retained unchanged under `attempt_0_strict_ingestion/`. A documented pre-success input-QA amendment restored parity with the existing Aetron ShakeUnlock parser: drop only individual non-increasing timestamp rows without interpolation, while counting **4,777 discarded accelerometer rows** and **5,578 discarded gyro rows** across the admitted phone material. The initial non-detailed successful replay is also retained under `attempt_1_original_support/`; a subsequent coverage-audit-only change produced the final outputs and verified that its predictions and grouped summary are **byte-identical** to that successful replay. No threshold, epoch, label or subject split changed in that refinement.

| Group | Eligible ShakeUnlock shake recordings | Eligible HAPT locomotion bouts | Eligible HAPT stationary bouts |
|---|---:|---:|---:|
| Train, subject ID mod 5 = 0/1/2 | 97, 14 subjects | 293, 18 subjects | 216, 18 subjects |
| Validation, ID mod 5 = 3 | 12, 3 subjects | 98, 6 subjects | 72, 6 subjects |
| Diagnostic, ID mod 5 = 4 | 37, 5 subjects | 96, 6 subjects | 72, 6 subjects |
| **Total eligible** | **146/580 (25.2%)** | **487/496 (98.2%)** | **360/360 (100%)** |

The **434 ShakeUnlock exclusions** consist of **60 missing matched phone gyro**, **159 acceleration gaps exceeding 120ms**, **153 insufficient acceleration samples in a 2.5s window**, **54 insufficient acceleration sample spans**, **seven gyro gaps exceeding 120ms**, and **one insufficient acceleration duration/edge**. The nine excluded HAPT bouts are shorter than 6.25s. These denominators are intentionally preserved and **never interpreted as successful detections**. Some ShakeUnlock subjects have no eligible support; thus validation comprises only three people and lacks representation of many conditions. Full per-record reasons and counts are available in `cases.csv` and `receipt.json`.

## All predeclared arms and comparison

The entire 24-arm grid for every split, label and posture/locomotion stratum is in [`summary.csv`](qa001_component_evidence_20261207/summary.csv), with corresponding per-bout classifications in [`predictions.csv`](qa001_component_evidence_20261207/predictions.csv). The primary component predicate is `reject_as_rotation`, so shake rejection is a screening detection on the deliberate-shake task, whereas HAPT locomotion rejection is an *unwanted* activity exclusion; neither is a native step-count metric.

| Arm | Shake train rejected | Shake validation rejected | Shake diagnostic rejected | HAPT locomotion validation wrongly rejected | HAPT locomotion diagnostic wrongly rejected |
|---|---:|---:|---:|---:|---:|
| `A0` always-accept baseline | 0/97 | 0/12 | 0/37 | 0/98 | 0/96 |
| `FROZEN` 7.5 rad/s + 0.35 coupling + 6.25s | 8/97 | 0/12 | 0/37 | 0/98 | 0/96 |
| `GYRO_1_2500` no coupling | 97/97 | 12/12 | 37/37 | **54/98** | **46/96** |
| `GYRO_2.5_2500` no coupling | 95/97 | 12/12 | 37/37 | 0/98 | 0/96 |
| `GYRO_2.5_6250` no coupling | 89/97 | 10/12 | 32/37 | 0/98 | 0/96 |
| `ACC_6_2500` 6m/s² variation | 97/97 | 12/12 | 37/37 | 0/98 | **4/96** |
| `ACC_6_6250` 6m/s² variation | 95/97 | 12/12 | 34/37 | 0/98 | **2/96** |

The held-out diagnostic results were **not used** in selecting the validation favorite. Three arms tie on validation (`ACC_6_2500`, `ACC_6_6250`, `GYRO_2.5_2500`) at 12/12 eligible ShakeUnlock records rejected and 0/98 HAPT locomotion bouts wrongly rejected. The executable lexicographic tie break records `ACC_6_2500` in the receipt; the prereg's accompanying wording about gyro-threshold preference was ambiguous, and its walking-specific wording differs from the actual all-locomotion selection (walking/upstairs/downstairs). Only 25 of the 98 eligible validation locomotion bouts have the walking label. The independent audit found the same lexicographic selection when restricted to walking alone. These deviations are documented, not silently repaired after observing results. The diagnostic shows `ACC_6_2500` wrongly rejects four locomotion bouts while `GYRO_2.5_2500` wrongly rejects none, but **using diagnostic evidence to switch the selected arm would be post-selection leakage**. The alternative remains an exposed comparison only. Preregistration and results were committed together; Git history alone cannot independently verify the temporal freeze. The full sensitivity grid retains over-rejecting arms and their failures.

Participant-macro rejection fractions are recorded for every arm and split. The modest diagnostic sample and the hand-held-vs-waist source difference can make broad source-domain separation appear like shake-versus-gait discrimination. Current data **cannot establish** that any candidate recognizes shaking while preserving genuine hand-held walking/running on the *same* target phone.

Independent audit also identified that the four diagnostic locomotion exclusions of the executable favorite are all downstairs bouts (4/35); walking-only diagnostic exclusions are 0/24. The fixed lexical selection does not strictly implement the preregistration's higher-persistence preference. Treat `ACC_6_2500` as a code-defined exploratory descriptor, not a uniquely prereg-compliant winner. The per-case artifact contains public-dataset subject identifiers, posture/device labels and derived trial-level IMU features, not solely aggregate scores; it contains no original raw trace or private Aetron records. The independent reviewer reproduced five Python tests, verified unique case IDs, non-overlapping subject folds, UNKNOWN predictions on every excluded episode and exact FROZEN/COUPLED identity. Scientific disposition remains exploratory, no native/runtime adoption.

## Reproduction and checks

From `.agent-qa-motion-causality-20261207` with the original local input cache available **read-only** at the parent repository's `tooling/data` path:

```sh
python3 -m unittest discover -s tooling/verification/motion_component_qa001 -p 'test_*.py' -v
python3 tooling/verification/motion_component_qa001/run_grouped.py \
  --shake ../tooling/data/shakeunlock_2014 \
  --hapt-zip ../tooling/data/hapt/uci_341.zip \
  --out docs/qa/pre_field_20261206/qa001_component_evidence_20261207
```

Actual outcomes: **five Python unit tests PASS**, raw replay **exit code zero**, 1,436 cases and 24 arms; `predictions.csv` and `summary.csv` match the preceding successful replay byte-for-byte after coverage-reason refinement. Source package `numpy 2.5.5`, CPython `3.15.0` on macOS; no scikit-learn dependency. Frozen-vs-COUPLED 7.5/6250 per-record identity checked across all 1,436 case records. Standard Flutter QA001 focused tests and their **still-failing WP12 Record test** are separate evidence in [`QA001_NATIVE_INTERVAL_CAUSALITY_GUARD_20261207.md`](QA001_NATIVE_INTERVAL_CAUSALITY_GUARD_20261207.md); the current experiment does not change that code.

## Exact unmeasured endpoints and next gate

The following are **NOT_SUPPORTED** by this dataset and implementation: actual native OS cumulative false count per minute, native sample/packet boundaries, individual footfalls, independent genuine-step retention, sensor clock-domain alignment on a physical iPhone/Android, genuine Running on the same shake-source phone, stationary phone carrying vs intentional shaking, shake-to-walk transitions, treadmill distance, GPS/IMU switching, Auto-Pause, distance/cadence/energy authority, native→Record→Isar→signed-backend-worker persistence, real-world hardware robustness, iOS signing and physical release acceptance. The grouped screen is **not** a scientific accuracy score for Aetron as a fitness app. It does not justify modifying the OS pedometer or moving any of these thresholds into shipping Dart/native code.

**Integration status:** QA-001 remains OPEN High/P1; source guard and its WP12 5-step failure are unchanged. No simulator, emulator, backend, hardware, root repository, `ekf`, `main` or shared branch was modified or deployed by this experiment. An isolated commit, if prepared, contains only this new component experiment/reproducibility evidence and no runtime anti-shake patch.
