# AETRON Research V2 — Locomotion Recognition & False Motion Rejection Plan

- **Document ID:** `AETRON-V2-LOCOMOTION-PLAN-20261202`
- **Status:** **RESEARCH CLOSED — NEGATIVE ADOPTION DECISION.** The supervisor accepted the negative result at `45ebdbe9aff1e3f9e7444590cd478f6b4b8d8d73`. Production adoption of P17 SVM and C1 RF-40 was declined. Protected Z3 remains untouched and unscored. [Final decision](PRODUCTION_ADOPTION_DECISION.md)
- **Research Branch:** `research/v2-locomotion-recognition`
- **Branch Ancestry:** Branched directly from `ekf` governance baseline `ca18f524b72b4911fe390758a5cc2c425835e168`, which is a verified docs-only descendant of immutable Scientific Baseline V1 `6579d87ca5a98b16307905926d09b44c44c75d19` (0 runtime diffs in `lib/`, `ios/`, `backend/`, `test/`).
- **Non-Interference Guarantee:** `main`, `ekf`, Scientific Baseline V1 (`6579d87`), and `research/application-level-validation` are untouched. Existing V1 verdicts (`P0–P7` accepted/restricted, `P8 NOT TESTED`, `P9 GATED`, `G08 FAIL`, `Z3/G06 BLOCKED`) remain unchanged.

---

## 1. Research Problem & Scope

The plan below is the historical research record. The final decision closes the candidate campaign.

A stationary user shaking a smartphone generates false step candidates in AETRON V1's inertial step detectors (`ForestOakStepDetector`: 97/290 standing ShakeUnlock positive trials; `XuRunningStepDetector`: 107 synthetic stationary false steps, 61.46 sitting steps/min, 71.42 standing steps/min). As established in `BASELINE_CAUSAL_PATH_AUDIT.md`, these false steps:
1. Directly corrupt raw and authoritative step counts (`StepTrackingService` explicitly exempts `forestOak`, `oxfordWpd`, `xuRunning` from spike filtering; `WorkoutSessionNotifier` applies no `StepMotionGate`).
2. Conditionally activate `gpsFallbackActive` and accumulate false step-derived distance and (for Forest Oak) false supported moving time when GPS is absent or silent.
3. Cannot directly inflate versioned (`coverage_version: 1`) workout calories, **but** exert a destructive side effect during outdoor GPS outages: adding `stepDistanceMeters > 0` breaks `alignedGpsEdges` and collapses valid GPS workout calories to `0` (`unavailable`).

Research V2 investigates scientifically supported, causal, on-device locomotion recognition coupled with a **Measurement Authorization** layer separating raw diagnostic step events from authoritative measurement.

---

## 2. Registered Independent Hypotheses (Never Aggregated)

| ID | Hypothesis Statement | Evaluation Scope | Current Status |
|---|---|---|---|
| **H5a** | Locomotion recognition reduces false pedestrian detections under stationary and nuisance-motion conditions. | ShakeUnlock (sitting/standing), synthetic stationary, CiTIUS non-walking, HAPT static postures | `PREPARED — EMPIRICAL SCORING PENDING SUPERVISOR` (synthetic S01–S03 PASS) |
| **H5b** | Locomotion recognition preserves genuine Walking and Running step-count performance, including slow movement. | Walking: Oxford WPD, Cambridge, PedEval, CiTIUS; Running: Xu constrained/unconstrained, MotionSense/KU-HAR activity recognition | `PREPARED — EMPIRICAL SCORING PENDING SUPERVISOR` (synthetic S05–S07, S10 PASS) |
| **H5c** | Measurement authorization prevents unsupported steps from contributing to distance, moving time, and workout calories, while preserving eligible GNSS distance, indoor locomotion, and Cycling independence. | Integrated pipeline S01–S14 + worker reconciliation | `DETERMINISTIC SMOKE PASS (15/15)` · `EMPIRICAL INTEGRATION PENDING` |
| **H5d** | The proposed method is suitable for causal smartphone execution without unacceptable latency or computational overhead. | Window duration, hop interval, FLOPs/memory, host microbenchmark, physical iPhone profiling | `HOST MICROBENCHMARK MEASURED` · `IPHONE DEVICE PROFILING NOT TESTED` |

---

## 3. Evidence Pipeline & Stage Status

| Stage | Description | Status |
|---|---|---|
| **Y** | Published paper metrics & Equation/Table/Figure locators (`P17`, `P18`, `P19`, `DePedo`, Running shortlist) | `COMPLETE` (`SCIENTIFIC_SOURCE_MATRIX.md`) |
| **Y′** | Reference algorithm reproduction implementations (`tooling/v2_locomotion/`) | `IMPLEMENTATION READY` · `EMPIRICAL REPLAY PENDING SUPERVISOR` |
| **Z1** | Test-only candidate & authorization components (`tooling/v2_locomotion/`, `test/research/v2_locomotion/`) | `IMPLEMENTATION READY` · `DETERMINISTIC UNIT PASS (15/15)` · `FLUTTER HOST TEST NOT RUN ON WINDOWS` |
| **Z2** | Integrated AETRON measurement pipeline replay (S01–S14) | `SYNTHETIC SMOKE PASS (14/14 SCENARIOS)` · `EMPIRICAL REPLAY PENDING SUPERVISOR` |
| **Z3** | Protected participant-disjoint independent evaluation (CiTIUS protected split & Running protected split) | `BLOCKED — AWAITING SUPERVISOR PROTOCOL APPROVAL & INDEPENDENT REVIEWER CUSTODY` |
| **F** | Physical iPhone validation (including Apple Core Motion observational comparison & permission-path audit) | `NOT TESTED` (requires physical iPhone + macOS Xcode) |

---

## 4. Candidate Matrix

| ID | Description | Provenance Level | Status |
|---|---|---|---|
| **B0** | Frozen AETRON V1 (`6579d87`) | Production Baseline | Active Reference |
| **B1** | V1 + existing `StepMotionGate` (5-step bout rule, unused in prod) | Historical Comparator | Smoke Tested |
| **C1** | Casado et al. (2020) [P17] 2.5 s / 100 Hz causal feature classifier (CiTIUS) | `Y′` Scaffold Ready (requires dev-split fit) | Pending Dev Fit |
| **C2** | Rodríguez et al. (2018) [P18] recursive Bayesian std + SVM filter | `L2_ADAPTATION` (original SVM weights unavailable) | Pending Dev Fit |
| **C3** | Kang, Huang & Qi (2018) [P19] 3.2 s / 20 Hz gyroscope FFT + Authorization | `Y′` Faithful Reproduction (Walking only) | Smoke Tested |
| **C4** | Apple Core Motion `CMMotionActivityManager` | Observational Evidence Only (not ground truth) | `NOT TESTED` (iOS device required; `AetronStepSensorPlugin.swift` lacks `CMMotionActivityManager` and has `requestPermission` mismatch) |
| **C5** | Preregistered Accel+Gyro spectral concentration + Authorization (`C5_PROTO`) | Experimental Prototype (Walking + Running) | Smoke Tested; empirical promotion gated |

---

## 5. Governance & Approval Gates

- **Completed Under Immediate Authorization:** Source inspection, literature verification, dataset eligibility audit, baseline causal-path audit, reference reproduction code, test-only candidates, deterministic synthetic S01–S14 smoke suite, preregistered protocol, independent methodology review, and immutable research-branch commit.
- **Explicitly Held Pending Scientific Supervisor Review:**
  1. New empirical scoring on exposed or newly provisioned datasets (CiTIUS, MotionSense, KU-HAR, ShakeUnlock, Xu, PedEval).
  2. Protected dataset download, participant-disjoint split freeze, and independent Z3 evaluation.
  3. Any post-result threshold or candidate modification.
  4. Any production runtime modification (`lib/`, `ios/`, `backend/`) or merge to `ekf`/`main`.
