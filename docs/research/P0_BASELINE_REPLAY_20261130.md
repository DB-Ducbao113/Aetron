# P0 baseline replay record

**Run ID** — `P0-149dfb8-20261130`. [Inputs, integrity hashes, tool versions and replay outputs](p0_evidence_20261130.json)

The checkout was clean at `149dfb8c34e1a288cbb020846d408cd783fefe0b` when the baseline began. Its runtime matches `f06a8a39d031115b739c81f4ad3d3da1efeff6df`. Tracked code and fixtures remained at that pin. External public inputs came from previously prepared local caches and the revived historical GPS files came from Git. The raw logs are local under `/tmp/aetron-p0-149dfb8`. The tracked JSON contains outputs with no coordinate traces, private iPhone data or participant filenames. These results are exposed baselines.

## Test outcomes

| Run | Outcome and interpretation |
|---|---|
| `flutter analyze` | No issues. |
| Unconfigured full `flutter test` | **842 passed, 21 skipped, 12 failed.** Nine failures across five suites required two historical GPS CSVs absent from the checkout. Two relied on specific iPhone Isar copies. One was Xu's stationary-noise test. |
| Full suite with both historical CSVs | **851 passed, 21 skipped, 3 failed.** The nine fixture failures cleared. The remaining fixture failures were `isar_device_verification_test.dart` and `inspect_live_iphone_test.dart`. The Xu stationary tremor/noise test failed again. It expects zero step events and got positive detections. The historical IOD latency fluctuation did not recur. |
| Release-style targeted Flutter regression | **145 passed, 1 skipped, 1 failed**, the same Xu stationary test. Covers trajectory preprocessing/GNSS integration, continuity, IOD workout integration, cadence/step fallback, stationary calories/gaps, metric parity, recording durability, codec and stop finalization. Host debug VM with release location flag. |
| Public-data batch | **20 passed** among 10 suite files, including app/runtime components and comparisons. Passing test assertions mean the benchmark ran and satisfied its assertions. The scientific discrepancies appear in the results below. Additional author/reference reruns cover Oak, Spang and two Google codec fixtures. |
| Focused GPS finalizer and worker | **3/3 cohort runs** completed. Worker selected the client recording for **24/24** segments and preserved km. Cases exercise Dart services and TypeScript worker logic, with no live database/HTTP path in this run. |
| Deno | **35 passed, 0 failed** across deterministic-finalize and both route-correction test files. Of these, 30 are deterministic worker tests. |

The historical reports used different configurations and sometimes private local artifacts. The fresh checkout's initial failure count was therefore higher than the historical **850/21/4**. The restored full run narrows it to three with identifiable causes. Targeted and full-suite counts overlap.

## Reproduced results and claim limits

| Evidence | Pinned P0 result | What the test establishes |
|---|---|---|
| P02 NIS / Piché | ≤1e−10 absolute tolerance across 20,000 2D vectors. Seeded reconstruction of linear simulation gives **2.494% / 26.228% / 39.632%** Table 1 upper tails for three settings. Published Table 1 tails are **3% / 27% / 27%**. Table 2 also remains discrepant. | Formula parity and trends. Aetron's one-sided policy differs from the paper tests. Published numerical reproduction remains unresolved. |
| P01 on/off and P02 isolated | **2,694** common Walking epochs with active replay. Legacy EKF with or without P01 gives **10.181 m** RMSE and P01 removes no additional fix in the cohort. P01+P02 gives **3.432 m** and raw **2.113 m**. Mean adjacent-pair distance error **1.336%** with P01/P02 vs **4.150%** raw. | Shared production function replay with defined held-last behavior and no app lifecycle. Adjacent-pair error and aggregate recorded distance are different metrics. |
| Stationary GPS | Hervanta **4/6** static windows at zero guarded meters vs **2/6** before guard. Two nonzero cases **10.353 m** and **3.047 m**. | Independent stationary scenario evidence. The 60 s windows nest inside full recordings. Moving cases are guard comparisons without exact surveyed distance. |
| P03 S2 | S2 vs linear **2.116 vs 2.108 m** Walking (2,150 masked epochs) and **4.481 vs 4.448 m** Cycling (1,105). Figure 4d and numeric parity assertions pass. | B01/B02 for interpolation core. Gap display accuracy on this protocol favors linear slightly. Masked samples are from the same repeated route groups. |
| Forest Oak | **504/509** exact port matches, max difference **1 step**. **97/290** standing shake recordings produce steps via Oak adapter. | Fresh Forest Python author-code replay regenerated the exact same input/expected-count fixture bytes. Reference port parity and negative behavior comparison. The 509-record fixture mixes Oxford 12, Cambridge 117, PedEval 90 and ShakeUnlock standing 290. This is neither the original paper cohort nor a live iPhone. |
| Xu Table 5 | Constrained **flat-run subgroup** (5 recordings) Y **98.94%**, offline reconstruction Y′ **98.34%**, Z1 **98.69%**. Unconstrained **full cohort** (25) Y **98.35%**, offline Y′ **85.13%** using repository labels / **84.85%** with the paper label, Z1 Xu **86.24%** using repository labels. | Same trace families with the reference-count difference for recording 8. The constrained all-25 harness mixes Oxford and Xu by task and cannot be reported as Xu-only. The free-hand deficit is 12.11 pp without implying the streaming approximation has exact original preprocessing. |
| False steps | Xu and Oxford each produce positive steps in **289/290** standing ShakeUnlock trials. Xu also fails the synthetic stationary regression. | A combination of labeled nuisance behavior and deterministic regression. Dataset placement and lack of genuine transition labels limit adoption claims. |
| Cadence and length | ULISS 1,502 strides, cadence **19.23 vs 7.64 spm** MAE (window proxy vs spectral). Adaptive step-length MAE **10.95 cm** vs height fallback **9.54 cm**. | Historical proxy reproduced. It does not exercise the full live Oak/OS cadence policies. No ranking of total workout distance from per-step error alone. |
| PDR | 28 masked 10 s ULISS gaps. Relative position RMSE hold/CV/PDR/gyro PDR **8.01/5.91/4.80/4.11 m**. Gap distance MAE CV vs gyro PDR **2.53/2.77 m**. | Independent real-IMU component replay with simulated GNSS outages. Relative position can improve while total traveled distance worsens. |
| Stop/move | STAGA first 40k chronological subset, 20k validation + 20k test. Causal Zheng/IMM test STOP F1 **95.68%/93.74%**, median matched stop delay **120/20 s**. | Historical split with validation-selected comparators, already exposed. The separate BSD-licensed author replay yielded **97.40%** GPS-only and **97.44%** with motion over 122,808 epochs, using centered windows and excluding stops shorter than 63 s. Neither represents the three-second Record ticker. |
| IOD | iOS baseline Macro-F1 **76.36% CIOD** (201,731 epochs / 13 recordings), **48.46% HAR-PMD** (31,250 / 52 recordings of 13 subjects), **85.79% ADVIO** (1,619 / 8 routes), or **19.95% ADVIO** without location/pressure. | Pooled per-class outcomes with abstentions and paired cluster estimates in the JSON. CIOD/HAR-PMD use projected iOS features from Android data. ADVIO iPhone channels are closer to runtime, with route-level proxies. No causal doorway-latency evidence. |
| Google Polyline | **14 segments / 2,228 points** match the pinned Google codec exactly at precision 6. Maximum coordinate error after decode **0.074 m**. | Display-cache codec parity. |
| MET and finalization | Dart and worker table/reference assertions pass. GPS zero and delivery paths exercise the selected recorded-distance contract. | Table lookup and behavioral consistency, with physiological validity and production rollout outside this evidence. |

### Recorded GPS distance and position

Percentages are the mean of per-segment absolute percentage errors on nonzero reference routes. Position RMSE uses common epochs within each replay. AEKF position and live distance measure different outputs. The Fixed Alpha baseline is the legacy route-emitting branch for distance, with nine zero-meter routes in the TU Wien Walking cohort.

| Cohort | Segments / shared position epochs | RMSE raw / Fixed Alpha / AEKF (m) | Distance MAPE raw / Fixed Alpha / recorded (%) |
|---|---:|---:|---:|
| TU Wien Walking, phase RTK | 10 / 1,535 | 2.06 / 9.41 / 2.61 | 6.05 / 94.28 / 1.14 |
| TU Wien Cycling, phase and code RTK | 10 / 2,113 | 5.15 / 7.30 / 7.47 | 21.09 / 25.60 / 14.43 |
| PedROAM Walking, GNSS/INS | 4 / 3,066 | 16.09 / 56.21 / 16.45 | 8.28 / 59.18 / 7.63 |

The 1,535-epoch Walking cohort here is defined by the finalizer replay, while the P01/P02 ablation uses 2,694 Walking epochs and its own coverage policy. The [saved-distance harness](../../tooling/benchmark/gps_saved_distance_replay_test.dart) and [worker harness](../../tooling/benchmark/gps_saved_distance_worker.ts) expose the pairing and boundaries. Same-value persistence addresses accounting. Positional and distance accuracy still depend on reference cohort and coverage.

## Reproduction commands

Run at the pinned checkout from the repository root with Flutter 3.47.1 and Deno 2.9.7. Obtain public inputs according to the [registry](P0_RESEARCH_REGISTRY_20261130.md), [published method instructions](PUBLISHED_METHOD_BENCHMARK_20261128.md#chạy-lại) and [distance preparation instructions](GPS_FROM_SENSOR_TO_SAVED_RESULT.md#chạy-lại-phép-replay-quãng-đường). Some prepared research corpora are locally cached, including the prepared TU Wien Walking exports and IOD epoch files. Check their observed digests against the run manifest. The manifests identify this run even where a publisher-signed source-to-cache mapping is missing. The Cycling selected-entry archive regenerated all ten normalized sessions byte for byte. The local 64 KiB file named `datasets.zip` is incomplete. Use the validated selected-entry cache or the full publisher archive, with its recorded MD5.

```sh
export PATH="$HOME/development/flutter/bin:$PATH"
out=/tmp/aetron-p0-replay
mkdir -p "$out"
flutter analyze
flutter test --reporter json > "$out/flutter.jsonl"
deno test --allow-env --allow-net \
  backend/supabase/functions/deterministic-finalize-worker/index_test.ts \
  backend/supabase/functions/route-correction-worker/hmm_map_matcher_test.ts \
  backend/supabase/functions/route-correction-worker/index_test.ts
```

For the full test rerun with fixtures, restore the following two paths from `5af6f6a` in an isolated checkout. Verify their SHA-256 against the manifest, then run `flutter test --no-pub --reporter json`. The fixtures are historical regression only and must not be published with new evidence.

- `exports/research_7_sessions/aetron_7_new_sessions_raw.csv`
- `exports/aetron_raw_gps_combined.csv`

```sh
export TU_WIEN_DATA=tooling/data/tu_wien_scientific
export TU_WIEN_CYCLING_DATA=tooling/data/tu_wien_scenarios_20261117/bike_latest
python3 backend/tests/hervanta_gps_cases.py \
  tooling/data/grenier_hervanta_20261130/hervanta-selected.zip \
  --export-fixes "$out/hervanta.json"
export HERVANTA_GPS_FIXES_JSON="$out/hervanta.json"
export AETRON_XU_DATA=tooling/data/xu_step_counting_20261118
export AETRON_XU_UNCONSTRAINED_DATA=tooling/data/xu_step_counting_unconstrain
export AETRON_SHAKE_DATA=tooling/data/shakeunlock_2014
export AETRON_SHAKE_TRIAL_OUTPUT="$out/shake.json"
export AETRON_ULISS_DATA=tooling/data/uliss_zcbiib/Geoloc_ds022023
export AETRON_ULISS_PVT=tooling/data/uliss_zcbiib/nav_pvt
export AETRON_STAGA_CSV=tooling/data/staga/staga_gps_aggregated.csv
export AETRON_STAGA_REPORT="$out/staga.json"
export AETRON_CIOD_CSV=tooling/data/ciod/Data_Supporting_IOD_DL_MTSC_JIoT.csv
export AETRON_HAR_PMD_EPOCHS=tooling/data/har_pmd/public_iod_epochs.csv
export AETRON_ADVIO_EPOCHS=tooling/data/advio/public_iod_epochs.csv
export AETRON_IOD_REPORT_DIR="$out/iod"
# Generate the Oak fixture using the pinned Forest repository and the options
# in "Phương pháp được chọn cho Đi bộ" in the saved-result research report.
export AETRON_OAK_FIXTURE="$out/oak-reference.jsonl"
export AETRON_OAK_RESULT="$out/oak.json"

flutter test --no-pub --concurrency=1 --reporter expanded \
  --dart-define=FLOWFIT_DEBUG_LOCATION=false \
  test/gnss_piche_consistency_benchmark_test.dart \
  test/fritsch_carlson_paper_benchmark_test.dart \
  tooling/benchmark/gnss_p01_p02_active_replay_test.dart \
  test/xu_published_step_benchmark_test.dart \
  tooling/benchmark/shake_step_detectors_test.dart \
  tooling/benchmark/forest_oak_runtime_replay_test.dart \
  test/renaudin_uliss_benchmark_test.dart test/uliss_pdr_outage_benchmark_test.dart \
  test/staga_published_stop_benchmark_test.dart \
  test/iod_cross_platform_public_benchmark_test.dart

GPS_REPLAY_RESULT="$out/walk.json" \
  flutter test --no-pub --dart-define=FLOWFIT_DEBUG_LOCATION=false \
  tooling/benchmark/gps_saved_distance_replay_test.dart
TU_WIEN_DATA="$TU_WIEN_CYCLING_DATA" GPS_REPLAY_ACTIVITY=cycling \
  GPS_REPLAY_INCLUDE_CODE_RTK=true GPS_REPLAY_RESULT="$out/cycle.json" \
  flutter test --no-pub --dart-define=FLOWFIT_DEBUG_LOCATION=false \
  tooling/benchmark/gps_saved_distance_replay_test.dart
GPS_REPLAY_DATA=tooling/data/pedroam/normalized_0423_pm \
  GPS_REPLAY_REFERENCE_ROLE=PedRoamRigGnssIns GPS_REPLAY_COMPARE_VARIANTS=true \
  GPS_REPLAY_RESULT="$out/pedroam.json" \
  flutter test --no-pub --dart-define=FLOWFIT_DEBUG_LOCATION=false \
  tooling/benchmark/gps_saved_distance_replay_test.dart
for cohort in walk cycle pedroam; do
  deno run --allow-read="$out" tooling/benchmark/gps_saved_distance_worker.ts \
    "$out/$cohort.json" > "$out/$cohort-worker.json"
done
```

```sh
flutter test --no-pub --concurrency=1 --reporter expanded \
  --dart-define=FLOWFIT_DEBUG_LOCATION=false \
  test/trajectory_preprocessing_runtime_integration_test.dart \
  test/gnss_correction_runtime_integration_test.dart \
  test/gps_raw_signal_continuity_test.dart test/iod_workout_integration_test.dart \
  test/stationary_calories_and_gps_gaps_regression_test.dart \
  test/step_sensor_robustness_test.dart \
  test/research_walking_step_sensor_adapter_test.dart \
  test/xu_running_step_detector_test.dart test/workout_data_consistency_test.dart \
  test/recording_durability_test.dart test/polyline_compression_service_test.dart \
  test/workout_stop_resilience_test.dart
```

### Author and specification reruns

Clone the three references at the exact commits in the JSON and use the [Forest preparation command](GPS_FROM_SENSOR_TO_SAVED_RESULT.md#phương-pháp-được-chọn-cho-đi-bộ) with Oxford, Cambridge, PedEval and ShakeUnlock. The run used Python 3.11 with NumPy 1.26.4, SciPy 1.13.1, pandas 2.2.3, ssqueezepy 0.6.6, `SSQ_PARALLEL=0` and 10 s bouts. The regenerated fixture and prior input hashes agree. Hervanta's regenerated fixture also matches the input hash. PedEval's locally prepared 90 label sessions were read in the regeneration, with the paper cohort discrepancy retained.

The [Spang author runner](../../test/helpers/benchmark/staga_author_replay.py) read the source-matched STAGA CSV. Run it against the pinned repository with Python 3.11, NumPy 1.26.4, SciPy 1.11.4, pandas 1.5.3 and geopandas 0.14.4, first without then with `--motion`. The [Google reference procedure](PUBLISHED_METHOD_BENCHMARK_20261128.md#met-và-nén-tuyến) was rerun separately on `walk.json` and `pedroam.json`, using the matching reference data and the original Aetron display cache test.
