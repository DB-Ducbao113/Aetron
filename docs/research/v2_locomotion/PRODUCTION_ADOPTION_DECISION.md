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
| 3 | Empirical false-motion improvement demonstrated | **PENDING** | Synthetic S01–S03 PASS; empirical ShakeUnlock / CiTIUS / HAPT scoring gated on supervisor approval. |
| 4 | Genuine Walking & Running retention guards satisfied | **PENDING** | Synthetic S05–S07, S10 PASS; empirical Oxford/Cambridge/PedEval/CiTIUS/Xu/KU-HAR/MotionSense scoring gated. |
| 5 | Coverage and latency acceptable | **PENDING / NOT TESTED** | Host microbenchmarks PASS (`< 11 ms`/hop); empirical onset/recovery & iPhone latency `NOT TESTED`. |
| 6 | Integrated false-distance & false-calorie controls pass | **PASS (Synthetic) / PENDING (Empirical)** | Deterministic S01–S14 PASS (`15/15`), including S11 `aligned_gps_edges` protection; Dart host & empirical replay pending. |
| 7 | Data custody & measurement contracts intact | **PASS** | `0` production files modified; `coverage_version: 1`, Cycling isolation, and `UNKNOWN` semantics preserved. |
| 8 | Independent verification confirms empirical results | **PENDING (Methodology Reviewed)** | First-packet methodology & deterministic review completed (`INDEPENDENT_VERIFICATION_REPORT.md`); empirical & protected Z3 verification pending. |

---

## 2. Explicit Scope Restrictions & Next Authorized Action

1. **No merge to `ekf` or `main`.** No production changes to `lib/`, `ios/`, or `backend/`.
2. **Existing V1 Gates Preserved Unchanged:** `P0–P7` conclusions, `P8 NOT TESTED`, `P9 GATED`, `G08 FAIL`, and `Z3/G06 BLOCKED` remain untouched.
3. **Next Gate:** Submit this consolidated first review packet to the Scientific Supervisor to authorize:
   - Provisioning `CiTIUS Walking Recognition Dataset` (CC BY 4.0) with participant-disjoint `45 Dev / 12 Val / 20 Protected Z3` split under independent reviewer custody.
   - Provisioning `KU-HAR` (CC BY 4.0) and `MotionSense` (MIT) for Running activity recognition (explicitly separate from step-count ground truth).
   - Executing empirical Stage 1 (`Y′`) and Stage 2–4 (`Z1/Z2`) benchmarks per `PREREGISTERED_BENCHMARK_PROTOCOL.md`.
