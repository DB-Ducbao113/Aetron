# Final system regression

## Latest runtime regression, 4 December 2026

Ran the applicable automated commands in a clean detached checkout of `e8eb18d469ffb484a0cfee693d06d176070f05cb`. The full run used the same previously verified historical fixture links. Test totals exclude hidden loading and setup events. [Machine-readable results and log digests](SYSTEM_VERIFICATION_RESULTS.json)

| Suite | Passed | Skipped | Failed |
| --- | ---: | ---: | ---: |
| Flutter analysis | 0 issues | — | 0 issues |
| Flutter standard, `--exclude-tags external-data` | 1,009 | 6 | 0 |
| Flutter full, with registered historical fixtures | 1,035 | 25 | 2 |
| Exposed public IOD supplement, CIOD, HAR-PMD and ADVIO | 4 | 0 | 0 |
| Flutter capture-time, strict WP14 and strict step ingress | 12 + 26 + 5 | 0 | 0 |
| Flutter isolated field mode and retained simulator re-export | 3 + 1 | 0 | 0 |
| Deno worker functions | 153 | 0 | 0 |
| Python integrated benchmark, app validation and P8 | 63 + 31 + 4 | 0 | 0 |
| Node AV-05 and scientific registry/source QA | 1 + 2 | 0 | 0 |

The two full-run failures are `isar_device_verification_test.dart` and `inspect_live_iphone_test.dart`. Their physical iPhone inputs remain absent at `/tmp/iphone_post_launch/Documents/default.isar` and `/tmp/iphone_live_check/Documents/default.isar`. The standard runner took 117.120 s, the full run 120.048 s and the supplemental exposed IOD run 320.593 s. The scoped capture-time and WP14 checks overlap the standard or full test sources and use their registered compile-time flags. The P8 export checks use separate tooling test entry points. Private logs are in `/private/tmp/aetron-remaining-20261204/`. [Owner snapshot protocol](AUTOMATED_FLUTTER_REGRESSION_20261203.md)

The complete exposed application replay preserved the registered saved metrics on all 1,752 sessions. The original frozen comparator flagged the changed Walking timing diagnostic. The latest signed build, browser QA and disposable transport checks have their own receipts. [Integrated replay](INTEGRATED_BENCHMARK_PARITY_20261204.md) · [Field signing](system_verification_evidence/isolated-field-profile-20261204.json) · [Browser QA](RESEARCH_PRESENTATION_QA_20261204.md)

## Prior regression campaigns

**2026-12-03, Asia/Ho_Chi_Minh.** Host regression ran in a detached checkout of `87ebd83231758894eb30a17ac6cafa385bba3d48`. The Dart, native iOS, backend, test, and dependency-lock paths at that checkpoint matched the frozen application runtime `43f769adfbd86ef481e9883610e62d0deb652744`. Flutter 3.47.1 and Dart 3.13.1 ran on arm64 macOS with one Flutter worker. The two pre-existing working-tree edits were outside the test checkout.

## Fresh results

| Suite | Outcome | Passed | Skipped | Failed | Reporter |
| --- | --- | ---: | ---: | ---: | --- |
| Flutter analysis | PASS, 0 issues, 8.5 s | — | — | 0 issues | `flutter-analyze.log` |
| Standard Flutter | PASS, 140.84 s | 1,003 | 6 | 0 | `flutter-standard.jsonl` |
| Full Flutter with verified historical inputs | BLOCKED, exit 1, 102.81 s | 1,029 | 25 | 2 | `flutter-full.jsonl` |
| Flutter lifecycle, ownership, and host Isar | PASS, 5.63 s | 77 | 0 | 0 | `flutter-targeted.jsonl` |
| Python benchmark verification | PASS | 63 | 0 | 0 | `python-integrated.log` |
| Python app validation | PASS | 19 | 0 | 0 | `python-app-validation.log` |
| Python P8 evidence tooling | PASS | 3 | 0 | 0 | `python-p8.log` |
| Node AV-05 before and after test-runner fix | FAIL then PASS | 0 → 1 | 0 | 1 → 0 | `av05-node-before.log`, `av05-node-after.log` |
| Presentation registry and source QA | Both PASS | 2 | 0 | 0 | `presentation-registry.log`, `presentation-sources.log` |

The targeted run covers 20 Record causal replay, six GNSS selection, four step tracking lifecycle, eight native IOD lifecycle, 28 stationary/calorie/GPS-gap, and 11 persistence/synchronization tests. Those counts overlap the full and standard suites. Presentation checks verified 257 registry entries, 29 chart definitions, 130 row oracles, ten input digests, and 100 immutable links.

The full suite's two actual assertion failures were file-existence checks in `isar_device_verification_test.dart` and `inspect_live_iphone_test.dart`. They require the owner's fresh physical iPhone exports at `/tmp/iphone_post_launch/Documents/default.isar` and `/tmp/iphone_live_check/Documents/default.isar`, respectively. Two opt-in phone audit checks were also skipped without `AETRON_PHONE_AUDIT_DIR`. Physical evidence retains its own status. The 25 full-run skips also include opt-in research input and flag gates and an unimplemented widget construction test placeholder. [Published fixture and snapshot protocol](AUTOMATED_FLUTTER_REGRESSION_20261203.md)

Before the full run, SHA-256 checks matched all ten pinned historical inputs: two GPS exports, four CAP-ALSTM model files, and four directory manifests (16 CAP-ALSTM files, 14 DeepIOD files, 181 PedEval files and 34 archived Isar files). The two CSVs also matched `git show 5af6f6a:<path>` byte for byte. Only Git-ignored links supplied these fixtures. [Pinned input manifest](p7_final_deterministic_regression_evidence_20261201.json)

The AV-05 HTML/JS regression failed with `spawnSync python ENOENT` because its evaluator bridge invoked the unversioned interpreter. Changing the test runner to invoke `python3` allowed the existing evaluator and HTML assertions to pass on the same default PATH. The regression covers schema rejection, two same-mode records, zero reference, missing fields and failed integrity. [AV-05 test](../../tooling/verification/app_validation/test_html_av05.cjs)

## Commands and local evidence

```sh
flutter pub get --offline --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub --concurrency=1 --exclude-tags external-data --reporter json
flutter test --no-pub --concurrency=1 --reporter json
flutter test --no-pub --concurrency=1 --reporter json \
  test/wp12_record_causal_replay_test.dart \
  test/gnss_research_runtime_selection_test.dart \
  test/step_tracking_lifecycle_validation_test.dart \
  test/iod_native_sensor_lifecycle_test.dart \
  test/stationary_calories_and_gps_gaps_regression_test.dart \
  test/wp16_g04_persistence_sync_test.dart
python3 -m unittest discover -s tooling/verification/integrated_benchmark -v
python3 -m unittest discover -s tooling/verification/app_validation -v
python3 -m unittest discover -s tooling/verification/p8 -v
node tooling/verification/app_validation/test_html_av05.cjs
python3 docs/scientific_presentation/evidence/verify_benchmark_registry.py
python3 docs/scientific_presentation/qa/check_sources.py
```

Private logs and issued receipts are in `/private/tmp/aetron-system-verification/regression/`. Flutter emits some native `Shell:` lines alongside the JSON reporter records. Counts use visible `testDone` events and retain the final runner status. The standard log SHA-256 is `fd62b60f76dd93843d516619a894d9d05fc359f1aa7518cbeca583dd91047389`, the full log `4af663dbeb00864cc30bdbb3c22575a56b6d514bc4c5716f8833e3bcd80d61ed`, and the targeted log `9142cdd07484a38a50e68fc786c49c5cec50ba6e23269271e7cfc86ff877b757`.

## Published evidence audit

- Verified SHA-256 and registration joins for all **759 receipt/archive pairs named in the final factorial manifest**. They covered all **2,358** registered configurations exactly once (648 Walking, 270 Running, 1,440 Cycling). Verified the three ranking CSVs, the interaction artifact, the full factorial score report and three mode score artifacts. The present store has 803 receipt files and 2,501 unique physical configurations, including historical work outside the factorial roster. The older summary cites a broader audit snapshot of 783 receipts and 2,457 configurations. Those store-wide counts differ, while the manifested factorial sample size is reproducible. This audit did not rerun the selection search. [Final evidence manifest](architecture_factorial_final_evidence_20261203.json) · [Historical audit summary](ARCHITECTURE_FACTORIAL_FINAL_SUMMARY_20261203.md#3-interaction-contrasts--audit-verification)
- Verified all five final application artifact digests and the three embedded JSON payloads against the published receipt. Invoking `final_score.py` against the retained selected outputs, registered confirmation inputs and auxiliary inputs regenerated both the 1,752-session mixed-cohort report and session CSV byte for byte. The legacy archive scope and its negative results are preserved. [Published application receipt](final_application_benchmark_20261203.json)
- Re-scored all **28** retained Cycling outputs with `cycling_support`, `score_application_row` and `cohort`. All four complete tier records exactly matched `primary_comparison.modes.cycling.tiers`. The RTK input passed the frozen checksum and coordinate join. The legacy mixed scorer uses horizontal chords between consecutive matched phone-epoch positions on a nominal one-second grid. The factorial scorer uses horizontal distance divided by the actual interval (0.75–1.25 s) between consecutive original RTK positions and joins the speed to the matched right endpoint. A withheld phone fix may supply the preceding RTK reference in a masked tier. [Factorial protocol](EXHAUSTIVE_CONFIGURATION_SEARCH_PROTOCOL.md#scoring-and-ordering) · [Corrected application summary](FINAL_APPLICATION_BENCHMARK_CLOSURE_20261203.md#2-primary-cohort-results-43f769a-unified-app-vs-factorial-selection-vs-b2f2a97-control-vs-published-benchmarks)

| Cycling stratum | Legacy mixed nominal support and MAE | Registered RTK support and MAE |
| --- | --- | --- |
| Phase-only native | 675 epochs, 0.121552 m/s | 789 epochs, 0.129966 m/s |
| Phase-only masked | 663 epochs, 0.123577 m/s | 781 epochs, 0.131191 m/s |
| Phase-plus-code native | 1,823 epochs, 0.501155 m/s | 2,103 epochs, 0.478299 m/s |
| Phase-plus-code masked | 1,793 epochs, 0.525587 m/s | 2,083 epochs, 0.504524 m/s |

The primary comparison table now uses the registered RTK endpoint. The regression suite is green within its standard scope and blocked for the physical-snapshot assertions. Backend, simulator, and device-build execution have their own verification records. Scientific acceptance and production release remain subject to the existing gates. [Release gates](PRODUCTION_RELEASE_VALIDATION.md)

## After the Settings version correction

Identical Settings patch tested on `039d5ad` in the historical-fixture checkout and built as `853640c` in the simulator checkout. The patch was integrated as `7a9b83a` on `ekf`. A fresh `flutter analyze --no-pub` reported zero issues. An additional version-header assertion brings the standard run to **1,004 passed, 6 skipped, 0 failed** (95.999 s). The full run produced **1,030 passed, 25 skipped, 2 failed** (101.199 s). The same two failed assertions require the missing physical iPhone Isar files. The focused Settings run passed **21/21** and the rebuilt simulator displayed the installed version. Log names use the prefix `flutter-post-ui-` in the same private directory. [Simulator verification](SIMULATOR_FUNCTIONAL_TEST_REPORT.md) · [Log manifest](system_verification_evidence/manifest.json)

A supplementary opt-in IOD attempt was interrupted during CIOD. The clean retry on the same Settings patch finished **4 passed, 0 failed, 0 skipped** in 363.999 s. It covered the warm-up recall assertion and the frozen exposed CIOD (201,731 epochs, 13 recordings), HAR-PMD (31,250 epochs, 52 recordings) and ADVIO (1,619 epochs, eight recordings) inputs. The independent HAR-PMD/ADVIO subset retry also passed **2/2**. The command was `flutter test --no-pub --concurrency=1 --reporter json test/iod_cross_platform_public_benchmark_test.dart` with `AETRON_CIOD_CSV`, `AETRON_HAR_PMD_EPOCHS`, `AETRON_ADVIO_EPOCHS` and `AETRON_IOD_REPORT_DIR` set to the registered local files and a private output folder. These are exposed engineering replays. [Registered IOD scope](WP13_G04_20261201.md) · [Log manifest](system_verification_evidence/manifest.json)
