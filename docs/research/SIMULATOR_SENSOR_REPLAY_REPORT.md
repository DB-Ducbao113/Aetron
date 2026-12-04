# Simulator sensor and workout replay verification

**2026-12-03 · iOS Simulator and macOS replay · selected runtime `43f769a`.** A dedicated iPhone 17 Pro simulator accepted synthetic Core Location positions from Xcode. Host replay separately exercised Record, its activity clocks, finalization and sensor contracts. The empirical cohort uses previously exposed observations. Physical iPhone measurements remain pending.

## Location control and calculation checks

- Walking held `00:18` and `0.00 km` across the two manual-pause snapshots. A 1.5 m/s, 1 Hz, three-waypoint route produced 0.02 km live and 62.217 m saved GPS distance. Foregrounding after the Home gesture showed 0.03 km and an advancing timer. The initial stationary phase reported Weak GPS. It supports the zero-display observation at that phase. Strong same-epoch stationary-step rejection is evaluated in the host control below. [Pause and Summary](SIMULATOR_FUNCTIONAL_TEST_REPORT.md)
- Running used a different three-waypoint route at 3 m/s and 1 Hz. It showed GPS Good, switched between Pause and Resume and continued after closing the Finish prompt. Isar saved 63.413 m, all from GPS, with 18,664 active ms and 15,994 moving ms. At the saved average speed, the displayed 4:54/km agreed with the active elapsed distance/time basis. [Running Summary](system_verification_evidence/22-run-summary.jpg)
- Cycling used a curved, three-waypoint path at 7 m/s and 1 Hz. The location clear switched the interface to Weak GPS. A new 4 m/s path restored GPS Good. Isar saved 146.859 m GPS distance, zero step distance, 36,358 active ms and 21,019 moving ms. The resulting average rounded to 14.5 km/h. `clear` is a simulator control, and the elapsed window is application-observed. Differential absolute accuracy against the entire authored waypoint path was unavailable because acquisition and finish times bound the accepted route. [Cycling Summary](system_verification_evidence/27-cycling-summary.jpg)
- Across all three terminal records, supported moving + confirmed stationary + unknown active milliseconds equaled elapsed active milliseconds exactly. GPS + step meters equaled the client distance within floating-point rounding. Raw step custody and cadence measurement on the simulator remained unavailable. [Isar verification](ISAR_PERSISTENCE_VERIFICATION.md)

## Executed host controls

```sh
flutter test --no-pub --concurrency=1 --reporter json \
  test/wp12_record_causal_replay_test.dart \
  test/gnss_correction_runtime_integration_test.dart \
  test/gnss_research_runtime_selection_test.dart \
  test/iod_ui_and_lifecycle_test.dart \
  test/iod_native_sensor_lifecycle_test.dart \
  test/wp16_g04_persistence_sync_test.dart
```

**53 passed, 0 failed, 0 skipped.** The fixed Record fixtures assert stationarity with Outdoor support, deliberate stops, pause accounting, handoffs, missing-GPS/native Running fixtures, recovery, source isolation, and pressure freshness. GNSS tests cover an injected multipath spike, blackout reset, admission of slow 1 Hz walking, GPS recovery rejection and display reconstruction isolation. IOD widget/native-channel tests use injected values. Backend PostgREST independently verified equal-key duplicate handling and coordinate conflicts. The evidence is in `logs/sensor-host.jsonl` and the backend report. [Record controls](../../test/wp12_record_causal_replay_test.dart) · [GNSS controls](../../test/gnss_correction_runtime_integration_test.dart) · [Backend custody](SUPABASE_E2E_VERIFICATION.md)

## Exposed motion cohort and unresolved nuisance false credit

The archived final-app replay harness ran on `91d084d`, a documentation-only descendant of baseline `43f769a`. Using the hash-verified archived input subset, the fresh receipt covers **1,398 sessions**: 580 Walking ShakeUnlock, 580 Running ShakeUnlock, 12 Oxford, 117 Cambridge, 90 PedEval, and 19 HAPT. The technical Flutter runner passed its single replay harness test and the archived workflow wrote the Deno-combined results. The outcome includes a negative acceptance result.

| Missing-GNSS ShakeUnlock arm | Offered | Positive official client steps | Total official steps | Positive client distance | Positive canonical worker distance |
| --- | ---: | ---: | ---: | ---: | ---: |
| Walking standing | 290 | 78 | 975 | 53 | 0 |
| Walking sitting | 290 | 77 | 986 | 55 | 0 |
| Running standing | 290 | 0 | 0 | 0 | 0 |
| Running sitting | 290 | 0 | 0 | 0 | 0 |

**FAIL · G08.** Periodic stationary acceleration can satisfy the selected Walking Forest Oak detector, and support is absent for the existing GNSS stationary bracket. Record credits eligible detector steps in that condition and can accrue fallback meters. The worker rejected positive nuisance meters in all 108 affected Walking sessions. The GNSS-bracketed host fixture verified raw custody, official rejection, onset, slow-motion retention and recovery. Previously evaluated missing-GNSS alternatives failed the nuisance criterion or degraded genuine Walking. No new scientific default was adopted. The input manifest SHA-256 is recorded in `motion/input_manifest.json` and the host receipt in `motion/post-receipt.json` under the private run directory. [Prior negative findings](CLOSURE_INTEGRITY_AUDIT_20261203.md#false-step-and-stationary-motion-findings) · [Stationary regression and positive controls](AUTOMATED_WALKING_MOTION_INTEGRITY_20261203.md)

```sh
xcrun simctl location <sim> set 37.33000,-122.03000
xcrun simctl location <sim> start --speed=1.5 --interval=1 \
  37.33000,-122.03000 37.33030,-122.03000 37.33040,-122.02970
xcrun simctl location <sim> clear
python3 tooling/verification/integrated_benchmark/final_replay.py run \
  <private-run-dir>/motion <isolated-worktree> 91d084d9d9e01df1286c24eab0745270e8744a1c
```

The simulator provided positions and synthetic speed. Empirical replay provided previously archived phone observations and whatever reference was registered for each cohort. Native sensor and measuring-wheel results require the owner field protocol. [P8 protocol](P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md)
