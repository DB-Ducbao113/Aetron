# Final Implementation and Validation Closure — Owner Handoff (`43f769a`)

**Published:** 2026-12-03 · **Final Frozen Build Commit (`ekf`):** `43f769adfbd86ef481e9883610e62d0deb652744` (`43f769a`) · **Tree:** `3e74d0e0837bb51136b8838dcaa3c9438db84e5b`.

> [!IMPORTANT]
> **Release status remains BLOCKED for `main`.** Physical iPhone testing (`P8 F01–F14`), the 18-trial measuring-wheel pilot, the two missing owner-device Isar snapshot tests (`isar_device_verification_test.dart`, `inspect_live_iphone_test.dart`), independent protected `Z3 / G06` validation, and missing-GNSS nuisance resolution (`G08`) remain incomplete/blocked.

---

## 1. Phase 1–5 Closure Summary

1. **Phase 1 — Factorial Research Evidence (`0b5c763`):** Completed all **`2,358 / 2,358`** registered configurations (`195,624` replays, `361 / 361` interactions, `0` execution failures, `0` duplicates, `0` expansion triggers). Parsimony (`fewer_substitutions = 0`) selected current defaults across all three modes: Walking **`ex-w-15552`** (`270/648` eligible, `162` Pareto, `75` ties), Running **`ex-r-00108`** (`240/270` eligible, `180` Pareto, `18` ties), Cycling **`ex-c-00162`** (`1,080/1,440` eligible, `66` Pareto, `6` ties). All selection searches stopped cleanly. [Final factorial summary](ARCHITECTURE_FACTORIAL_FINAL_SUMMARY_20261203.md)
2. **Phase 2 — Verified Defect Closure (`43f769a`):**
   - Integrated `forestOak_stationary_observational` synchronized-GPS batch custody in Record and Deno worker (`0` diffs across `203/203` Caramaschi Walking workouts; missing-GNSS `G08` preserved open). [Motion integrity report](AUTOMATED_WALKING_MOTION_INTEGRITY_20261203.md)
   - Integrated `matchesPostgresFloat8RoundTrip()` in [deterministic-finalize-worker](../../backend/supabase/functions/deterministic-finalize-worker/index.ts) (`<= 5e-14` relative tolerance for DB-read `float8` vs JSONB `distance_km`, strict JSONB `audit.live_distance_km === distance`, strict `>= 1e-9 km` tamper rejection) while preserving raw duplicate/coordinate-conflict custody. Verified **`6/6`** Caramaschi tracks preserve `client_recording_distance_preserved` on stock PostgreSQL `17.11` (`extra_float_digits = 0`) + PostgREST `v16.4` + real Deno HTTP worker alongside `35/35` migrations and `6/6` SQL suites. [Backend custody report](AUTOMATED_BACKEND_CUSTODY_20261203.md)
   - Audited independent validation custody (`protected_z3` remains `BLOCKED_PENDING_CUSTODY_AND_G04`, `0` protected members, `0` payloads opened, `0` scores generated). [Independent custody protocol](CLOSURE_INDEPENDENT_VALIDATION_20261203.md)
3. **Phase 3 — Final Unified Application Benchmark (`43f769a`):** Replayed **`1,752 / 1,752`** mixed sessions without overlays (`203` Caramaschi Walking, `88` SHL Running, `28` TU Wien Cycling + `1,433` secondary regression sessions). Achieved **`0` diffs (`{}`)** vs selected factorial profiles and archived control `b2f2a97`. [Final application benchmark report](FINAL_APPLICATION_BENCHMARK_CLOSURE_20261203.md)

---

## 2. Final Automated Test Matrix (`43f769adfbd86ef481e9883610e62d0deb652744`)

| Suite / Check | Exact Outcome | Notes / Boundaries |
|---|---|---|
| `flutter analyze --no-pub` | **PASS** (`0` issues, `3.0s`) | Clean detached checkout at `43f769a` |
| Standard Flutter (`--exclude-tags external-data`) | **PASS** (`1,003 passed, 6 skipped, 0 failed`, `121.06s`) | Max RSS `1.33 GiB` |
| Targeted Lifecycle, Ownership & Isar Suites | **PASS** (`77/77`: `20+6+4+8+28+11`) | `wp12`, `gnss_research_runtime_selection`, `step_tracking_lifecycle`, `iod_native_sensor_lifecycle`, `stationary_calories_and_gps_gaps`, `wp16_g04_persistence_sync` |
| Full Flutter Regression (verified historical fixtures + `5af6f6a` blobs) | **PARTIAL / BLOCKED** (`1,029 passed, 25 skipped, 2 failed`, `118.01s`) | Exact 2 failures: absent owner iPhone Isar snapshots (`/tmp/iphone_post_launch/Documents/default.isar` & `/tmp/iphone_live_check/Documents/default.isar`) — strictly **`BLOCKED`**, never PASS |
| Deno Backend Worker & Functions (`deno test --cached-only`) | **PASS** (`153 passed, 0 failed`, `262ms`) | Includes `forestOak_stationary_observational` & 3 PG `float8` round-trip tests |
| Disposable PG 17.11 + PostgREST v16.4 + Deno HTTP | **PASS** (`35/35` migrations, `6/6` SQL tests, `6/6` stock `extra_float_digits=0`, `6/6` `round-trip`, `0_9` HTTP handler + Oak custody) | All disposable containers removed after run |
| Python Verification Suites (`integrated_benchmark`, `app_validation`, `p8`) | **PASS** (`63/63`, `19/19`, `3/3`) + custody check **PASS** | `0` unauthorized protected scores |
| Node AV-05 (`test_html_av05.cjs`) | `0/1` on default `PATH`; **`1/1` PASS** with `python -> python3` shim | Host macOS lacks unversioned `python` symlink on default `PATH` |

---

## 3. Signed Final iPhone Build Artifacts & Owner Checklist

All builds were compiled cleanly from `43f769adfbd86ef481e9883610e62d0deb652744` (`pubspec.lock`, `ios/Podfile.lock`, and `Package.resolved` unchanged; `GIT_COMMIT_SHA=43f769adfbd86ef481e9883610e62d0deb652744`; `FLOWFIT_SOURCE_FINGERPRINT=43f769adfbd86ef481e9883610e62d0deb652744`; `FLOWFIT_DEBUG_LOCATION=false`; `FLOWFIT_DEBUG_MOCK_PLAYBACK=false`; `FLOWFIT_DEBUG_BYPASS_AUTH=false`; `cap_checkpoints_packaged=false`). Full machine-readable build receipt: [p8_build_readiness_20261203.json](p8_build_readiness_20261203.json).

| Artifact | Staged Local Path (Private, Outside Git) | Bytes | SHA-256 | Verification & Limits |
|---|---|---:|---|---|
| **Simulator Debug ZIP** | `~/Documents/Aetron-P8/43f769a/simulator/Aetron-P8-Simulator-Debug.zip` | `68,325,170` | `d5b78e2a7ac4d0393953abd8a1161f623f29b18898c1d10893ea2ce7c2c649cc` | `IOSSIMULATOR`, `x86_64/arm64`, SDK `27.2`, strict signature + CRC PASS |
| **iPhoneOS Profile IPA (Local-Only / Inert)** | `~/Documents/Aetron-P8/43f769a/device/inert/Aetron-P8-Profile-LocalOnly.ipa` | `16,805,509` | `097559555dbe7f8da0cfef60d7ae19a39dccebd03656ba66934950d7027ba8f5` | `arm64`, `com.aetron.app` `1.0.1 (2)`, loopback config (`127.0.0.1:8765`), deep strict signature PASS |
| **iPhoneOS Profile IPA (Field-Configured)** | `~/Documents/Aetron-P8/43f769a/device/field/Aetron-P8-Profile-FieldConfigured.ipa` | `16,805,816` | `bc17e01d33c1f2cebcbd9bede00254db68ea57976ef2e7e99e81cccbfadac8d1` | `arm64`, `com.aetron.app` `1.0.1 (2)`, `run.sh` Supabase config, deep strict signature + round-trip extract PASS |

- **Provisioning Expiry Warning:** Embedded development profiles for `com.aetron.app` (`1.0.1 (2)`) and `com.aetron.app.WorkoutLiveActivity` (`1.0.0 (1)`) cover `1` registered development device and expire **`2026-12-04T23:22:40+07:00`** (`2026-12-04T16:22:40Z`).
- **Owner Installation Commands (`physical_install_observed = false`, `NOT TESTED`):**
  ```sh
  xcrun devicectl device install app --device DEVICE_ID \
    "$HOME/Documents/Aetron-P8/43f769a/device/field/Runner.app" \
    --json-output /private/output/install.json

  xcrun devicectl device info apps --device DEVICE_ID --bundle-id com.aetron.app \
    --json-output /private/output/installed-app.json
  ```
- **Owner Execution Protocols (Exclusively Owner-Executed — All Scenarios Currently `NOT TESTED`):**
  1. Connect the registered iPhone, verify Developer Mode + device ID match + active provisioning window (`<= 2026-12-04T23:22:40+07:00`), install `device/field/Runner.app`, and log in with an authorized test account.
  2. Execute **P8 3-record / 14-scenario functional outing (`F01–F14`)** using [Owner checklist](P8_OWNER_FIELD_CHECKLIST_20261201.md) & [Physical & Measuring-Wheel Protocol](app_validation/CLOSURE_PHYSICAL_FIELD_PROTOCOL_20261203.md).
  3. Execute the **18-trial measuring-wheel distance pilot** (6 one-way calibrated wheel trials each for Walking, Running, Cycling: `A -> B` and `B -> A` across two blocks) and record pre/post calibration factors `k_before`, `k_after`, `D_ref`, and uncertainty sheets.
  4. Optionally capture post-launch & live iPhone `default.isar` snapshots locally (keep private outside Git) to unblock `isar_device_verification_test.dart` and `inspect_live_iphone_test.dart`.
  5. Provide recorded field results, anonymized exports, and P8 sheets for post-collection analysis and consolidation before any production release review or `main` merge consideration.
