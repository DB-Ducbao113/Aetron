# Candidate Implementation Trace — AETRON Research V2

- **Branch:** `research/v2-locomotion-recognition`
- **Production Runtime Diff Check:** `0` files modified in `lib/`, `ios/`, or `backend/`. All V2 implementations are strictly **test-only / research-only**.

---

## 1. Test-Only Python Reference & Integrated Replay Package (`tooling/v2_locomotion/`)

| File | Role | Key Symbols | Dependencies |
|---|---|---|---|
| `tooling/v2_locomotion/p19_kang_gyro_walking.py` | Candidate **C3** faithful P19 reproduction | `classify_kang_windows`, `rfft_magnitudes`, `KangWindowResult` | Python 3 stdlib only (`math`, `cmath`) |
| `tooling/v2_locomotion/p17_casado_walking.py` | Candidate **C1** P17 feature extractor & CiTIUS loader | `extract_window_features`, `load_citius_recording`, `P17FeatureVector` | Python 3 stdlib + `p19_kang_gyro_walking` |
| `tooling/v2_locomotion/p18_rodriguez_step_gate.py` | Candidate **C2** P18 recursive Bayesian filter scaffold | `P18BayesianWalkingFilter`, `P18BayesStepState` | Python 3 stdlib only |
| `tooling/v2_locomotion/measurement_authorization.py` | Stage 2 Measurement Authorization & Candidate **C5_PROTO** | `MotionEvidenceState`, `authorize_step_candidate`, `classify_motion_state_c3_kang`, `classify_motion_state_c5_spectral_proto` | Python 3 stdlib + `p17` / `p19` |
| `tooling/v2_locomotion/s01_s14_smoke_harness.py` | Stage 4 deterministic S01–S14 replay harness mirroring audited V1 causal paths | `build_s01_to_s14_scenarios`, `simulate_pipeline`, `run_all_smoke_scenarios` | Python 3 stdlib |
| `tooling/v2_locomotion/test_v2_locomotion.py` | Deterministic `unittest` verification suite (15 test cases) | `TestP19KangReproduction`, `TestP17AndP18Scaffolds`, `TestMeasurementAuthorizationInvariants`, `TestS01ToS14DeterministicSmokeSuite` | Python 3 `unittest` |

---

## 2. Test-Only Dart Production-Seam Suite (`test/research/v2_locomotion/`)

| File | Role | Actual Production Seams Exercised | Host Execution Status |
|---|---|---|---|
| `test/research/v2_locomotion/v2_locomotion_authorization_test.dart` | Dart test-only authorization & S01/S12/S13/S14/B1 production-seam checks | `ForestOakStepDetector`, `XuRunningStepDetector`, `StepMotionGate`, `WorkoutTrackingEngine.supportsStepFallback`, `WorkoutMotionAccounting` | **NOT RUN ON THIS WINDOWS HOST** (Flutter SDK absent on this host; ready for `flutter test test/research/v2_locomotion/v2_locomotion_authorization_test.dart` on macOS/CI). |

---

## 3. Architectural Boundary Preserved

```
Raw IMU (Accel + Gyro) + Optional Eligible GNSS
  -> Causal Feature Extraction (P17 / P19 / C5_PROTO)
  -> Locomotion Recognition -> MotionEvidenceState {WALKING, RUNNING, NON_LOCOMOTION, UNKNOWN}
  -> Step Detector (Raw step events ALWAYS preserved for auditing)
  -> Measurement Authorization (authorize_step_candidate)
       * Cycling -> always isolated (0 pedestrian authority)
       * Manual Pause -> always blocked
       * UNKNOWN -> abstain (never fabricate stationary, distance, or calories)
       * NON_LOCOMOTION -> reject authority (prevents false fallback & alignedGpsEdges collapse)
       * Matched WALKING / RUNNING -> authorize step count, cadence, and (if !stationaryGpsLock) step distance & moving time
  -> Workout Metrics & Canonical Worker Reconciliation
```
