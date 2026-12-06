# Quality-Aware AETRON System Benchmark

Thesis: **A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**.
Authority: owner's 6 December 2026 refinement brief, including §21. DSRM + FEDS
continues; this is a reorganization and formative continuation of the existing
System Benchmark, not a new benchmark or independent validation campaign.

## Predeclared protocol (before candidate replay)

Development Baseline is runtime `9c7800d2e77475b801787752f089a97a8a2af6f7`,
sealed run `run-20261205T170834Z-2e356730a37e`, preserved byte for byte. The
full-scope 914-view / 6,398-attempt report remains historical evidence. Report
functional endpoints below, without unrelated Cartesian-product denominators.

| Group | Endpoints and applicability |
|---|---|
| B01 GPS Tracking | Distance for moving GPS recordings; Running requires actual GNSS speed; missing independent distance means Q4 accuracy, with B06 input diagnostics retained |
| B02 Native Pedometer Fallback | Hardware/reference-device counts on Oxford; observed native capture on counter recordings; fallback metres only with independent matched fallback reference |
| B03 Environment Classification | All originally labeled environment recordings; incomplete features retain abstention/error scores as Q3 missingness evidence |
| B04 Adaptive Source Switching | GPS/native recordings and labeled transition scenarios; independent timed source truth required for transition accuracy/latency |
| B05 Integrated Workout Tracking | Mixed-route source/distance continuity (Nantes); independent mixed-route distance and supported scale required for accuracy/ablation comparisons |
| B06 System Reliability | All source recordings for execution/input diagnostics; stationary source windows; actual software tests for lifecycle, ownership, Record/Isar/worker |

Quality is endpoint-specific, computed only from source observations and
references. Q4 takes precedence for accuracy with absent/incompatible reference;
Q3 means a required measurement channel is absent; Q2 means it exists but is
degraded; otherwise Q1. A timestamped output is not an independent reference.
Diagnostic endpoints need no accuracy reference and have their own category.

Operational quality criteria (engineering descriptions, **not scientific accuracy
targets**): GPS median interval >2 s, any gap >5 s, nonpositive/nonmonotonic time,
partially missing/invalid coordinates, accuracy or required Running speed, or
accuracy exceeding the inherited route limit (Walking/Cycling 50 m, Running
42 m) imply Q2. Entirely absent required fields imply Q3. Report all counts,
maximum/median interval, gap frequency, accuracy distribution, native capture
availability and environmental feature availability. A strong RTK reference
does not improve the phone's category. Whole-recording wheel truth lacks a
timestamped trajectory; expose GPS/native span disagreement and do not infer
wheel distance for a smaller supported interval. No candidate error is an input
to quality assignment. Registry hash, roster and categories stay fixed across
configurations; no unfavorable recording is removed.

Environment Q1/Q2 requires real magnetic epochs plus GPS quality/freshness
evidence; ordinal CIOD timestamps cannot establish temporal variance. Magnitude
is never substituted for variance. Missing features are Q3 and abstentions stay
visible. Oxford count accuracy uses a reference device only; absent original
native capture time is Q3 for native capture continuity, not fabricated timing.

## Metrics, coverage and objectives

For distance report signed error, MAE, RMSE, MAPE (positive references only),
bias, min/median/p90/max APE and inclusive 5/10/15/20% APE band counts. Show
recording-view results and physical-group means separately, plus equal-dataset
historical summaries. Correlated RTK tiers are not independent trials.

For environment report confusion including Uncertain, accuracy with abstentions
as misses, macro F1, class precision/recall, decision coverage, conditional
accuracy **together with coverage**, and observation coverage. Undefined precision
or conditional accuracy stays null. Retain source/activity/quality strata.

Evaluation coverage = evaluated eligible / applicable units; target attainment =
meeting a declared justified objective / evaluated eligible; output coverage =
valid outputs / eligible opportunities. GPS admission is separately labeled and
is not distance-time coverage. Functional verification counts named applicable
requirements with actual checks, separately from empirical accuracy.

No universal MAPE target or weighted score is declared. APE bands are descriptive.
Paper targets require matched membership, metric, input/reference scope and
preprocessing; otherwise only contextual comparison is allowed. Accuracy target
attainment is NOT_DECLARED where no supported threshold exists; never count it
as a pass. Q4/NOT_SUPPORTED and unperformed/NOT_TESTED are never successes.
Software hard invariants: no negative/nonfinite cumulative distance, reused or
overlapping credited interval, unauthorized source, Cycling fallback, or canonical
inconsistency. Execution without failure is not measurement accuracy.

## Bounded formative candidates and stopping policy

1. D1: verify first GPS seed uses the same hard-speed safety admission as recovery
   and steady tracking. Fix only if a regression demonstrates the bypass.
2. H1: for Walking, allow a >120-degree short reversal only if its displacement
   exceeds twice current reported horizontal accuracy. This is an uncertainty
   heuristic, not a confidence guarantee. Keep all other admission/filter/gap rules.
3. H2: for Walking, remove direction-only rejection while retaining accuracy,
   speed, sparse-input and gap rules. Cycling and Running stay isolated.

At most two heading candidates, no broad search. Compare actual runtime on the
same exposed Caramaschi/TU Wien inputs and Hervanta stationary checks. Partition
by country (Caramaschi UK development-fit / SE development-validation, because
simultaneous wheel walks may cross participants) or physical route (TU Wien);
SHA-256(route) modulo 3 reserves value 0 for development-validation, others for development-fit. Every
device/tier/session view of a group stays together. These are already exposed
development partitions, never independent generalization evidence.

Rank fit distance MAE within each dataset, use validation as a nonregression
guard, inspect MAPE/bias/error tails and Q1/Q2 separately. Require unchanged
eligibility, no loss of valid outputs/admitted observations, no increased
stationary false distance, and all software invariants. Prefer H1 if both are
acceptable; retain baseline behavior if neither has justified evidence. Material
tradeoffs require explicit documentation; don't choose by aggregate MAPE alone.
Published Kalman Q/R and Running coefficients remain unchanged absent new
compatible evidence. Existing environment/stride development results and their
negative transfer are reused; absent independent Running/fallback references
prevent new accuracy fitting. Stop after these candidates and the compatibility
audit; insufficient evidence is an explicit reason to retain configuration.

§21 supersedes absolute family locks: replacement is reconsidered only after
defects, integration, parameters and compatibility have been examined and bounded
refinement exhausted, with evidence of an intrinsic requirement failure. Report
that case for the affected component and obtain owner approval before replacing
it. Poor scores on incomplete data alone do not establish intrinsic failure.

## Execution and publication

Use `python3 -m system_benchmark.quality_aware` with the existing adapters and
sealed runs. Source summaries contain no coordinates, personal traces or raw
restricted records. Check source manifest/checksum admission through the existing
runner, seal registry/report hashes, preserve all failures and unsupported cells,
then freeze selected runtime/parameters before the final same-runner replay.
Physical Android/iOS trials remain the primary naturalistic summative evaluation;
no synthetic or host observation substitutes for them. No production deployment.
