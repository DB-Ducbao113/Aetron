# STATS-06 — independent Android Records audit (read-only)

**Disposition: scoped PASS for the three visible Vietnamese Records tabs on Android 1.0.1(6120613).** All displayed unlocked counts, longest distance, fastest pace/average speed, longest duration, zero/short-distance rounding, and running milestone lock states agree with the independently recomputed ten-session owner oracle. This is **not** a claim that record detail bottom sheets, English/Imperial variants, calorie measurement provenance, or physical fitness accuracy were tested.

## Immutable inputs and source

- Android native evidence: `captures/ANDW2-20261206-PROF06-6120613-vi-records-{running,walking,cycling}.{xml,png}`. All three original PNGs were visually inspected and complete native accessibility XMLs parsed. No device action was performed.
- The ten-session owner cohort was obtained by matching `time_utc` in `captures/ANDW2-20261206-owner10-coverage-ms-sanitized.json` to `started_at_utc` in `captures/ANDW2-20261206-MAP04-native-isar-sanitized.json` (whole seconds, exactly one match each). **Critical distinction:** the second source contains **11** workout rows. One earlier Cycling workout at `2026-12-06 13:31:21 UTC`, 15 s, `0.0052078617 km`, is **not present in the authoritative owner-ten coverage list** and must not be included in this specific native screenshot oracle; doing so would incorrectly increase Cycling's maximum speed.
- Source `lib/features/analytics/presentation/models/personal_records.dart` SHA-256 `24f11c124debbe87562bd89bde0b985df23d5d83ad0aeca38f548fdbe02d31b8`; rendering `lib/features/analytics/presentation/widgets/personal_records_trophy_wall.dart` SHA-256 `df81cc399c71794f4cb78ba0ffc2c9a60125af55b58708fc6196cfa03ae8723d`. Evaluation uses saved canonical `distanceKm`, persisted `durationSec`, and where present coverage `elapsedActiveMs`; it never substitutes raw GPS geometry. `achievements_screen.dart` filters by the selected sport **before** computing `DetailedPersonalRecords.fromWorkouts`.
- Source SHA pinned to build configuration for Android `6120613`: `39cff1aaa3708b2226ae4eb842f22bd905a82773`. The captures are evidence of native UI on that build; this audit did not independently extract the emulator APK to verify its installed binary checksum.

## Exact per-sport RED/GREEN numeric oracle

The independent calculation used each selected workout's canonical km, the exact `client_ms` where present (`durationSec * 1000` for legacy rows), `speed_kmh = distance_km * 3_600_000 / elapsed_ms`, `pace = round(3600 / speed_kmh)` in seconds/km, distance rounded to **one decimal**, average speed to **one decimal**; duration shown as `m s`/`s`. Only positive speed can unlock a speed record. For these tiny distances no Running row can unlock the 1K/5K/10K/21.1K badges.

| Selected Records tab | Complete owner-ten cohort | Independent longest distance → native XML/PNG | Independent fastest pace or speed → native XML/PNG | Independent longest duration → native XML/PNG | Unlocked / all | Result |
|---|---:|---|---|---|---|---|
| **Running** | 5 | `0.0586211006355286 km` → **0.1 km** | `1.88985172375 km/h` → **31:45/km** | `111 s` → **1m 51s** | **3 / 8**; 1K, 5K, 10K, 21.1K, calories locked | **MATCH** |
| **Walking** | 4 | `0.0680521342813374 km` → **0.1 km** | `2.08259107257 km/h` → **28:49/km** | `117 s` → **1m 57s** | **3 / 4**; calories locked | **MATCH** |
| **Cycling** | 1 | `0.00520786174938689 km` → **0.0 km** after one-decimal rounding (value is **strictly positive**) | `0.887115657130 km/h` → **0.9 km/h**, correctly titled `Tốc độ TB cao nhất` | `21 s` → **21s** | **3 / 4**; calories locked | **MATCH** |

All three tabs present the same banner of **10 workouts**, the Records segmented control, the selected sport label, `Kỷ lục cá nhân` and the correct locked/unlocked item counts. The Running trophy section includes eight cards; Walking and Cycling each include four, with running-distance milestones deliberately absent. All expected record dates are **06/12**. Full native XML exposes the Running last row's `1m 51s`; the screenshot shows that row near the bottom/system navigation edge, so this review did not establish scrolling or tapping it. Calorie cards are visibly **`Chưa mở khóa`**, with no invented calorie figure.

The Cycling maximum distance **renders `0.0 km` while its record is unlocked**, because a small positive saved distance is rounded to one decimal. This matches code and is not a zero-valued session. It is a potential UX ambiguity, not a numerical mismatch. The coverage document does **not** expose complete `caloriesKcal`, calorie-availability flags, or stored legacy `avgSpeedKmh` for every session; therefore the provenance of the locked calorie cards and the exact stored legacy speed inputs cannot be independently rederived from the sanitized fixture alone. The observed native lock and winner values match the supported calculation; they do not prove energy measurement was absent on all underlying workouts.

## SHA-256 of original evidence (untouched)

| File in `captures/` | SHA-256 |
|---|---|
| `ANDW2-20261206-MAP04-native-isar-sanitized.json` | `2ece7dfb7c0aa0b6a167f7ba2bd0858d6b44f7b4c2c5362e80e13a1161c12a3b` |
| `ANDW2-20261206-owner10-coverage-ms-sanitized.json` | `b909dd3ffdf6073fd0cbe9974fadb424fae3fcd7fc524b0fe5b3284b4e8c87c9` |
| `ANDW2-20261206-PROF06-6120613-vi-records-running.xml` | `f0adb57755edf8580d53ccdd0279b5684806126947b71e005bf4819cd474fc1a` |
| `ANDW2-20261206-PROF06-6120613-vi-records-running.png` | `f862895dfab81ce39457930737400f837cf3704989c3a3fb099156cb39ada20f` |
| `ANDW2-20261206-PROF06-6120613-vi-records-walking.xml` | `6bca2d2ac3209d28d61120f2a04ed5b4187c6a0341a6458a657e9b898e4eb607` |
| `ANDW2-20261206-PROF06-6120613-vi-records-walking.png` | `6d547935de7441c2bbe224e1b717c0fed751aa1fc8f712052bceb34b47c3bd3f` |
| `ANDW2-20261206-PROF06-6120613-vi-records-cycling.xml` | `87e4975f56557bad2099c5d61db5817f00bedd319e1b5234e9b786375b1618cd` |
| `ANDW2-20261206-PROF06-6120613-vi-records-cycling.png` | `6408f571be5622970268da81f4ed614432e7842c631284b8eb70f895bd9501e6` |

## Limitations / closing conditions

**SCOPED PASS** establishes: the already-saved, ten-workout owner opens all three native Vietnamese Records tabs and their visible metric/trophy representations match the saved source data under the current formula. It does **not** establish the record-detail-sheet tap/navigation, scrolling visibility of every Running card, English labels, Imperial conversion, new-save refresh transitions, independent energy availability, or physical movement accuracy. These are distinct possible QA cases, and must not be silently inferred or retroactively marked PASS. The original case ledger, emulator, backend, auth, production and session database were not modified.
