# Iterative Refinement and Parameter Calibration Log

Thesis: **A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**.
Authorization: owner refinement brief §§1–20 plus governing §21 conditional
reselection. This task continues the existing DSRM/FEDS research; the supplied
requirements and current architecture substitute for new product/design gates.
No UI, backend contract or production deployment is requested.

## Starting audit

Fetched origin; main workspace `ekf` was exactly synchronized at `4fd43ad6`.
Unrelated backend/tool edits, agent worktrees and thesis images were preserved.
The existing adaptive worktree had uncommitted research edits and was not reused.
An isolated branch/worktree started at latest remote adaptive `9fc7f3ec`.
Verified ancestry of corrected runtime `9c7800d2` and evidence `3e3e9d46`.
Publication target is explicitly `research/adaptive-tracking`, preserving `ekf`
and `main` under the owner's latest instruction.

Read the master plan/status and all eleven authoritative artifacts listed in
§2. Original family choices, causal runtime, ledgers and sealed archives remain
the starting point. Existing ~26 GiB store and adapters are reused; no broad
download or missing sensor fabrication is authorized.

## Requirement inventory and execution slices

| Owner sections | Binding requirement | Artifact / executable slice |
|---|---|---|
| 1, 4, 15 | Practical unified mobile application, shared fallback, Cycling isolation | Existing architecture; actual Record regression; final thesis addendum |
| 2, 10 | Preserve corrected runtime/results and establish baseline first | Sealed archive, quality registry and Development Baseline report |
| 3, 6, 21 | Scientific methods/provenance; conditional replacement only after evidence and owner approval | Reference Performance Matrix; bounded log; final registry |
| 5 | DSRM/FEDS; distinguish formative/software/frozen/physical | Quality protocol and final interpretation |
| 7 | One benchmark with B01–B06 | Companion `quality_aware.py` over existing runner |
| 8, 9 | Input-only endpoint quality, actual channel/reference inspection | Fixed recording registry with source summaries and reasons |
| 11, 12, 13 | Authorized bounded refinement, measured rationale and acceptance/rejection | D1, H1, H2 predeclared before candidate scores |
| 14 | Applicability, sufficient reference, execution, output, target/coverage counts | Machine reports and functional coverage matrix |
| 16 | Numerical/integration/reliability regression and independent review | Software Verification report with raw log hashes |
| 17 | Selected configuration freeze; complete same-runner final benchmark | Freeze plus final report/archives; negative results retained |
| 18 | Android/iOS preparation, wheel/manual/boundary references, no invented measurements | Build receipts and Physical Field Evaluation protocol |
| 19, 20 | Eleven actual deliverables, implementation, incremental verified publication | Linked artifacts/status and per-checkpoint publication receipts |

All 21 owner sections mapped; no new algorithm campaign, mandatory calibration,
paper reproduction stage, production action or universal empirical target.

## Verification before runtime changes

- Existing benchmark Python suite: **106 passed**, 6.699 s.
- Existing recovery/Running IIR/Walking numerical tests: **11 passed**.
- New quality logic RED: missing `quality_aware` import, as expected before implementation.
- New quality logic GREEN: **6 passed** (input-only classification, missingness,
  strong reference vs missing speed, band denominator, conditional coverage,
  correlated grouping).
- Logs retained under `/private/tmp/aetron-quality-evidence-20261206/`; final
  verification receipt will publish hashes/counts, not restricted raw data.

## Predeclared candidate rationale

D1 investigates hard-speed admission at initial seeding. H1/H2 investigate the
existing >120-degree/<20 m direction-only Walking rejection, identified by the
prior independent distance-loss audit. Neither restores a gap chord or changes
Kalman/IIR families. Scientific/engineering rationale, grouping and stopping rule
are in the committed Quality-Aware protocol. Country-blocked Caramaschi grouping
is conservative because simultaneous shared-wheel recordings can cross people;
TU Wien device/reference views stay within routes. All data remains exposed.

Existing Kalman uncertainty-scale candidates 0.5/1/2 and environment/Running
development results are retained as prior formative evidence, including negative
transfer. We do not refit Running against GPS pseudo-truth or claim additional
features compensate for poor distance accuracy.

Independent first reporting review requested changes: preserve within-group absolute/squared error, engine-failure statuses, missing reference opportunities and native capture integrity. Corrections added with regression tests (10 passed); unmatched outputs have an explicit missing column, not fabricated Uncertain decisions. Step metrics have explicit count units; sealed-run loading verifies original artifact hashes. Registry generation was restarted after these source-only corrections; no candidate was evaluated or quality category selected from its error.

## Published Development Baseline checkpoint

The fixed registry includes914 original views; all12 original source groups passed checksum/schema/roster admission. The116-test benchmark suite passes. Reorganized Caramaschi GPS Q1:99 views, MAPE7.1671806297%; Q2:99 views, MAPE34.5159999234%; Q3:5 views without a usable GPS endpoint. No runtime source differs from9c7800d2. Independent arithmetic reconciled every distance/step/stationary stratum, APE bands, environment confusion and output coverage to the sealed source. Exact source/protocol hashes match the machine report. Baseline report is complete before runtime candidate evaluation.


## Field analysis tooling checkpoint

The existing evaluator's historical5% targets are now opt-out through explicit
`--descriptive` (35tests pass; independent review APPROVE). Historical behavior
and integrity calculations are retained. A separate `observed_field` bridge
scores supplied saved app/video emissions against the strict existing field-v1
reference importer, with optional independent exact-time labels. It never runs
a host engine or invents physical outputs. Independent review exposed partial
terminal evidence, conflicting totals and Cycling applicability; corresponding
regressions now verify strict whole-recording custody and GPS-only Cycling.
No physical measurement was supplied or generated.


## Completed D1/H1/H2 formative study

Measured weakness: short direction reversals were rejected before the selected
Kalman filter; an invalid high-speed first fix bypassed the inherited safety
check. Independent inspection traced the latter through UI startup locks and
stateful preprocessing, not only the domain bridge.

D1 is an implementation correction: move the existing80m/s hard-speed guard
before seeding, admit UI locks through the same tracker, and do not mutate the
stateful preprocessor from hard-rejected speed/accuracy observations. No speed
threshold was fitted. Initial domain RED had three expected failures (two seed
bypasses plus precise reversal); actual Record startup RED had two failures.
The focused domain suite now passes4tests and Record32tests. A first build
attempt omitted a required null anchor parameter and was corrected. An initial
Record turn assertion incorrectly assumed unbatched UI route snapshots; review
strengthened the route to expose the bearing gate. The identical five-point
fixture fails on preserved9c7800d2 and passes current Record with real-location/
mock flagsfalse. These are software fixtures, not physical accuracy trials.

| Candidate | Development result | Decision |
|---|---|---|
| D1 safety correction, old heading rule | All216 source scores unchanged; startup/state poisoning fixed in software | ACCEPT implementation defect correction |
| H1 Walking reversal only when displacement>2×current reported accuracy | OnlyCaramaschi2_1 changes:2additional admissions,18.8199455902m additional owned distance; absoluteerror37.9524076753→19.1324620851m. CarMAE87.1967384517→87.1016882214m, MAPE20.8415902766→20.8244331953%. Validation/Q1/TU/stationary unchanged | ACCEPT narrow engineering refinement |
| H2 no Walking bearing rejection | LowerCaraggregate but CarvalidationQ1MAE+4.0941732446m; TUvalidationMAE+4.7756052271m; stationaryvalidationfalsemetres+1.0876336443m | REJECT predeclared nonregression guards |

The [complete experiment](bounded_admission_refinement_20261206.json) retains all
three216-source/648-module outputs and exact source patches/hashes. Registry,
quality, country/route partitions and eligibility are identical. D1/H1/H2 are
explicit unfrozen formative variants; their source parent is07c971f4. The driver
uses the established actual Dart domain bridge and excludes Record's streaming
preprocessor. Actual Record tests independently establish the narrow corrected
behavior; no whole-app dataset equivalence is claimed. Candidate summaries are
view-level; final frozen reporting also retains correlated physical-group means.
No error-based quality classification or removal occurred.

Independent candidate_review reconciled all keys, statuses, sourcepatches and
arithmetic, and APPROVED D1+H1 at scoped formative level. H1 checks55,440 credited
intervals with zero confirmed duplicates/decreases/unverified gains within that
scope;7source recordings lack duplicate-credit evidence. Do not generalize this
to complete ownership accuracy. No candidate loses valid output/admissions.

## Bounded stopping and unchanged components

Stop after the two predeclared heading candidates. H1's public accuracy gain is
small and confined to one exposed recording; it is not a broad performance
improvement. Remaining degraded-GPS undercounts/outages are retained. Published
WalkingQ/R and causal sampling stay unchanged: earlier0.5/1/2 uncertainty-scale
experiments already retained1.0 owing to coverage-equal regressions. Running
IIR numerical/irregular-sample tests pass, but independent speed/distance truth
is absent, so no accuracy tuning is justified. Cycling processing and GPS-only
isolation remain unchanged and are included in final replay.

Environment reuse: the existing15-candidate joint temporal threshold search used
912FIT/707venue-validation epochs, selected on FIT MacroF1 with Uncertain as a
miss, and retained validationMacroF1.572957/Uncertain.561528 including50Outdoor→
Indoor errors. The operational default remains unchanged. CIOD/HAR missing joint
features cannot be repaired by thresholds; more score-driven tuning on exposed
validation without new corroborating cues is not justified. ADVIO/SHL false
Indoor outcomes and coverage limits are preserved for physical assessment.
Native model coefficients remain the existing published Walking/Aetron-fitted
Running values; absent independent native/fallback metre truth blocks new fits.
Shared native/source/ledger infrastructure and canonical invariants are tested.

Under governing§21, these limitations do not establish intrinsic family failure:
GPS missingness, cohort mismatch and absent physical/native references still
explain much of the unresolved scope. No algorithm replacement is scientifically
justified or requested. Any future component-specific replacement still needs
owner approval after a documented requirement/failure case; unaffected methods
must not be reopened.


## Device build preparation checkpoint

Android profile APK and unsigned iOS profile compiled from frozen3cbc3333 with
real-location/mockfalse. Build definitions, all363source hashes and artifact
hashes are recorded in QUALITY_AWARE_FIELD_BUILD_RECEIPT_20261206.json. Immutable
local copies are preserved under /private/tmp/aetron-quality-field-builds-20261206.
A signed build failed for missing app/LiveActivity provisioning profiles; the
Xcode automatic-provisioning retry failed65 with no account/authentication and
missing profiles. One local signing identity/connected iPhone is insufficient.
No installation, physical measurement, production deployment or production-data
change was performed. Android physical device is not connected. Primary field
assessment remains NOT_TESTED; owner account/profiles and independent references
are required for execution, not for completing host benchmark/software work.


## Final frozen System Benchmark completion

Run `run-20261206T042735Z-3dfdd67f55f2` completed all914original views with
1,328EVALUATED/5,070NOT_SUPPORTED and0failures. Scorer, methodology, inputmanifest,
registry and6,398keys exactly match Development Baseline. All648H1formative
scope rows reproduce exactly. Walking equal-datasetMAPE11.5311272772→
11.5225487366%; other supported aggregates unchanged. Independent candidate_review
reconciled all43qualitystrata, seals,363source hashes and comparison arithmetic,
and passed122benchmark tests. Full58,393credited-interval checks have0confirmed
duplicates/decreases/unverified gains;684recordings lack confirmed-duplication
evidence. No physical correctness is inferred.

A late reporting-scope audit clarified legacy native_capture valid_output_n:
199rows are input timestamp diagnostics, not native-authority measurements.
Quality/categories/counts/sealed originals are unchanged; a machine-readable
scope companion applies NOT_SUPPORTED measurement coverage to both columns.
Both configurations export222eligible GPS terminal totals,220with credited
interval source evidence. Their distinction is explicit; no zero-output errors
are removed. The final report preserves all unsupported endpoints and negative
results. Initial `python -m system_benchmark.cli` did not invoke main and emitted
an empty log; it was not counted as execution. The actual repository entrypoint
ran the complete benchmark successfully.
