# AETRON — Minimal P8 Physical Reference Field Guide (Workstream C)

**Date:** 2026-12-02 · **Status:** **NOT TESTED** (Awaiting Owner Execution)  
**Compatible with:** [P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md](../P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md) & [P8_OWNER_FIELD_CHECKLIST_20261201.md](../P8_OWNER_FIELD_CHECKLIST_20261201.md)  
**Frozen runtime:** `6579d87ca5a98b16307905926d09b44c44c75d19`

---

## 1. Equipment & Workload Guarantee

No RTK rover, motion-capture lab, or indirect calorimeter is required. This guide adds **zero extra workout records** beyond the existing P8 three-record plan (`R01` Walking, `R02` Running, `R03` Cycling):

- **Required:** One iPhone with signed profile/release AETRON build (`6579d87`), Google Maps (web/mobile "Measure distance"), a stopwatch (independent phone/watch), and manual step counting.
- **Optional (higher precision):** Measured 400 m athletics track (preferred over Google Maps for `R01`/`R02`), or short video clip for independent step verification.
- **Do not expand the physical campaign** beyond `R01–R03` without explicit owner decision. Repeated trials are preferred only if the owner chooses to repeat a route; single-trial runs MUST be reported as **single-trial APE**, never multi-trial MAPE.

---

## 2. Three-Record Field Reference Procedure

### R01 — Walking (Scenarios F01–F07, F10)
1. **Route definition:** Pre-measure a clearly defined flat route (prefer a known-length athletics track; otherwise use Google Maps "Measure distance" along the exact footpath/lane you will walk, recording start/end landmarks and rounding resolution).
2. **Stationary & nuisance controls (F01, F02, F07):**
   - Stand still for `>= 60 s` (log stopwatch duration, observed AETRON false distance and false steps).
   - Shake phone while standing still for `30 s` (log false steps), then walk smoothly (observe recovery).
3. **Manual step-count bout (F03):** Walk **100 manually counted slow steps** on a defined segment; record stopwatch duration for that exact 100-step bout (keep `step_interval_duration_sec` separate from total workout duration so cadence is never inferred from an incompatible interval).
4. **Known-length walk & speed change (F04, F05):** Walk the documented reference route; record reference distance, actual traveled path (note any detours/crossings), stopwatch elapsed time, and AETRON distance, steps, cadence, speed, and pace.
5. **Stop/resume (F06) & Indoor/outdoor (F10):** Perform a timed `>= 30 s` complete stop and resume (record stop/resume wall timestamps and clock domain); walk outdoor → indoor → outdoor across a clear doorway and note whether advisory IOD state updates and transition lag.

### R02 — Running (Scenarios F08, F11, F12)
> **Visible Governance Restriction:** Running retains the known shipping **Xu stationary false-step defect** (`107` false steps on seed-42 noise) and pending **`RUN-01` / `RUN-02`** owner eligibility decisions. Do not claim validated Running step/indoor authority from `R02`.

1. **Known-length run (F08):** Run a documented reference route (measured track preferred, or Google Maps measured path). Record reference distance, stopwatch elapsed time, and AETRON distance, speed, and pace.
2. **Optional step verification:** Manually count or video-annotate steps for a clearly bounded interval only if safe and feasible; otherwise leave `reference_steps: null` (`NOT_TESTED`).
3. **Lock screen & natural GNSS (F11, F12):** Lock the iPhone screen for part of the run to verify timer/sensor continuity; if natural weak GNSS (underpass/tree canopy/urban canyon) occurs, note wall timestamp and recovery behavior.

### R03 — Cycling (Scenarios F09, F13, F14)
> **SAFETY RULE:** All iPhone interaction (start, pause, stop, toggling Airplane Mode, reading screenshots) MUST occur **only while completely and safely stopped**. Never interact with the phone while riding.

1. **Known-length cycle (F09):** Ride a documented reference route; record reference distance, stopwatch elapsed time, and AETRON distance, speed, and pace.
2. **Zero pedestrian contribution:** Confirm in exported local Isar snapshot (`step_distance_m == 0`) that Cycling adds zero pedestrian distance.
3. **Offline save & continuous ride (F13, F14):** While safely stopped, test offline save and ordinary reconnect (verify single record, zero duplicate upload), and verify continuous recording stability over the ride.

---

## 3. Reference Limitations & Mandatory Metadata

- **Google Maps is a mapped reference, NOT surveyed ground truth.** Do NOT assign unsupported numerical uncertainty bounds (such as `±10 m` or `±0.5 m`) to Google Maps or an uncalibrated track. Distinguish **measurement display/rounding resolution** (the smallest unit printed by the tool, e.g. `1 m` or `0.01 km`) from **actual reference uncertainty** (which depends on map digitization, lane curvature, start/stop alignment, and path deviation and is uncalibrated without surveying). Always log:
  1. Exact route endpoints and turn-by-turn definition.
  2. Measurement tool and its printed **rounding/display resolution** (distinct from actual uncertainty).
  3. Any actual path deviation (crosswalks, lane changes, GPS warm-up walk).
  4. Never confuse a turn-by-turn navigation ETA route estimate with the actual traveled trajectory.
  5. Do not claim direct equivalence to Gilgen-Ammann et al. (2020) (which used wrist-worn watches and a calibrated trundle wheel).
- **Single-trial APE vs multi-trial MAPE:** With 1 record per mode (`R01`, `R02`, `R03`), report `SINGLE_TRIAL_APE_ONLY` per trial. Only compute `MAPE` when `>= 2` eligible trials exist in the same mode/protocol group. Never pool Walking, Running, and Cycling to claim a global application PASS.

---

## 4. Automatic Evaluation Handoff (Workstream D)

After completing `R01–R03` and extracting the copied Isar snapshot using the authorized P8 tools (`inspect_copied_isar_test.dart` + `p8_evidence.py`):

1. Copy [`tooling/verification/app_validation/p8_reference_template.json`](../../../tooling/verification/app_validation/p8_reference_template.json) into your private P8 folder.
2. Fill in only your observed reference numbers (`reference_distance_m`, `reference_steps`, `reference_duration_sec`, `route_reference_method`, `device_evidence_ids`) and point `private_dir` to your P8 evidence folder. Leave any unobserved field as `null`.
3. Run:
   ```bash
   python tooling/verification/app_validation/app_validation_eval.py "$P8_DIR/p8_reference_suite.json" --output "$P8_DIR/app_validation_report.json"
   ```
4. Optionally import `app_validation_report.json` into the **Physical Validation** section of `docs/scientific_presentation/report/index.html` (local browser only; zero network calls).
