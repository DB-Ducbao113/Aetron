> **Active owner correction:** [Unified adaptive tracking correction](ADAPTIVE_TRACKING_CORRECTION_20261205.md) supersedes the earlier completion/architecture interpretation. Operational rule defaults are implemented and independently verified; unified source arbitration, integrated benchmark correction and fresh builds are in progress. Historical results/freeze remain attributed to their original runtime. Physical evaluation is NOT_TESTED.

> **Superseded scope/planning — 2026-12-05:** [AETRON_FINAL_RESEARCH_REPORT.md](AETRON_FINAL_RESEARCH_REPORT.md) is the current authoritative record under the owner’s final DSRM/FEDS directive. The approved activity-specific methods are locked; justified development parameter refinement is authorized. Android and iOS Field Evaluation is primary and remains unperformed. Compatible supporting System Benchmark endpoints proceed independently; missing inputs/references are `NOT_SUPPORTED`. Publish research checkpoints to `research/adaptive-tracking`; preserve `ekf`/`main`. Earlier conflicting directions, selection searches, blanket tuning restrictions and holdout/readiness prerequisites below are historical. Original evidence is retained, not deleted.

> **Governing owner update, 2026-12-05:** [Final core execution policy](FINAL_CORE_IMPLEMENTATION_20261205.md) authorizes the nine verified dataset groups for scoped execution after configuration freeze. No superiority, complete coverage, public holdout or physical calibration prerequisite. Assess only FitRec raw and Nantes/ULISS, then stop screening. Unsupported metrics are `NOT_SUPPORTED`; unperformed physical trials are `NOT_TESTED`. Earlier conflicting blockers below are historical.

# Simplified thesis execution — 2026-12-05

**Scoped technical completion:** frozen runtime `f89db54f` completed [the final System Benchmark and matched PRE comparison](AETRON_FINAL_RESEARCH_REPORT.md#14-final-frozen-system-benchmark-results). Full: 914 source units / 6,398 module attempts; 1,328 EVALUATED, 5,070 NOT_SUPPORTED, no engine failure/unavailable result. PRE has 183 unavailable classifier outputs; 231 numeric endpoint pairs are matched. Current source verification is 1,108 Flutter pass / 6 declared skips / 0 fail, analyzer 0; benchmark Python 103 after the presentation fix. Android debug/profile and unsigned iOS profile builds are prepared. Signed IPA export is blocked by Xcode account/profiles; physical calibration/evaluation remains NOT_TESTED. [Machine results](final_system_benchmark_native_20261205.json) · [Current build receipt](FINAL_FIELD_BUILD_RECEIPT_NATIVE_20261205.json). No further dataset screening, main/ekf integration or production deployment.

**Latest native calibration correction:** [the native-count denominator correction](FINAL_NATIVE_CALIBRATION_CORRECTION_20261205.md) supersedes earlier manual-denominator wording. Runtime `f89db54fa75b651a094cb88951e5a23ed83c3d37` is frozen for final replay in [FINAL_ENGINE_FREEZE.json](FINAL_ENGINE_FREEZE.json). Full standard Flutter: 1,108 pass / 6 declared skips / 0 fail; analyzer 0 issues; adaptive Python 31 pass. All outdoor methods/parameters, source manifests and scorer are unchanged. No physical Running profile is installed. Earlier `4e83c0b3` results/builds retain their exact historical identity; the final source requires its own Full Thesis replay and identifiable builds.

Thesis: **Design and Evaluation of a Dual-Mode Mobile Fitness Tracking Application with Rule-Based Environment Classification.**

Owner's supplied implementation brief and the latest calibration directive in
[ADAPTIVE_TRACKING_PLAN.md](ADAPTIVE_TRACKING_PLAN.md) govern this branch.
Implementation is authorized by the owner's instruction to begin immediately;
there is no additional planning approval gate. Production release is not authorized.

## Current owner directive — supersedes parameter lock

The 2026-12-05 update permits development calibration and requires progress
despite incomplete Kalman artifacts. Use One Euro after the completed bounded
source audit; do not repeat that selection search. Preserve the mathematical
structure, source defaults, baseline and exposed-data status. The registered
[calibration protocol](ADAPTIVE_CALIBRATION_PROTOCOL.md) governs new searches;
the earlier source-blocker notes below are historical, not a stop-work gate.

Concurrent checkpoint `f413da4` added a fully specified Tracelet software
Kalman baseline. It was fast-forwarded without changing other agents' work;
retain it as an explicit comparator. The current selector follows the updated One Euro fallback directive; see the calibration checkpoint below. Its report explicitly leaves
fitness-specific evaluation open; subsequent synchronized source-vector tests verify the software port. The One Euro
checkpoint adds a verified configurable alternative; it does not silently remove
the newly published baseline or declare independent selection from calibration.

Official source `3e2b68b692be3465444057698819ac258ddcdc71`, Python SHA-256
`cdd79ec70e001a671bd8cc72351c074815e529d33a378d97725c7986404d7d14`,
BSD-3-Clause. The ekf default-only comparator was inspected and extended into
`adaptive/one_euro_filter.dart` with full min_cutoff/beta/d_cutoff support, retaining
the official Python derivative convention and license. Defaults remain 1 Hz / 0 /
1 Hz; no calibrated GPS parameter is claimed yet. GPS metre projection, positive
relative time, longitude unwrapping and reset boundaries are documented adapters.
New verification: 28 deterministic official-Python outputs across four parameter
sets agree to 1e-12; ordering/reset/invalid-input checks also pass (3 Dart tests).

## Starting state and reusable components

| Item | Inspected revision / actual finding | Disposition |
|---|---|---|
| Production baseline | `origin/main` `067b3591c2ba913d47c8323c65f6f50d8afa42c4` | Preserve UI, Riverpod, Isar, Supabase, authentication, recovery and history |
| New branch | `37547f7f45712a9f561fe4406c22a089d9947969`; only research plan differs from main | Implement here; publish checkpoints here, never merge into ekf/main |
| Research archive | `origin/ekf` `4fd43ad6e631df16a145254da6756f2976ef873c` | Reuse audited code and tests selectively; preserve negative evidence |
| Original workspace | Dirty ekf with unrelated password-recovery/benchmark edits and two thesis figures | Left intact; isolated worktree `/private/tmp/aetron-adaptive-20261205` |
| Acquisition (WP01/07/08/10/11) | Native `AetronStepSensorPlugin.swift`, Android TYPE_STEP_COUNTER, `NativeStepSensorAdapter`, `StepTrackingService`; ekf adds native distance | Reuse native APIs for walking/running; remove research IMU from selected path only when integration is checked |
| Validation/geometry (WP02/05) | `WorkoutTrackingEngine`, input gate, Geolocator client distance; worker has explicit 6,371,000 m Haversine | Reuse validity checks and Haversine arithmetic; reconcile radius and units explicitly |
| Estimator/reconstruction (WP03/04/06) | Existing EKF/AEKF, fixed-alpha and display reconstruction | Historical baseline only; no adoption of old Q/R/P0 or One Euro |
| Classification/stillness (WP09/12/13) | Existing platform acquisition plus ML/advisory IOD | Audit input availability; replace selected path with sourced/calibrated rules; weak GPS alone cannot mean indoor |
| Ownership (WP14) | Record handover anchors and `WorkoutMotionAccounting` epochs already exist | Reuse interval exclusivity and test delayed batches, pause and gaps |
| Metrics/storage (WP15/16) | Existing MET calculator, coverage contract, Record finalizer, deterministic worker | Preserve one result and historical schema; verify live/final/worker consistency |
| System Benchmark | Existing integrated replay tooling and exposure/custody registers on ekf | Reuse protocol; protected independent integrated roster was already BLOCKED; exposed development recordings are not untouched evaluation |

## Requirements and ordered work units

| ID | Observable requirement / acceptance | Work unit / status |
|---|---|---|
| REQ-01 | Changes preserve main, ekf and existing uncommitted work | Isolation COMPLETE |
| REQ-02 | Preserve selected filtering mathematics; calibrate documented parameters on development data | One Euro source/port VERIFIED; shared 0.25/0/1 development calibration and runtime integration complete |
| REQ-03 | Invalid GPS/count/timestamp/accuracy inputs and duplicates cannot add distance | Native boundary and existing GPS validation checks pending |
| REQ-04 | Client and worker use one explicit Haversine radius and metre convention | VERIFIED: worker matches the installed Dart Geolocator sphere |
| REQ-05 | Walking/running use native steps and optional native metre distance | Native acquisition and Record source selection VERIFIED; metre-distance consumption/finalization and interval custody VERIFIED |
| REQ-06 | Android distance needs mode-specific published calibration; cycling never uses steps | No coefficient invented; unsupported Android and Cycling motion distance explicitly unavailable |
| REQ-07 | Environment has indoor/outdoor/uncertain, with available, sourced/calibrated inputs | Corroborated tri-state rule source/input audit complete; magnitude calibration rejected, iOS thresholds uncalibrated |
| REQ-08 | Each interval has at most one distance authority; no retroactive handover credit or gap chord | Exclusive ledger, handover/gap/duplicate/pause regressions VERIFIED |
| REQ-09 | Pause/resume, delayed/restarted sensors and missing measurement preserve explicit coverage | Capture-span, delayed/reset and pause/resume code regressions VERIFIED |
| REQ-10 | Live/final/UI/local/cloud/worker metrics agree | Actual Record/final/Isar/JSON/worker parity VERIFIED; hosted/device verification remains pending |
| REQ-11 | Code verification uses deterministic vectors and edge cases | Native/geometry/ownership/source vectors VERIFIED; no full paper reproduction |
| REQ-12 | System evaluation reports error, classification, latency, coverage and duplicate distance without tuning | BLOCKED until selected pipeline and eligible evaluation roster exist |
| REQ-13 | Physical evaluation uses independently measured distance/steps/transition times | NOT TESTED; collection protocol/tooling pending |
| REQ-14 | Every checkpoint includes actual checks, limitations and verified remote commit | Required throughout |

## Source screening

| Source | Verified facts | Decision / missing evidence |
|---|---|---|
| Caramaschi, Olsson, Orchard, Molloy & Salvi (2024), *Assessing the Effect of Data Quality on Distance Estimation in Smartphone-Based Outdoor 6MWT*, DOI [10.3390/s24082632](https://doi.org/10.3390/s24082632) | Walking-only comparison; §3.3 uses 1 Hz resampling; Kalman 1D Eq.8 Q uses std_pos=6 m and std_speed=2 m/s, R uses squared phone confidence interval | Candidate only. Full original P0, coordinate/state/timing implementation not established. No running/cycling evidence inferred |
| Author-linked [6mwt_quality](https://github.com/SaraCaramaschi/6mwt_quality/tree/386e6c042a84458327f33e0fef8c81603e051294) | Cloned `386e6c042a84458327f33e0fef8c81603e051294`; only README and two binary quality-classification scripts; README confirms purpose | Contains no Kalman reference implementation and no LICENSE file in inspected tree; do not port as Kalman |
| Apple [CMPedometerData.distance](https://developer.apple.com/documentation/coremotion/cmpedometerdata/distance) | Estimated metres for walking/running; nullable on unsupported devices | SELECTED platform contract; native API is not a comparative-paper algorithm |
| Android [TYPE_STEP_COUNTER](https://developer.android.com/reference/android/hardware/Sensor#TYPE_STEP_COUNTER) | Native cumulative steps; no distance observation | SELECTED count source; distance calibration remains separate |
| Ashraf, Hur & Park (2018), *MagIO*, DOI [10.3390/mi9100534](https://doi.org/10.3390/mi9100534) | Magnetic feature study with supervised classifiers; NB 83.26%, stacking 85.30% in its study | Related work only; not a published universal magnetic threshold or cross-platform rule classifier |
| Zhou et al. (2012), *IODetector*, DOI [10.1145/2426656.2426668](https://doi.org/10.1145/2426656.2426668) | Light, magnetic and cellular detectors; input availability and author code still require audit | Do not claim faithful iOS implementation without light/cellular inputs; adapted rules need explicit calibration |

Additional bounded source inspection (no algorithm substitution or tuning):

| Pinned reference | Observed compatibility / license | Disposition |
|---|---|---|
| [TimedWalkApp `d67ccace`](https://github.com/dariosalvi78/TimedWalkApp/tree/d67ccacec338196e3433bae397579c399af9144d) | `src/modules/outdoorDistance.js` implements QSS, with 2 m/s maximum speed, not Kalman | Not a Kalman reference; do not substitute for the owner's choice |
| [Wilhelm `c2e2611f`](https://github.com/FlorianWilhelm/gps_data_with_python/tree/c2e2611fa4e554a70bafa585488c22fd0030968e) | Notebook `4-pykalman.ipynb` gives six-state F/H, R/P0 and learned Q, but executes backward `kf.smooth`, including repeated full-track passes; no license grant established in the inspected tree | Incompatible with causal live tracking as written; converting it to another configuration would be an adaptation |
| [Balzer `61b1ec4e`](https://github.com/balzer82/Kalman/tree/61b1ec4e4a5aaf18e1caa8f3bcd99113daa3d2ca) | README declares CC-BY-SA 2.0. `Kalman-Filter-CV.py` H observes x/y velocity, with fixed dt=0.1 s and wheel/heading inputs; other examples are different models | This inspected CV configuration does not consume Aetron's GPS position observations; no qualifying smartphone comparison paper established |
| [IODetector repo `bff4853e`](https://github.com/zhoupf/IODetector/tree/bff4853e0c715fcf49c313f1b5aff9348b6c371a) | Android demo exposes light/magnetic rules; no LICENSE file found. Its 1,500 lux branch is not the paper's 2,000 lux daytime rule | Reference only; do not label an unaudited demo/partial iOS adaptation a faithful original implementation |

The current Aetron native IOD bridge explicitly exposes light/GNSS-status only
on Android; it returns unavailable/empty streams on iOS. Cross-platform
magnetometer and barometer acquisition already exist. No cellular-strength input
was established in this path. **Open selection:** a complete compatible causal
Kalman source and a rule/calibration configuration for the actual available
inputs. No November Q/R/P0, synthetic channel or invented threshold was selected.

## Evidence and blockers

- `flutter pub get --offline`: exit 0; no dependency change.
- First baseline test attempt was denied SDK cache writes by the former sandbox.
  The subsequent unfiltered baseline completed: **1,011 passed, 25 skipped,
  27 failed**, including missing ML models, public/private dataset fixtures and
  physical-device database captures. This is a **FAILING BASELINE**, not an
  accepted system or scientific result. Raw log:
  `/private/tmp/aetron-adaptive-baseline-tests.log`. Standard baseline command
  `flutter test --no-pub --exclude-tags external-data --reporter expanded`:
  **1,010 passed, 6 skipped, zero failed** (exit 0), log
  `/private/tmp/aetron-adaptive-baseline-standard.log`.
- No scientific accuracy, original-paper reproduction, independent
  System Benchmark result, physical result or production acceptance is claimed.
- Seven-day sequence remains the owner's Day 1–7 plan. Hardware collection and
  unavailable source artifacts cannot be replaced by synthetic accuracy claims.

## Checkpoint: Haversine convention

The installed `geolocator_platform_interface` 4.2.8 `distanceBetween` explicitly
implements Haversine with radius **6,378,137 m**. The worker used **6,371,000 m**.
The worker now uses the client convention, preserving the already verified client
arithmetic on ekf; this is a spherical model using the WGS84 semi-major radius,
not a claim of ellipsoidal geodesic accuracy. The worker clamps the Haversine
intermediate to [0,1] to avoid numerical domain errors at antipodes.

Verification uses the same eight deterministic vectors in Dart and TypeScript:
repeat point, quarter equator/meridian, antipode, dateline, short equatorial and
oblique edges, and near-polar motion. Expected values were calculated independently
with Cartesian unit-vector cross/dot products and `atan2`; tolerance 10 micrometres
for these vectors. A real `computeCanonicalMetrics` replay separately verifies
worker dispatch, with its existing per-segment 0.01 m rounding accounted for.

| Command | Actual result |
|---|---|
| `flutter test --no-pub test/adaptive_haversine_parity_test.dart --reporter expanded` | `+1: All tests passed!` |
| `deno test --allow-env --allow-read --allow-net backend/supabase/functions/deterministic-finalize-worker/adaptive_haversine_parity_test.ts backend/supabase/functions/deterministic-finalize-worker/index_test.ts backend/supabase/functions/deterministic-finalize-worker/equal_stamp_anchor_test.ts` | `ok: 42 passed; 0 failed` |
| Initial worker regression before radius correction | FAIL: client expects 111.31949079327359 m, worker audit 111.2 m |
| Independent reviewer | APPROVE for arithmetic/radius parity; regenerated all eight fixture values and reran Dart 1 / Deno 42 checks |

Broader worker/shared regression subsequently found 10 old audit oracles still
rounding the previous sphere's short edges to 2.22 m (140 PASS / 10 FAIL).
The independent meridian arc `6378137 × pi/180 × 0.00002` is 2.2263898158 m,
which rounds to 2.23 m. Checkpoint `8cd443b` corrects those three oracle locations
without weakening custody, gap or saved-distance assertions. Final broad command
`deno test --allow-env --allow-read --allow-net backend/supabase/functions/deterministic-finalize-worker backend/supabase/functions/_shared`:
**150 PASS / 0 FAIL**. Independent affected-suite review: **14 PASS**, APPROVE.

Files: worker `index.ts`, its new `adaptive_haversine_parity_test.ts`,
`test/adaptive_haversine_parity_test.dart`,
`test/fixtures/adaptive_haversine_vectors.json`. No database migration or hosted
worker deployment. Stored canonical-result reconciliation remains separate from
this arithmetic check; no historical workout is rewritten here.

## Checkpoint: native pedometer acquisition and selection

Reused native/cadence implementations from ekf `4fd43ad6`, with new boundary
regressions. Record now selects the existing native-first composite adapter for
Walking and Running; the research IMU detector remains available for explicit
research callers. iOS forwards optional CMPedometer metre distance and its
availability. Android supplies native counts, without fabricated distance.

Native ingress validates counts/capture clocks before distance state changes.
Counter resets start a new distance epoch; malformed/missing distances stay null.
The service preserves native count batches, emits distance-only updates, breaks
distance support on missing values and pause/resume, and excludes delayed
pre-resume captures. An explicit baseline flag fixes the old counter-reset case
where offset -1 collided with the uninitialized sentinel. Cadence retains nullable
warm-up and platform steps/second to steps/minute conversion.

| Check | Actual result |
|---|---|
| New acquisition API test before port | FAIL: native distance fields absent |
| Direct ekf port against new boundary tests | FAIL: stale distance poisoning and missing-distance backfill |
| Independent boundary probes and permanent regressions | Initial pause/reset failures retained in `/private/tmp/aetron-native-review`; fixed and independently rerun |
| Native dispatch test before selection change | 2 FAIL: Record requested research IMU |
| Native/cadence related suite | 29 PASS; source-selection cases 2 PASS |
| Standard full Flutter regression after native selection | `+1018 ~6: All tests passed!`, exit 0; `/private/tmp/aetron-adaptive-standard-selected.log` |
| `flutter analyze --no-pub` | No issues found, exit 0 after final native selection |
| `xcrun swiftc -frontend -parse ios/Runner/AetronStepSensorPlugin.swift` | exit 0; syntax only, not device execution |
| Independent review | APPROVE native acquisition/lifecycle (40 tests/probes) and Record dispatch (2 tests) |

Native files changed: Swift plugin, `native_step_sensor_adapter.dart`,
`step_sensor_types.dart`, `mock_step_sensor_adapter.dart`, `step_tracking_service.dart`,
`cadence_calculator_service.dart`, `workout_sensor_controller.dart`; new
`adaptive_native_distance_test.dart` and `adaptive_native_selection_test.dart`.
An initial related-suite command named a nonexistent orchestration test file
(31 PASS / 1 load error); the corrected full regression above passed. No check
was disabled to hide that command error.

**Limit:** this checkpoint exposes native metre observations but does not yet
promote them into canonical Record/Isar/worker distance. Existing legacy stride
and estimator paths are not the approved simplified pipeline. Native batching
cannot identify individual step times inside a batch crossing a pause. Physical
sensor accuracy, background delivery and a full signed app build remain unverified.

## Checkpoint: field preparation and remaining gates

[Collection guide](ADAPTIVE_FIELD_EVALUATION.md) and an empty 12-scenario input
template reuse the existing application evaluator. All measurements remain null;
previewing it produces zero evaluated distance pairs, null MAPE and NOT_TESTED
for every mode. This is template validation, not Field Evaluation evidence.

Reusing the evaluator exposed its unconditional old runtime/EC-P6-03 annotations.
The tool now accepts an explicit full runtime SHA or null, labels it caller
declared/unverified, preserves legacy defaults when omitted, rejects historical
P8 extraction for other runtimes, and retains actual custody mismatches. Both
suite and trial annotations preserve the historical defect only for the original
build; a new/unknown build is NOT_REASSESSED. Initial tests reproduced eight
assertion failures; a populated-suite regression reproduced the remaining stale
trial label before correction. Final evaluator suite: **34 tests PASS**.

| Remaining work | Exact dependency / current state |
|---|---|
| Concurrent One Euro implementation | Added by `0855651`: configurable One Euro and explicit development calibration protocol. Preserved without changing this checkpoint's active Tracelet selector; no calibration dataset or independent comparison result established |
| Faithful GPS Kalman port and Dart/reference vectors | IMPLEMENTED: pinned Apache-2.0 Tracelet CV source with complete F/H/Q/R/P0, analytical two-fix verification and all upstream published position-envelope vectors; exact Rust-state parity/real-device accuracy NOT TESTED |
| Native metres and supported Android distance → canonical Record/Isar/worker | IMPLEMENTED: iOS CMPedometer interval authority, canonical Record save, worker preservation marked UNVERIFIED. Android counts only; scientifically eligible W/R distance model BLOCKED |
| Rule-based environment classifier | IMPLEMENTED source-labeled daytime light and per-device DEV calibration API; actual per-device labeled DEV and held-out calibration/evaluation NOT AVAILABLE. iOS may remain Uncertain |
| Source switching and complete canonical workout | IMPLEMENTED exclusive Record native/GPS lane gating, pause/gap/reanchor, canonical save and backend preservation; physical source handovers and direct server interval replay NOT VERIFIED |
| System Benchmark | NOT RUN on a simplified engine; no frozen selected engine or eligible protected integrated roster. Do not relabel exposed legacy development replay as independent evidence |
| Physical Field Evaluation | NOT TESTED; owner-collected wheel/manual-step/transition evidence absent |
| Final freeze / release | NOT READY; no main merge or deployment authorized or performed |

Published implementation checkpoints are `1f36614` (Haversine) and `ee12eb0`
(native acquisition/Record sensor selection). Both were pushed and checked as
ancestors of `origin/research/adaptive-tracking`. The archive `ekf` and production
`main` have not been modified by this work.

## Checkpoint: causal GPS, calibrated rules and canonical native distance (2026-12-05)

The selected Record GPS implementation is the **original source configuration**
of the Tracelet four-state causal constant-velocity Kalman port; pinned
source commit, equations, constants and limitations are in
[ADAPTIVE_GPS_KALMAN_SELECTION.md](ADAPTIVE_GPS_KALMAN_SELECTION.md). All live
Walking/Running/Cycling activity selectors use it. Previously tuned EKF/AEKF
configurations remain explicit research comparators. The GPS input gate rejects
nonfinite coordinates, accuracy and speed before Kalman state mutation,
including the previously crashing WP12 C04 NaN observation.
Commit `f413da4` was pushed and verified against origin (12 dedicated tests).

[ADAPTIVE_CLASSIFIER_RULES.md](ADAPTIVE_CLASSIFIER_RULES.md) documents the
published IODetector daytime `>2000 lux` rule and platform sensor availability.
The Record classifier keeps low/weak GPS, a GPS outage, step batches, dim
light and missing iOS optical/GNSS channels as `Uncertain` unless separate
calibrated evidence supports a class. Its per-device deterministic calibration
chooses cutoffs from **labeled development observations**, requires a predeclared
false-positive tolerance and rejects cross-device reuse. No labeled real
calibration dataset has been supplied, so no accuracy or F1 is claimed.
Environment advice never directly authorizes distance source switching; old
neural IOD advice is no longer promoted to the selected Record hint.

[ADAPTIVE_DISTANCE_INTEGRATION.md](ADAPTIVE_DISTANCE_INTEGRATION.md) documents
the Record iOS `CMPedometer` native distance authority. Distance-only updates
can contribute to canonical live/final metres only when sensor capture intervals
belong to a matching active fallback lane. Duplicate, stale, paused, wrong-source
and unresolved intervals contribute no metres. Android W/R native steps count
for steps/cadence only, with no unpublished stride coefficient; Cycling excludes
pedometer distance. The finalizer uses the **same live accumulated metres** and
persists component sums and source provenance in the research audit JSON;
Isar/Supabase storage use the existing finalized session payload.

The deterministic worker recognizes the new iOS-native provenance and checks
source sums, numerical bounds, activity, duration, step totals, GPS observation
count and persisted distance before preserving the canonical client total as
**UNVERIFIED**. Its independent raw GPS audit remains available. It cannot
replay native interval ownership from current raw step counts and therefore
never claims verified interval overlap, exact native replay, supported MET
calories, or field accuracy. Invalid provenance/conservation claims are rejected.

Validation for this checkpoint:

- Kalman and selector targeted Flutter tests: **13 PASS**, including the new
  pinned upstream vector-envelope check.
- Native distance/accounting/Record architecture tests: **34 PASS**.
- Six-suite Flutter classifier, IOD, native, Kalman and WP12 regression:
  **56 PASS, 1 SKIP, 0 FAIL**. Incompatible old expectations that GPS blackout
  proves Indoor or that a bare step count implies measured distance were replaced.
- Deterministic worker native+GPS preservation and rejection tests:
  **39 PASS, 0 FAIL**.
- Targeted Flutter static analysis: **0 issues**; Deno format and git diff
  whitespace checks pass.
- Full standard Flutter regression
  `flutter test --no-pub --exclude-tags external-data --reporter expanded`:
  **1,040 PASS, 6 SKIP, 0 FAIL**, exit 0.
- Whole deterministic worker and shared module regression
  `deno test --allow-env --allow-read backend/supabase/functions/deterministic-finalize-worker backend/supabase/functions/_shared`:
  **153 PASS, 0 FAIL**, exit 0.

Private external dataset/model/physical snapshot tests are unavailable in this
workspace. The earlier **unfiltered** run produced 1,039 PASS / 25 SKIP /
28 FAIL: 27 are missing physical/private model/dataset fixture baseline cases
and one stale algorithm-configuration assertion, corrected and covered by
the passing standard suite. The unfiltered run was not repeated afterward.
No fake input data or benchmark result is substituted. No Benchmark 1A/1B,
production merge or deployment occurred.

## Development calibration checkpoint — negative transfer retained

The [480-configuration magnitude/light development search](ADAPTIVE_ENVIRONMENT_CALIBRATION.md) completed on CIOD, HAR-PMD and ADVIO with grouped validation and explicit missing-daytime handling. Best equal-dataset/profile Macro F1 is 0.417308; ADVIO is 0.1399. This alternative is not adopted. The synchronized corroborated tri-state classifier remains selected and no unvalidated magnetic threshold is installed. Three calibration scoring tests pass. These exposed sources are not independent evaluation.

## Canonical integration checkpoint — exclusive interval custody

[Contract and verification](ADAPTIVE_CANONICAL_CONTRACT.md) · [bounded security review](ADAPTIVE_CANONICAL_SECURITY.md). Walking/Running/Cycling Record totals now come from one compact source ledger. Native batches require actual capture spans, reject cross-epoch/pause/late/duplicate support and preserve measured zero. Unsupported Android pedestrian distance and Cycling motion distance stay unavailable. Environment remains separate from source eligibility.

The finalizer freezes distance, elapsed-active milliseconds, rates, steps, existing calorie/profile result and availability into `audit.adaptive_tracking`. Actual Dart → remote JSON → worker tests preserve all scalars despite later profile changes; malformed claims fail `ADAPTIVE_CANONICAL_INVALID` without another distance calculation. The real host Isar round-trip and Record native replay pass. Worker/shared 174 pass. Final post-review standard Flutter: **1051 pass / 6 skip / 0 fail**; `flutter analyze --no-pub`: **no issues**. Logs `/private/tmp/aetron-canonical-flutter-final.log` and `/private/tmp/aetron-canonical-analyze.log`. Independent review APPROVE is limited to code/integration, not sensor accuracy, hosted authorization or release.

## One Euro development selection and single GPS geometry

[Source, exact parameters, search, results and limits](ADAPTIVE_GPS_CALIBRATION.md). Original min/beta/derivative cutoff is 1/0/1; one shared development selection is **0.25/0/1** after the 90-point grouped multi-dataset grid. Tracelet is preserved as an explicit comparator. One Euro mathematical structure is unchanged. Record now uses its filtered geometry for Haversine distance and display, then the same exclusive ledger result through storage/worker.

Distance MAE improves over author defaults on four development sources, while positional RMSE, derived corner error and coarse response lag regress on some RTK sources. Those negative results are retained. Running has 88 GPS-bearing traces but no independent distance truth; no accuracy claim is made. Environment magnitude transfer remains rejected. No final-test tuning, Benchmark 1A, independent-system accuracy, field completion or production deployment is claimed. Final standard regression (`--exclude-tags external-data`): **1058 passed, 6 skipped, 0 failed**; worker/shared: **177 passed, 0 failed**; analyzer: **no issues**. Logs `/private/tmp/aetron-one-euro-flutter-final.log`, `/private/tmp/aetron-one-euro-worker-final.log`, `/private/tmp/aetron-one-euro-analyze-final.log`. Independent review APPROVE `/private/tmp/aetron-gps-review/05-code-review.md` independently verified hashes, grouping/ranking, selected/default metrics on 77 validation traces and the route-geometry defect fix. Existing external-data baseline failures remain documented, not silently converted to passes.

### Outstanding evaluation limits at this handoff

- The current audited local sources are exposed development/scoped analysis units; their calibration results cannot become independent test results by renaming them. A compatible frozen independent roster/adapters and source custody remain required for the separately owned System Benchmark. No new independent scoring was run here.
- iOS magnetic thresholds remain uncalibrated; with unavailable optical/GNSS-status inputs the selected rule classifier can remain Uncertain. No weak-GPS Indoor rule or magnitude threshold from the rejected experiment is installed. Android native steps have no validated distance model; Cycling motion distance is unavailable.
- Physical wheel/manual-step/transition recordings and sensor-to-screen latency are still NOT TESTED. The existing field protocol and empty template remain ready; no synthetic fixture replaces them. No production merge, deployment or device accuracy acceptance.

## Runtime environment-classifier safety checkpoint — 2026-12-05

The selected rule classifier now accepts a physically valid **zero magnetic
variance** in device-calibrated development cutoffs. Development fitting checks
the entire combined tri-state decision against the caller's declared maximum
false-positive rate for each labeled class, in addition to existing individual
feature boundaries. This remains in-sample development screening, not an
independent performance claim; no rejected magnetic-magnitude threshold has
been installed.

Delayed or duplicate IOD packets are rejected before freshness handling so
they cannot erase a newer valid environment state. The existing Record
one-second ticker expires even the last valid classification to Uncertain when
all sensor streams go silent, without switching distance authority or creating
a new timer. Barometer state now requires a recent actual hardware receipt
and ten preceding consecutive one-second epochs before exporting a
10-second change; sensor interruptions clear the evidence history.
Stale/unsupported pressure cannot satisfy the indoor corroboration rule.
There is still no scientifically eligible per-device iOS magnetic-variance
calibration or Android walking/running distance coefficient.

Verification on the code checkpoint: full standard Flutter regression
`flutter test --no-pub --exclude-tags external-data --reporter expanded`:
**1,062 PASS / 6 SKIP / 0 FAIL**. Deterministic worker/shared:
**177 PASS / 0 FAIL**. Full `flutter analyze --no-pub`: **0 issues**.
Classifier-specific suites: **29 PASS / 1 SKIP / 0 FAIL**, including fresh
versus expired pressure, zero variance, combined-rule false-positive budget,
out-of-order packets and complete sensor silence. No System Benchmark, device
accuracy test, production merge or deployment was performed.

## Android individually measured step calibration implementation — 2026-12-05

[Source/method, strict input contract and handover limits](ADAPTIVE_ANDROID_STEP_CALIBRATION.md).
The optional Android Walking/Running distance method uses a **predeclared**
validation gate and an independently measured per-person/device/placement/gait
ratio: development measured metres divided by independently counted steps.
The model follows the individual-calibration rationale in Renaudin et al.
(2012), DOI 10.3390/s120708507; it does not claim to port their
accelerometer-frequency model. The caller must provide disjoint DEV and
validation trials with measuring-wheel/surveyed-track distance, independent
manual/video step count, raw Android counter evidence, and declared count
and distance error bounds. No coefficient is installed by default.

An optional causal Android counter authority produces nullable bounded
intervals only after a valid profile, distinct positive cumulative counters
and two ordered hardware capture timestamps in one motion-owned epoch.
It rejects first handover packets, resets, duplicates, out-of-order receipts,
device/placement/gait mismatches, and non-motion ownership; the existing
AdaptiveDistanceLedger remains the final sole distance authority.
**Production Record remains unchanged for Android:** there are no eligible
measured AETRON DEV+validation profiles, and a standalone Android counter
does not itself provide metres. All Android indoor step-derived distance
must remain unavailable until evidence exists and platform provenance/worker
contracts are integrated. Cycling remains excluded.

New Android calibration/authority tests: **6 PASS / 0 FAIL** (the numeric
examples are synthetic unit fixtures, not calibration evidence).
After adding the optional module, standard full Flutter regression:
**1,068 PASS / 6 SKIP / 0 FAIL**; backend worker/shared:
**177 PASS / 0 FAIL**; full Flutter analyzer: **0 issues**.
No independent System Benchmark, field measurement, production release,
merge or deployment was performed.

## Final targeted work — source/feature contract checkpoint

Owner’s final directive is recorded in [the targeted plan](ADAPTIVE_FINAL_TARGETED_PLAN.md). Synced08b0f1b without modifying dirty root ekf. Untouched-code standard baseline: **1068pass /6skip /0fail**, `/private/tmp/aetron-targeted-baseline.log`. One Euro0.25/0/1, Haversine, native acquisition and canonical custody remain unchanged.

[Temporal classifier source/feature protocol](ADAPTIVE_TEMPORAL_CLASSIFIER.md): bounded IODetector/SUNS-inspired statistical corroboration of10observed1Hz magnetic epoch means and actual GPS uncertainty/outage. This is an explicit Aetron adaptation; no unavailable satellite/cellular inputs or transplanted ambiguous variance constants. Pure module6tests pass and independent pre-fit review APPROVE; calibration/whole-classifier scoring and activation remain pending. Android measured calibration and actual replay readiness are handled in separate targeted work units.

## Android targeted calibration packet — verified unavailable default

[Physical protocol and executable blank pack](ANDROID_STEP_LENGTH_FIELD_PROTOCOL.md) uses Adamakis2021 separate normal-walking/jogging measurement procedure and independent-reference guidance from INTERLIVE. The runner calls the existing gated Dart calibrator; no formula or platform counter was replaced. **11tests pass**, independently reviewed APPROVE; root rerun `/private/tmp/aetron-targeted-android-packet.log`. Actual blank template is rejected (`FormatException: protocol_id`, exit1) without creating a report or coefficient, `/private/tmp/aetron-android-blank-rejection.log`. The synthetic runner check is labeled code verification only.

No available cohort jointly provides synchronized Android native counts, independent reference steps and measured distance for both gaits. No physical packet was collected and no coefficient/profile is activated. Walking/Running fit independently; Android indoor distance remains unavailable, Cycling motion remains excluded. This completes the owner-authorized ready-to-collect fallback, not a physical accuracy or final test claim.

## Continuation: unavailable-distance presentation and evidence gates — 2026-12-05

The canonical stored distance scalar is unchanged in Record, Isar, Supabase and
the deterministic worker. The presentation layer now consistently respects the
versioned coverage claim: an explicit `distance: unavailable` /
`not_applicable` or malformed coverage displays `--`, not a fabricated
`0.00 km`. A genuine available zero remains zero; existing legacy rows with no
versioned coverage retain their stored scalar **without acquiring a new
verified claim**. This applies to the Summary hero, History, Home recent
workout, Details and share-card/caption surfaces. A missing-distance caption
describes a timed recorded session, not an invented distance.

The temporal-classifier development eligibility audit
([protocol](ADAPTIVE_TEMPORAL_DEVELOPMENT_EVALUATION.md)) does **not** fit or
score a joint V/G threshold without original per-fix GPS timestamps/quality,
ten contiguous physical 1 Hz magnetic epoch means, independently labeled
Indoor/Outdoor ground truth and physical-session/device split provenance.
Available CIOD, HAR-PMD and normalized ADVIO sources fail one or more of those
requirements. The separate [physical raw-data replay audit](ADAPTIVE_DATASET_REPLAY_READINESS.md)
distinguishes component evidence from a valid full selected-pipeline replay:
even a wheel reference, RTK reference or phone magnetometer alone cannot
establish the unavailable complementary inputs. Both Python gates retain
negative results rather than emit accuracy claims.

Checkpoint verification: standard Flutter suite **1,084 passed / 6 skipped /
0 failed**, `flutter analyze --no-pub` **0 issues**; deterministic
worker/shared Deno **177 passed / 0 failed**. New physical/source readiness
gates have separate deterministic tests; no synthetic source is used to
install a threshold or Android metres. This remains a research branch only:
no Field Evaluation, untouched independent System Benchmark scoring,
production merge or deployment has been performed.

## Final selected engine implementation checkpoint — 2026-12-05

The final owner brief is implemented with documented adaptations: Caramaschi Walking, speed-domain cascaded second-order IIR Running, causal bicycle quality subset, native pedestrian counters, Android Pratama Walking and measured/unavailable Running, corroborated tri-state classification and exclusive distance accounting. One Euro remains an explicit historical comparator. Cycling skips environment and pedometer acquisition.

Independent bounded review: **APPROVE**, all six original defects closed, no unresolved defect; focused Flutter41/41, Python bridge25/25. Actual Dart stop/repeated-coordinate, quality recovery and Cycling-exclusion probes passed. No cross-model review was requested after the owner chose option1.

Broad software verification: Flutter1089 passed/6 declared skips/0 failures; analyzer0 issues; Deno181/181; Python benchmark87/87, readiness8/8, dataset audit9/9, provisioning5/5; Swift native pedometer parse passed. Actual Record -> finalization -> Isar -> JSON -> worker replay passed, including Android Walking and Running speed distance. Android debug APK built successfully. iOS profile packaging is in progress and will be reported with its actual result.

Nine approved source groups and the three explicitly bounded additions/reuses pass local source admission. Dataset screening is closed. See [selected methods](FINAL_SELECTED_ALGORITHMS.md), [parameters](ALGORITHM_PARAMETER_REGISTRY.md), [architecture](FINAL_TRACKING_ARCHITECTURE.md), and [source selection](FINAL_DATASET_SELECTION.json). Engine/configuration freeze and paired supported benchmark execution follow immediately. Physical measurements remain NOT_TESTED; missing measured Running calibration and unsupported public targets do not gate this checkpoint.


## Concurrent checkpoint reconciliation

Remote89ecbb0e was integrated deliberately after it raced the local selected-engine push. Its robust original-source Oxford/Hervanta adapters, validation tests, inactive source comparators and channel firewall are preserved. The reviewed second-order IIR speed-distance runtime and integrated Android Pratama authority remain selected. Oxford co-logged counts keep unknown native-event capture times. Hervanta retains stationary activity and is scored in a separate stationary probe module with the selected Walking engine; it is never presented as an exercise workout. The unpublished pre-merge freeze was never scored and is superseded before execution.


## Final scoped execution freeze

Selected runtime `9b539551bae7f1169811f6d398c34725a935fe13` is frozen in [FINAL_ENGINE_FREEZE.json](FINAL_ENGINE_FREEZE.json). Merged verification:Flutter1103 pass/6 skip/0 fail; analyzer0; Python100 pass. Android debug and unsigned iOS profile packaging succeeded. Scope: nine approved historical groups, bounded432-record FitRec raw Running prefix, one original Nantes mixed smartphone record, six reused ULISS observations. Missing physical reference/calibration remains explicit; no further screening, no score-driven re-selection, no production deployment. Paired supported System Benchmark execution begins from this immutable source.


## Final source-provenance freeze replacement

Saved motion audit provenance and version validation are corrected, independently APPROVED and verified through Record/Isar/worker. Final runtime `4e83c0b389540a6c6670e4fa66797d068cb5caeb` replaces the unexecuted9b53955 freeze. Parameters/methods are unchanged. Actual final checks:Flutter1103 passed/6 declared skip/0 fail at concurrency4, added concurrent policy3/3, Deno182, Python101, analyzer0. Earlier BLE timing failure passed isolated8/8 and complete rerun without suppression. Historical concurrent formative receipts are preserved; no scale/cutoff/default changed from their results. Restart the paired frozen System Benchmark now; no further screening or calibration search.
