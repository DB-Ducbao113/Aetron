# Independent Scientific Verification Report — AETRON Research V2

- **Reviewer Role:** Independent Scientific Verification Reviewer (Read-Only Subagent Audit)
- **Audit Date:** `2026-12-02`
- **Audited Branch / Base:** `research/v2-locomotion-recognition` branched from `ekf` (`ca18f524b72b4911fe390758a5cc2c425835e168`)
- **Overall Verdict:** **`PASS_WITH_MINOR_NOTES`** (Ready for Scientific Supervisor review; empirical scoring and production adoption remain gated)

---

## 1. Mandatory Verification Checklist

| # | Audit Criterion | Status | Exact Evidence |
|---|---|---|---|
| 1 | Zero production files modified (`lib/`, `ios/`, `backend/`) | **PASS** | `git diff --name-status ekf` returned empty (`0` tracked modifications). |
| 2 | Protected branches & baselines untouched (`main`, `ekf`, `6579d87`, `research/application-level-validation`) | **PASS** | `main = 48a2738f...`, `ekf = ca18f524...`, `6579d87 = 6579d87c...`, `research/application-level-validation = 386ec79f...` all verified intact. |
| 3 | Unexecuted stages explicitly labeled `PENDING` / `BLOCKED` / `NOT TESTED` with zero fabricated empirical numbers | **PASS** | Verified across all 12 deliverables, HTML report, and JSON registry; only historical V1 numbers and measured synthetic smoke/host-latency outputs are reported. |
| 4 | Synthetic S01–S14 clearly distinguished from empirical human-motion evidence | **PASS** | `deterministic_smoke_results_20261202.json` sets `"evidence_class": "SYNTHETIC_ENGINEERING_CHECK"`, `"empirical_human_motion_evidence": false`; mirrored across markdown/HTML/Dart artifacts. |
| 5 | H5a–H5d registered and evaluated independently (no aggregate score) | **PASS** | `V2_LOCOMOTION_RESEARCH_PLAN.md` and `PREREGISTERED_BENCHMARK_PROTOCOL.md` define independent hypotheses and separate criteria with no composite score. |
| 6 | P17–P19, DePedo, and Running-specific sources accurately scoped | **PASS** | Walking-only scope enforced for P17/P18/P19 (`S07` confirms C3 rejects 2.8 Hz running); `DePedo` marked `UNREPRODUCIBLE — ARTIFACTS UNAVAILABLE`; `MotionSense`/`KU-HAR`/`RealWorld` scoped to activity recognition only (not step-count GT); `SHL` excluded from commercial model training (`CC BY-NC-ND 4.0`). |
| 7 | JSON-to-Markdown parity & independent live replay | **PASS (Discrepancy Corrected)** | Independent execution of `python -m unittest tooling/v2_locomotion/test_v2_locomotion.py -v` passed **`15/15` (`0.832 s`)**; live `run_all_smoke_scenarios()['results'] == saved['results']` returned **`True`**. Minor rounding transcription (`0.0306` vs `0.03069 → 0.0307` in `S11 B0`) was caught and corrected in `INTEGRATED_FALSE_MOTION_RESULTS.md`. |
| 8 | All 12 required deliverables present | **PASS** | All 12 required files under `docs/research/v2_locomotion/` plus HTML report, JSON outputs, Python reproduction package, and Dart production-seam test suite verified present. |

---

## 2. Methodological Caveats & Residual Risks Disclosed to Scientific Supervisor

1. **Per-Interval Transition False-Step Attribution (`s01_s14_smoke_harness.py:471` — Required Fix Before Empirical Transition Scoring):**
   - `false_step_count = max(0, auth_steps - scenario.ground_truth_steps)` computes a net session total rather than attributing each authorized step to its interval label.
   - Independent replay inspection revealed causal window transition-out spillover masked by startup `UNKNOWN` latency:
     - **`S09` (Walk → Shake):** `C3` authorized `15` walk + `4` shake false steps (`19` vs `GT=19`); `C5_PROTO` authorized `16` walk + `1` shake false step (`17` vs `GT=19`).
     - **`S11` (Walk → Outage+Shake → Walk):** `C3` authorized `25` walk + `3` shake false steps at `10–12 s` before the window flipped to `NON_LOCOMOTION` (before fallback threshold, so `step_derived_meters = 0.0` and `aligned_gps_edges = True` remained intact); `C5_PROTO` authorized `24` walk + `0` shake false steps.
     - **`S08` (Shake → Walk):** Both `C3` and `C5_PROTO` had `0` false steps during Shake.
   - **Action:** Empirical Stage 2/4 scoring MUST use per-event interval attribution (never net-offset by missed startup steps).
2. **Candidate-to-Activity Routing Policy (`measurement_authorization.py:155-158`):**
   - Walking-only classifiers (`C1`, `C2`, `C3`) must be disallowed at the candidate-routing layer for `running` sessions before empirical deployment.
3. **Git Tracking & Working-Tree Hygiene:**
   - `.gitignore:105` ignores `/tooling/*`; `tooling/v2_locomotion/*.py` is explicitly force-staged (`git add -f`, excluding `__pycache__/`) into the `research/v2-locomotion-recognition` commit while leaving unrelated untracked `docs/research/app_validation/` untouched and unstaged.
4. **Unexecuted Host/Device Checks & Unverified Live Licenses:**
   - `test/research/v2_locomotion/v2_locomotion_authorization_test.dart` is ready for Flutter hosts (`NOT RUN ON WINDOWS HOST` — Flutter SDK absent).
   - `KU-HAR` and `MotionSense` live license files remain to be verified upon supervisor-authorized provisioning (`license_verified_live: false`).
   - Physical iPhone Stage F (`C4` Apple Core Motion, background gyroscope throttling, battery/thermal) remains **`NOT TESTED`**.
   - Production adoption remains **`DEFERRED / NOT AUTHORIZED`**; Frozen V1 (`6579d87`) is preserved unchanged.
