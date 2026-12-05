# Unified adaptive tracking correction

Owner correction supersedes conflicting historical claims that indoor Walking
and Running are separate engines or personal calibration is mandatory.
Checkpoint base: `74b190edf61bbd0d5612387dfbf68cede61d1efa`; preserved subsequent
manuscript commit `128b2e705642396cd75ff90085ec20eb2a75766a`.

## Operational default environment configuration

Audit confirmed that both Record and the benchmark constructed rules with no
calibration, while the old rules required calibrated corroboration. Their
all-Uncertain result was a functional gap. `RuleBasedEnvironmentClassifier`
now installs the existing causal temporal rule by default. This propagates
through `EnvironmentClassifier` and `WorkoutEnvironmentController.start` in
the real Record initialization, without provider overrides. Explicit optional
device profiles retain their existing distinct feature definitions.

Source: [IODetector](https://doi.org/10.1145/2426656.2426668),
[SUNS §§3.4.4–3.4.6](https://doi.org/10.3390/rs14205263), and
[ADVIO original sensor specification](https://github.com/AaltoVision/ADVIO#iphone).
The adaptation uses the sample variance of ten consecutive 1-Hz means of
magnetic magnitude, in µT², with actual reported horizontal GPS accuracy or
known fix age. It does not transplant SUNS' dimensionally ambiguous magnetic
constant, require Android GNSS APIs on iOS, or interpret weak GPS alone as Indoor.
Daylight above the published 2000 lux bound still requires independent
magnetic/GPS corroboration. Missing or conflicting evidence remains Uncertain.

`calibrate_temporal_default.py` reuses all eight existing ADVIO ZIPs, verifies
their publisher MD5, records SHA-256, and recovers real per-fix times. It never
creates timestamps for CIOD or treats magnetic magnitude as variance. HAR-PMD
lacks GNSS quality; neither source supplies the joint fit. SHL remains for
compatible evaluation. No additional datasets were screened or acquired.

The existing temporal protocol's five FIT quantiles and venue-disjoint split
are retained: mall/office/outdoor FIT, metro/urban-outdoor validation. There
are 15 distinct joint candidates after duplicate quantiles. A deliberate
adaptation selects using **FIT** Macro F1, with Uncertain counted as a miss;
validation is reported once, not used to tune these defaults. The earlier
protocol proposed selection on validation. This change reduces reuse of
validation labels and does not create an independent holdout.

Default V = **5.586760182306787 µT²**, G = **10 m**. Full measurements and
membership: [development receipt](adaptive_temporal_default_development_20261205.json).
FIT: 912 epochs, Macro F1 0.820509, accuracy 0.676535, Uncertain 0.323465.
Venue validation: 707 epochs, Macro F1 0.572957, accuracy 0.367751,
Uncertain 0.561528. Validation confusion (Indoor/Outdoor rows;
Indoor/Outdoor/Uncertain columns): `[[88,0,27],[50,172,370]]`.
The 50 false Indoor decisions in urban outdoor routes are retained.

This is a practical development default, not a universal device calibration or
claimed reproduction of either paper. ADVIO uses one iPhone rig and
uncalibrated magnetic measurements. Other hardware, magnetic surroundings,
static intervals and Running need physical evaluation. Optional device
refinement remains possible; unavailable evidence remains explicit.

Verification: the new default classifier and Record-controller tests first
failed with all-Uncertain behavior. They then passed with the installed
configuration. Existing explicit device-profile behavior is preserved.
The formula/fix-age Python verification checks an independently calculated
1000/9 µT² variance, stale/future fix handling and abstention in confusion/F1.

## Current completion boundary — 2026-12-06

Unified source arbitration, Running fallback, recovery/startup regressions,
co-timed credit diagnostics, integrated Record verification, identifiable builds
and the full paired frozen benchmark are complete within their software/host
scopes. Runtime9c7800d2 and checkpoint74 each have914 source units/6398 module
attempts,1328 EVALUATED/5070 NOT_SUPPORTED and no failures/unavailable outputs.
[Current paired report](ADAPTIVE_CORRECTED_SYSTEM_BENCHMARK_20261206.md) retains
the Walking regression, missing joint-input abstentions and all unsupported
endpoints. Original interrupted logs remain partial evidence; they were not
relabelled as completed runs. Physical evaluation is NOT_TESTED; iOS signing
requires the owner account/profiles. [Current handoff](ADAPTIVE_TRACKING_HANDOFF_20261206.md).

## Unified runtime correction

`AdaptiveSourceArbiter` now owns Walking/Running source selection in Record's
GPS, native-step, environment and ticker paths. The obsolete
`fallbackSuggested` dependency and watchdog GPS handover have been removed.
GPS is primary when fresh and distance-usable. Indoor evidence uses the
existing first-fix quality gate (Walking18m/Running16m), whereas other states
use activity route admission (50m/42m); strong fixes remain usable indoors.
The existing five-second continuity guard is retained. Two new admitted
captures after support loss prevent label jitter from recycling old GPS.
These are documented engineering safeguards, not source-paper constants.
Cycling's GPS-only mode excludes native distance, environment and pedestrian
recovery hysteresis. A source change/pause/reset anchors new capture spans;
the exclusive ledger remains the only distance sum.

A valid Running coordinate with missing OS speed (`-1`) is not a usable
speed-distance observation. It can still update the map preview, but cannot
seize GPS distance authority from supported fallback. The recovery anchor
branch now applies quality/speed safety checks before authorization. The
independent RED regression for100m accuracy now passes. No Kalman/IIR/cycling
parameter was changed or gap chord restored.

Walking and Running share `NativeStepDistanceAuthority`. Actual iOS captured
metres replace any step-derived estimate for that interval. Android does not
invent a native metre channel. Otherwise supported native counts use one
selected step length. Counter resets, stale/duplicate/future captures, lane
boundaries and pause/resume cannot create overlapping or retroactive credit.
Activity-time evidence remains independent of whether a distance scale exists.

Running reuses `ResearchRunningStepLength.estimateMeters`, already present in
Aetron: `L=H*(0.3210564550962659*f+0.7252540911327735)-1.680950042382748`, H metres,
f=observed native cadence/60. Supported height162.7–187.2cm/cadence143–223spm;
no guessed cadence, speed input or universal missing-height coefficient.
This is an Aetron fit of the Renaudin equation form on the existing Fukuchi
RBDS Running data, not the original Renaudin Walking implementation/parameters.
The existing [WP11 development receipt](wp11_results_20261201.json) contains
84trials/28people LOSO: MAE17.7979cm, RMSE20.9354cm, MAPE15.2855%. Its reference
is treadmill speed/force cadence, sharing cadence with the predictor;27male,
1female and steady laboratory trials limit transfer. All84 retained force
files match original metadata MD5. No new fitting, acquisition or algorithm
screening occurred. Native Android capture timestamps support observed count
cadence; phone-native distance accuracy remains physical evaluation work.
Optional Android personal calibration takes priority only on that platform
and matching profile. It cannot transfer to iOS. Missing supported inputs
retain explicit unavailable distance.

Workout IOD telemetry uses the selected rules; historical neural/HMM modes
are not invoked for active workout predictions. Real Record tests feed actual
sensor-channel epochs through acquisition/default classification and exercise
48second repeated transitions for Walking/Running, plus missing GNSS speed.
Finalization exports the same ledger total to the actual worker. Its narrowly
extended provenance contract accepts Running development estimates and rejects
wrong gait, invented source names or altered source totals. No backend deploy
or production write occurred.

Distance audit: [independent report](ADAPTIVE_DISTANCE_LOSS_AUDIT_20261205.md)
and [aggregate evidence](adaptive_distance_loss_audit_20261205.json). The Nantes
2.1321646359m gains are valid co-timed GPS interval closures, not duplicate
accounting. Caramaschi8_4 and3_8 losses are traced to missing/admitted spans and
filtering; source/reference alignment limits are retained, not filled in.

## Startup and clock-boundary follow-up

GPS startup errors now report acquisition failure without assigning Indoor or
authorizing fallback. Record immediately asks the same source arbiter, which
keeps distance unavailable until an actual supported native/GPS observation.
The real step-only startup replay asserts Uncertain (`detecting`) and unavailable
before native evidence arrives. Source labels say Pedometer/No distance rather
than presenting the fallback lane as an Indoor environment classification.
The environment badge remains independent; layout and design tokens are unchanged.

Record expires previous GPS support before processing a new capture. A recovery
between the five-second deadline and the next periodic clock tick therefore
requires the same two new captures as any other recovery. The independent RED
case at500,1500,6600,7600,8600ms formerly credited9m; the corrected actual Record
credits6m, reanchors after the outage, and preserves6m through finalization and
the deterministic worker. The generated bridge rejects late GPS before clock or
environment updates, so a late1500ms capture after2000ms cannot poison ownership.

Final Software Verification: standard Flutter1122pass/6existing declared skips,
analyzer0issues, actual Record29pass, Deno187pass, adaptive Python33pass and
benchmark Python106pass. The additional broad historical external-data attempt
had27missing-fixture failures and is explicitly not claimed as passing. Exact
commands, log identities and limitations are retained in
[the verification receipt](adaptive_correction_final_software_20261205.json).

Independent follow-up: [runtime/startup APPROVE](ADAPTIVE_STARTUP_FOLLOWUP_INDEPENDENT_REVIEW_20261205.md)
and [benchmark tooling APPROVE](ADAPTIVE_BENCHMARK_INDEPENDENT_REVIEW_20261205.md).
The reviewer independently ran64 targeted Flutter and106 Python tests, exact
Record/host clock-boundary cases and archived baseline/reader custody checks.
These scopes exclude physical evaluation and subsequent frozen numerical results.
Current runtime9c7800d2 and tooling/freeze bf44895d are published on
`research/adaptive-tracking` and remote ancestry verified. The current Android
and unsigned iOS profile builds are [identified here](ADAPTIVE_CORRECTED_BUILD_RECEIPT_20261205.json).
