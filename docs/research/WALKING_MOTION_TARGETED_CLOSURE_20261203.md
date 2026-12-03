# Targeted Walking motion integrity verification

**2026-12-03 · Target checkpoint `b41d6d1` · G08 still fails for missing-GNSS Walking.** The Record, sensor, IOD, worker, and replay sources match the tested `91d084d` pin. The intervening application changes concern Settings version display. The selected Walking profile remains `ex-w-15552`. [Selected profiles and gates](ARCHITECTURE_FACTORIAL_FINAL_SUMMARY_20261203.md) · [Runtime evidence](SIMULATOR_SENSOR_REPLAY_REPORT.md)

## Exposed replay and fixed controls

The hash-verified exposed subset contains 1,398 unique workouts. The Flutter harness completed its single full-stream test, and the Deno worker wrote a result for every workout with a corresponding Isar readback. The published final-score comparator found zero changed fields across all 1,398 paired rows against the archived `b2f2a97` control. Count MAE on the 219 ordinary Walking records with count references was 24.000 on Oxford (12), 18.453 on Cambridge (117), and 77.400 on the archived PedEval mix (90). The 19 HAPT recordings provide activity labels, with no step-count reference. [Frozen input and reference manifest](final_integrated_system_input_manifest.json) · [Paired field definitions](../../tooling/verification/integrated_benchmark/final_score.py)

| ShakeUnlock posture and mode | Official positive trials | Official steps, client and worker | Positive client distances | Positive worker distances | Xu observations |
| --- | ---: | ---: | ---: | ---: | ---: |
| Walking, standing | 78/290 | 975 | 53 | 0 | 0 |
| Walking, sitting | 77/290 | 986 | 55 | 0 | 0 |
| Running, standing | 0/290 | 0 | 0 | 0 | 5,551 |
| Running, sitting | 0/290 | 0 | 0 | 0 | 5,434 |

ShakeUnlock task instructions supply the stationary zero-locomotion reference. The input contains only phone accelerometer events. Both postures have zero raw GNSS rows, and no native motion or step observations. Standing contributed 101.031 observed minutes and 9.651 official false steps/min. Sitting contributed 117.745 minutes and 8.374 false steps/min. The client credited 612.302 m standing and 637.940 m sitting. The local worker removed unsupported distance in all 108 positive client-distance trials and preserved the same official step counts. Running's independent observer boundary retained the Xu detections as non-authoritative observations. [Replay and archive interpretation](FINAL_APPLICATION_BENCHMARK_CLOSURE_20261203.md)

A fresh **6 passed, 0 failed, 0 skipped** Flutter run on `91d084d` exercised the frozen capture fixtures, GNSS-bracketed rejection and native Running recovery. The GNSS case archived all five stationary Oak steps and credited zero, then credited nine across unbracketed onset, 0.35 m/s partially bracketed slow motion and recovery. The Running control preserved eight native steps at 168 spm with eight separately attributed Xu observations. [Fixed assertions](../../test/wp12_record_causal_replay_test.dart) · [Stationary evidence](AUTOMATED_WALKING_MOTION_INTEGRITY_20261203.md)

| Replay delivery | Auto-Pause times | Auto-Resume times | Saved steps / moving time / distance |
| --- | --- | --- | --- |
| Continuous synthetic Walking, Oak batches | 2.000 s, 13.000 s | 9.915 s, 19.915 s | 40 / 19 s / 30.163 m |
| Continuous synthetic Walking, identical support reported promptly | None | None | 40 / 19 s / 30.163 m |
| Oak batches with a synthetic 6–14 s stop | 2.000 s, 13.000 s | 9.915 s, 19.915 s | 24 / 11 s / 18.098 m |

The stop and continuous-batch controls have the same flag schedule despite different motion support. The startup watchdog can set Auto-Pause before the first positive report. Between batches the three-second step-inactivity rule uses publication timing. The positive batch clears the flag once delivered. The fixture verifies final accounting and distinguishes a live Auto-Pause limitation from nuisance-step authorization. Physical delay and genuine shake-to-walk recovery are unmeasured. [Previously reported timer behavior](WP12_RECORD_TARGETED_20261201.md)

## Candidate disposition

Record credits the selected Oak batch when synchronized stationary GNSS does not fully bracket its capture support. The source remains authoritative in the raw step rows that reach the worker. A periodic shake can satisfy the Oak detector, and the IOD/legacy environment consumers can receive the resulting official count. IOD remains advisory. The live Walking adapter uses the OS pedometer after raw-stream failure, so a simultaneous independent native zero cannot be inferred from the current missing-GNSS replay or from absent OS samples. A blanket rejection of that input path also removes legitimate indoor and GPS-outage Walking.

| Existing fixed comparator | Standing nuisance-positive trials | Qualified genuine Walking | Disposition |
| --- | ---: | --- | --- |
| Oak adapter | 97/290 | 720/833 steps over 52 bouts, 2.596 steps/bout MAE | Adapter reference |
| Continuous three-second Oak support | 92/290 | 720/833, 2.596 MAE | Exceeds 24/290 target |
| Both frozen models veto only on fully supported explicit non-Walking | 73/290 | 720/833, 2.596 MAE | Exceeds 24/290 target |
| Frozen SVM positive gate | 1/290 | 614/833, 4.63 MAE | Degrades genuine Walking |
| Frozen RF-40 positive gate | 3/290 | 612/833, 4.67 MAE | Degrades genuine Walking |

These archived candidate results compare matching detector/adapter inputs, using the adapter's 97/290 reference. The fresh full Record result has its own runtime admission and publication semantics. The research decision allows no production promotion of the failed candidate gates. G08 remains **FAIL**, with the exact retained failure recorded above. The next eligible discriminator needs separately supported, time-aligned evidence covering both nuisance and slow or transitional Walking. Missing or late corroboration cannot count as stationary. The fixed controls above bound the interpretation of independent cadence, onset and recovery claims. [Duration and dual-veto results](RESEARCH_EXECUTION_STATUS.md#533-implementation-review-p3--walking-false-motion-alternative-2026-12-02) · [Classifier trade-off](v2_locomotion/INTEGRATED_FALSE_MOTION_RESULTS.md#genuine-walking-and-transition-evidence) · [Negative adoption decision](v2_locomotion/PRODUCTION_ADOPTION_DECISION.md)

## Reproduction

Logs and per-session outputs are under the private run directory `/private/tmp/aetron-system-verification/motion`. The subset preserves byte-identical content and ordering from the frozen mixed input, selecting all records whose reference dataset is ShakeUnlock, OxfordWPD, Cambridge, PedEval or HAPT. The established input and reference SHA-256 hashes matched the tracked manifest before replay. The subset sensor SHA-256 is `52c24a47a27e717d337fe5633446fa00bb8fd8c7e9be752f215e3ad97164fa9f`. The replay result SHA-256 is `8809c5ba1ef148bb460b7143d7b1e747ceebfa15df753f850f9a11a62ae5cb29`. The capture control observation file SHA-256 is `9081fdbc9f239162f24992b70cf44bed4b72837941405f30a10b2cdd786156d6`.

```sh
python3 tooling/verification/integrated_benchmark/final_replay.py run \
  /private/tmp/aetron-system-verification/motion /private/tmp/aetron-system-motion \
  91d084d9d9e01df1286c24eab0745270e8744a1c

env AETRON_WP12_CAPTURE_CONTROL=true \
  AETRON_WP12_RECORD_OUTPUT=/private/tmp/aetron-system-verification/motion/capture-control.json \
  flutter test --no-pub --concurrency=1 --reporter expanded \
  --dart-define=FLOWFIT_DEBUG_LOCATION=false --dart-define=FLOWFIT_DEBUG_MOCK_PLAYBACK=false \
  test/wp12_record_causal_replay_test.dart
```
