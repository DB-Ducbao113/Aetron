# Production release validation

**Release remains blocked (verified at `43f769a`).** The Architecture-Aware Factorial campaign (`2,358 / 2,358` configurations, `195,624` replays, `361 / 361` contrasts), Phase 2 runtime/worker defect closure, Phase 3 unified application benchmark (`1,752` mixed sessions, `0` diffs vs `ex-w-15552` / `ex-r-00108` / `ex-c-00162` and `b2f2a97`), Phase 4 automated regression suites, and signed iPhoneOS Profile IPA builds (`~/Documents/Aetron-P8/43f769a/`) are complete on `ekf`. No merge or deployment to `main` is authorized until the open physical-device (`P8 F01–F14`, measuring wheel), owner Isar snapshot, `G08`, and `G06 / Z3` gates pass. [Closure handoff](CLOSURE_FINAL_HANDOFF_20261203.md) · [Final application benchmark](FINAL_APPLICATION_BENCHMARK_CLOSURE_20261203.md) · [Current execution ledger](RESEARCH_EXECUTION_STATUS.md)

**Subsequent system verification.** Simulator login, three workout workflows and account-scoped hosted upload passed. Hosted canonical parity failed on a synthetic Cycling record, and independent custody and physical-device gates remain open. The Settings-only fix passed post-change regression. [Final system verification](SYSTEM_VERIFICATION_FINAL.md) · [Hosted discrepancy](SUPABASE_E2E_VERIFICATION.md)

| Gate | Check at final build closure (`43f769a`) |
| --- | --- |
| Architecture-aware selection | **PASS (Exposed Primary).** `2,358 / 2,358` configs (`648` Walking, `270` Running, `1,440` Cycling), `361 / 361` contrasts, `0` failures, `0` expansion triggers; selected `ex-w-15552`, `ex-r-00108`, `ex-c-00162`. [Final summary](ARCHITECTURE_FACTORIAL_FINAL_SUMMARY_20261203.md) |
| Final unified application replay (`43f769a`) | **PASS (0 diffs).** `203/203` Walking, `88/88` Running, `28/28` Cycling + `1,433` secondary regression sessions match both factorial selections and `b2f2a97` (`0` diffs). Negative SHL & ShakeUnlock findings preserved. [Benchmark closure](FINAL_APPLICATION_BENCHMARK_CLOSURE_20261203.md) |
| Flutter static analysis (`43f769a`) | **PASS.** `flutter analyze --no-pub`: `0` issues (`3.0s`). |
| Standard Flutter regression (`43f769a`) | **PASS.** `1,003 passed, 6 skipped, 0 failed` (`--exclude-tags external-data`, `121.06s`), including `77/77` lifecycle, ownership & Isar persistence targeted checks. |
| Full Flutter regression (`43f769a`) | **BLOCKED (owner snapshots).** `1,029 passed, 25 skipped, 2 failed` (`118.01s`) with verified historical/`5af6f6a` fixtures; exact 2 failures are absent owner iPhone snapshots (`isar_device_verification_test.dart`, `inspect_live_iphone_test.dart`). |
| Deno worker suite (`43f769a`) | **PASS.** `153 passed, 0 failed` (`262ms`), including `forestOak_stationary_observational` and `matchesPostgresFloat8RoundTrip()`. |
| Disposable PG 17.11 + PostgREST + Deno HTTP | **PASS.** `35/35` migrations, `6/6` SQL tests, `6/6` stock `extra_float_digits=0` (`client_recording_distance_preserved`), `6/6` `round-trip`, `0_9` HTTP handler + Oak custody. Managed/hosted Edge runtime remains separate. |
| Python verification suites | **PASS.** `63/63` (`integrated_benchmark`), `19/19` (`app_validation`), `3/3` (`p8`), and `check_independent_custody_metadata.py` PASS (`test_html_av05.cjs` `0/1` on default `PATH` without unversioned `python`, `1/1` with `python -> python3`). |
| Final iOS Simulator & signed Profile IPAs | **PASS (build & sign).** Built and `codesign --verify --deep --strict` verified at `43f769a` (`~/Documents/Aetron-P8/43f769a/`, expiring `2026-12-04T23:22:40+07:00`). [Build receipt](p8_build_readiness_20261203.json) |
| G08 nuisance and integrity | **OPEN / FAIL (missing-GNSS).** Synchronized GPS-stationary Oak custody integrated (`0` diffs on Caramaschi); ShakeUnlock missing-GNSS trials (`77/290` sitting, `78/290` standing) remain unmasked. |
| P8 physical F01–F14 & 18 wheel trials | **NOT TESTED (awaiting owner).** Signed field IPA staged for owner iPhone installation and field execution. [Owner checklist](P8_OWNER_FIELD_CHECKLIST_20261201.md) · [Wheel pilot](app_validation/CLOSURE_PHYSICAL_FIELD_PROTOCOL_20261203.md) |
| G06 / Z3 independent validation | **BLOCKED.** Protected Z3 roster empty (`0` members, `0` payloads opened, `0` scores generated) awaiting custodian sign-off & G04 approval. |
| Running empirical distance & step truth | **—.** SHL lacks independent trajectory, native step counter and cadence truth. |

[Gate history](RESEARCH_EXECUTION_STATUS.md) · [Physical-device procedure](P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md) · [Owner final handoff](CLOSURE_FINAL_HANDOFF_20261203.md)
