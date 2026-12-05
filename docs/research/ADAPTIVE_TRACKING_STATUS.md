# Simplified thesis execution — 2026-12-05

Thesis: **Design and Evaluation of a Dual-Mode Mobile Fitness Tracking Application with Rule-Based Environment Classification.**

Owner's supplied implementation brief and the final scope lock in
[ADAPTIVE_TRACKING_PLAN.md](ADAPTIVE_TRACKING_PLAN.md) govern this branch.
Implementation is authorized by the owner's instruction to begin immediately;
there is no additional planning approval gate. Production release is not authorized.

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
| REQ-02 | Selected GPS Kalman preserves author model, equations, parameters, initialization and timing | Source screening IN PROGRESS; no eligible source selected yet |
| REQ-03 | Invalid GPS/count/timestamp/accuracy inputs and duplicates cannot add distance | Native boundary and existing GPS validation checks pending |
| REQ-04 | Client and worker use one explicit Haversine radius and metre convention | VERIFIED: worker matches the installed Dart Geolocator sphere |
| REQ-05 | Walking/running use native steps and optional native metre distance | Native port pending |
| REQ-06 | Android distance needs mode-specific published calibration; cycling never uses steps | No running coefficient invented; unavailable contract pending |
| REQ-07 | Environment has indoor/outdoor/uncertain, with available, sourced/calibrated inputs | Rule source/input audit pending |
| REQ-08 | Each interval has at most one distance authority; no retroactive handover credit or gap chord | Existing ownership audit and regression pending |
| REQ-09 | Pause/resume, delayed/restarted sensors and missing measurement preserve explicit coverage | Lifecycle regressions pending |
| REQ-10 | Live/final/UI/local/cloud/worker metrics agree | Integration pending |
| REQ-11 | Code verification uses deterministic vectors and edge cases | Native/geometry/ownership checks pending; no full paper reproduction |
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

Files: worker `index.ts`, its new `adaptive_haversine_parity_test.ts`,
`test/adaptive_haversine_parity_test.dart`,
`test/fixtures/adaptive_haversine_vectors.json`. No database migration or hosted
worker deployment. Stored canonical-result reconciliation remains separate from
this arithmetic check; no historical workout is rewritten here.
