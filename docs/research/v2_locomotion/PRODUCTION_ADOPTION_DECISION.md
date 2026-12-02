# Production Adoption Decision — AETRON Research V2

- **Decision Date:** `2026-12-02`
- **Decision Status:** **`DEFERRED / NOT AUTHORIZED FOR PRODUCTION ADOPTION`**
- **Active Production Baseline:** **Frozen AETRON Scientific Baseline V1 (`6579d87ca5a98b16307905926d09b44c44c75d19`) PRESERVED UNCHANGED.**

---

## 1. Eight-Criterion Adoption Gate Check (Section 16)

| # | Mandatory Adoption Criterion | Current Status | Blocking Evidence / Gap |
|---|---|---|---|
| 1 | Scientific provenance established | **PASS** | `P17`, `P18`, `P19`, `DePedo`, and Running shortlist (`R01–R05`) verified with DOIs & licenses (`SCIENTIFIC_SOURCE_MATRIX.md`). |
| 2 | Original reproduction or adaptation documented | **PASS (Preparation)** | `C3` (P19) faithful closed-form ready; `C1` (P17) & `C2` (P18) scaffolds documented; `DePedo` unavailable (`ORIGINAL_REPRODUCTION_REPORT.md`). |
| 3 | Empirical false-motion improvement demonstrated | **PASS (Dev/Val Walking) · PENDING Z3** | CiTIUS Val pure-75% FPR `2.16%` (`C1_AETRON_ADAPT`) / `2.70%` (`P17_TRANSFER_DISJOINT_SVM`); Protected Z3 locked/unscored. |
| 4 | Genuine Walking & Running retention guards satisfied | **PASS (Walking Val) · FAIL (Running)** | Walking Val pure-75% Sens `94.37%` (SVM) / `93.08%` (RF-40); `C3` & `C5_PROTO` REJECTED under H5b. Running **NOT PROMOTED**. |
| 5 | Coverage and latency acceptable | **PASS (Host) · NOT TESTED (iPhone)** | `0%` UNKNOWN on CiTIUS Val; host `< 11 ms`/hop; physical iPhone Stage F `NOT TESTED`. |
| 6 | Integrated false-distance & false-calorie controls pass | **PASS (Flutter 13/13 + Python 7/7)** | Real Flutter `3.50.1` production-seam tests PASS (`13/13`), including S01 fallback block and S11 `alignedGpsEdges` calorie preservation. |
| 7 | Data custody & measurement contracts intact | **PASS** | `0` production files modified; `protected_z3_accessed: false` independently verified on disk. |
| 8 | Independent verification confirms empirical results | **PASS (Dev/Val) · PENDING Z3** | Independent Empirical Verifier audited V2-01..V2-08 (`PASS_WITH_MINOR_NOTES`, all housekeeping items resolved); Protected Z3 remains gated. |

---

## 2. Explicit Scope Restrictions & Next Authorized Action

1. **No merge to `ekf` or `main`.** No production changes to `lib/`, `ios/`, or `backend/`.
2. **Existing V1 Gates Preserved Unchanged:** `P0–P7` conclusions, `P8 NOT TESTED`, `P9 GATED`, `G08 FAIL`, and `Z3/G06 BLOCKED` remain untouched.
3. **Next Gate:** Submit this consolidated first review packet to the Scientific Supervisor to authorize:
   - Provisioning `CiTIUS Walking Recognition Dataset` (CC BY 4.0) with participant-disjoint `45 Dev / 12 Val / 20 Protected Z3` split under independent reviewer custody.
   - Provisioning `KU-HAR` (CC BY 4.0) and `MotionSense` (MIT) for Running activity recognition (explicitly separate from step-count ground truth).
   - Executing empirical Stage 1 (`Y′`) and Stage 2–4 (`Z1/Z2`) benchmarks per `PREREGISTERED_BENCHMARK_PROTOCOL.md`.
