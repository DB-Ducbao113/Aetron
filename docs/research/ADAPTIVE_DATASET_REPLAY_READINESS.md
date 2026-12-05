# Adaptive dataset replay readiness — source-level audit

**2026-12-05 · worktree HEAD `aa405a1` · inspection only.** This note and the
read-only tool below do **not** run the selected AETRON pipeline, fit parameters,
score an independent System Benchmark, establish field accuracy, or approve
released datasets. All inspected sources have appeared in exposed prior
development/diagnostic work.

## Audit invocation and actual local store

The isolated adaptive worktree has **no** `tooling/data` directory. The actual
existing approximately **26 GiB** research store is in sibling
`../tooling/data` relative to this worktree. The tool probes that sibling by
default when its own checkout has no data folder; an explicit `--data-root`
overrides both. It reads existing source bytes, does not extract/rewrite ZIPs,
does not execute historical benchmark runners and does not read protected
rosters. Relative evidence paths in the JSON avoid leaking local workstation
paths or individual traces.

```sh
python3 -m unittest tooling/verification/adaptive_tracking/test_dataset_readiness.py -v
python3 tooling/verification/adaptive_tracking/dataset_readiness.py \
  --data-root ../tooling/data
```

**Observed result:** 8 inspected local source groups, 8 with schema/exemplar
bytes present, **0 eligible full adaptive-pipeline input groups**, 0 approved
independent full-system evaluations. The tool's `source_bytes_checked=true`
denotes this scoped, bounded local byte/schema probe. **It does not attest a
complete fresh cryptographic re-audit of each original publisher archive, all
recordings or source licenses.** The tracked
[`SYSTEM_DATASET_PREPARATION.json`](SYSTEM_DATASET_PREPARATION.json) and
[`SYSTEM_DATASET_PREPARATION.md`](SYSTEM_DATASET_PREPARATION.md) retain the
earlier extensive publisher checksum/membership receipts and distinct analysis
units. The other historical/candidate sources are not exhaustively reopened by
this targeted tool; **uninspected is not equivalent to absent**.

## Requirements and field distinctions

For a single recorded **Walking or Running** physical session, the stringent
joint-input gate requires:

1. Real device identity **and** grouping by original participant and physical
   session, with correlated phones/placements/windows in the same split.
2. Original sensor *capture* time, distinct from delivery/receipt or an
   arbitrary normalized row index, with timestamp origin and gaps retained.
3. Valid phone GNSS coordinates **and observed horizontal uncertainty** for
   the same session.
4. Actual one-second epoch means of magnetic **magnitude** formed from
   captured three-axis measurements. A single unlabeled `Mag` scalar, an
   assumed 1 Hz stream, a normalized feature or a ten-second variance is not
   interchangeable. An offline derivation is a *candidate* until implemented
   causally, with real clock alignment, missing buckets and coverage audited.
5. Authenticated Android `Sensor.TYPE_STEP_COUNTER` cumulative readings,
   source and reset/lifecycle semantics; a step aggregate, hand-built event,
   research detector count or author-reported hardware column with unknown API
   provenance is insufficient.
6. Independent, aligned **measured metres** (wheel/phase RTK) and independently
   counted **footfalls** (manual/video or documented equivalent). Original
   reference-device step counts are evaluator-only component reference, not
   evidence of witnessed manual steps. Reference measurements are never
   substituted into runtime inputs.

For **Cycling**, pedestrian count/distance and reference footfalls are **not**
required or permitted; all other joint GNSS/magnetic/reference coverage remains
necessary for the present strict full replay criterion. Independent
environment-label and observer-timed physical transition evidence are separate
evaluation gates; their absence means no supported classification accuracy or
transition-latency endpoint even when raw sensor replay might be possible.
Neither a binary IOD label nor a GPS outage may be treated as a physically
timestamped indoor/outdoor crossing.

The `observed`, `derived_candidate`, `reference_only`, and `unavailable`
statuses are deliberately distinct. The gate counts **only** `observed`
channels from one verified joint session. For example, a source with valid
phone GPS and a *different* dataset with Android counters cannot create one
fictional complete workout. Even the synthetic all-observed positive unit
test returns only `ELIGIBLE_INPUTS_ONLY`, never independent-test acceptance.

## Local source findings

| Dataset | Actual locally inspected source/evidence | Safe bounded use | Blocking full replay channels |
|---|---|---|---|
| **Caramaschi Dryad v6** | Original `Data.zip`: subject/testName/device, source-relative position `ms` and `confInterval`, trundle-wheel `distanceReference`. Previous pinned audit: **203 walking tracks, 19 participants**, of which 146 satisfied the historical *different* integrated-input screen. | Exposed Walking GNSS-distance component, grouped by person and source trial; wheel truth evaluator-only. | No Android raw counter, physically verified per-step count, one-second magnetic epochs; relative `ms` alone does not prove native capture-clock provenance. iOS `steps.csv` cannot masquerade as Android. |
| **TU Wien Walking** | **10** real Pixel phone/phase-measured RTK pairs: `time_ms` capture, `logger_time_ms` receipt, positive `accuracy`, source coordinates, `GNSSPhaseMeasuredRTK` references at matching timestamps. This probe enforces at least **61 matched fixes** per admitted phone window. | Exposed paired Walking GNSS-distance component. | No corresponding magnetic one-second means, Android step counter, manually measured footfalls. Five `dataset_31..35` outings observed across two phones must remain grouped, not ten independent physical outings. |
| **TU Wien Cycling** | Original bike GNSS-log/RTK-member ZIP present; **four ride folders** and multiple phone views. A real `Fix,GPS` sample with positive `AccuracyMeters` and `UnixTimeMillis`, plus timestamped three-axis `UncalMag` (including bias fields), are present in the inspected logger. Historical pinned audit: 10 phone recordings, 14 correlated reference-tier views. This tool does not rerun the full bike parser/RTK-quality filtering. | Exposed Cycling GNSS/RTK component, subject to historical quality masks. Timestamped *raw* magnetometer samples support a possible causal transform, not a completed one-second feature. | No established causal one-second magnetic **epoch means** or independently timed scene transitions; full per-ride temporal/quality coverage is not certified. Reference-tier copies are not independent rides. |
| **SHL Running** | Real replay manifest/shards exist; verified sample `shl-010` contains original-capture-offset events, real three-axis magnetic vectors and GPS with horizontal accuracy. Earlier audit: **54 jobs, 88 windows**. Its conversion is traceable in `shl_prepare.py`; source `base_utc_ms` plus event offsets are not reception time. | Exposed Running motion/scene and partial temporal GNSS/magnetic *component* experiments with missingness reported. | No physical session cross-device identifier verified, no Android native counter, no independent surveyed Running metres/steps; magnetic one-second means would need a new **lossless causal derivation** with gap audit. Per-window sensor completeness unverified. |
| **Cambridge CIOD** | Original labeled CSV with `Mag`, light and recording markers; prior MD5-certified audit: **85 recordings**, 1,473,287 rows. | Exposed limited indoor/outdoor feature-classifier component. | No physical capture epoch clock, one-second magnetic epoch means, matching GNSS uncertainty, Android native counter or reference movement metres/steps. `IO` labels stay evaluator-only. |
| **HAR-PMD** | Existing `public_iod_epochs.csv` with `recording/second/mag/label`; earlier audit: **52 recordings**, 31,250 normalized epochs. | Exposed IOD component only. | Normalized second and magnetic feature do not establish actual sensor capture time or raw epoch means; GPS uncertainty columns are empty in inspected rows; no native counter, wheel or manual steps. |
| **ADVIO** | Existing route-normalized IOD CSV, earlier audit: **8 routes**, 1,619 normalized epochs. | Exposed scene-context classifier component only. | No true physical doorway times, synchronized actual 1 Hz magnetic source means and Android cumulative counter/reference metres/steps. A `gps_accuracy` context value without a same-session raw fix stream does not authorize GPS replay. |
| **Oxford WPD** | Source-count columns in **12** real walking CSVs; earlier publisher-hash audit: **6/12** traces change the author hardware column, two participants. | Exposed walking step-count comparison against author reference-device column only. | Counter's Android `TYPE_STEP_COUNTER` provenance not verified; reference-device steps are not independent manual footfalls; no wheel metres, GNSS with accuracy or 1 Hz magnetic epoch means. |

Other locally stored scientific inputs remain appropriately **scoped or
unverified**, rather than quietly converted into missing full-system channels:
Hervanta S1 (three already audited *stationary* phone/GNSS windows, no movement
distance truth), ShakeUnlock (posture-stress traces with rights pending),
SLEDataset2 and RBDS (exposed stride/biomechanical fit data, not AETRON
Android device calibration), ULISS (separate foot-sensor reference, not a
verified Android native counter), OxIOD, and legacy authored detector fixtures.
The existing registry governs their exact version, membership and status;
this tool does not award them replay eligibility without inspecting a single
fully observed native phone session.

## Data transport and scientific boundaries

- Preserve original timestamps, clock units/origin, actual reporting gaps,
  source device, participant and trial identity. A shard/window, a second
  normalized row, two phone views and a copied blackout mask are not
  independent sessions. Group split parents by actual person/physical outing;
  if unknown, retain **unknown**, not guessed independence.
- Keep native counter continuity/reboot, pause, permission and source-handover
  ownership explicit. The calibrated Android distance coefficient must be
  derived only from separately acquired **DEV** wheel+manual-step trials and
  pass disjoint DEV validation; otherwise distance remains **null**.
- A `reference_m`/ground-truth trajectory belongs to a separate scoring
  channel; never pass it as a filtered GPS input, an inferred native metre
  delta, synthetic Android step timing, magnetic magnitude or GPS uncertainty.
- Existing simulated outages, patches and synthetic test fixtures validate
  code behavior only. They do **not** become independent physical transitions,
  true captured timestamps or real device sensor availability.
- No single inspected dataset supports *simultaneous*, per-physical-session,
  captured GNSS uncertainty, magnetic 1 Hz epoch means, Android counter,
  independently surveyed distance and independently counted steps. Therefore
  **the current machine permits targeted component diagnostics but not a
  scientifically supported full adaptive pipeline replay**. Actual newly
  recorded device sessions and independent references are the missing evidence.

Validation in this task is only deterministic unit tests and the read-only
local source audit. No integrated benchmark, full model replay, calibration
fit, device test, commit, push or deployment has been performed.
