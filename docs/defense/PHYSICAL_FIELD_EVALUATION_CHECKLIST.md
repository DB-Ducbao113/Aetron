# Remaining Physical Field Evaluation checklist

Status: **NOT_TESTED** on Android and iOS. This checklist implements the existing [field protocol](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/ADAPTIVE_FIELD_EVALUATION.md), [requirement matrix](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/FUNCTIONAL_REQUIREMENT_AND_PERFORMANCE_COVERAGE.md) and [pending manuscript register](../thesis/THESIS_PENDING_RESULTS_REGISTER.md). It supplies no fabricated measurement or acceptance verdict.

## Prepare and freeze

- [ ] Record owner/operator, actual phone model/OS, placement, activity, permissions and native channel availability; distinguish missing sensors from measured zero.
- [ ] Confirm the selected runtime, source fingerprint, configuration, production-location/mock-disabled definitions and installed binary hashes. Prepared [build receipts](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/QUALITY_AWARE_FIELD_BUILD_RECEIPT_20261206.json) are not installation evidence.
- [ ] Resolve iOS account/provisioning profiles for the app and Live Activity extension, sign and verify the installed build. Historical unsigned builds do not satisfy this.
- [ ] Retain Android/iOS configuration and any optional person/device/placement/gait-bound calibration identity. No personal Running profile or missing scale is silently assumed.
- [ ] Keep optional calibration/pilot sessions separate from final summative sessions. If results cause tuning, mark them formative, issue a new freeze and collect new final sessions.
- [ ] Prepare independently measured wheel distances, manual/video footfalls and timed physical environment crossings; synchronize reference and application capture clocks and document uncertainty.
- [ ] Store participant consent and private traces outside public Git; publish only permitted de-identified receipts, aggregates and hashes. Preserve raw/reference custody in the authorized private location.

## Execute all eight unverified requirements on both devices

| Requirement | Required observation | Status |
|---|---|---|
| FR-25 | Actual Walking/Running/Cycling outdoor distance against independent wheel truth, with quality/gap/rejection coverage | NOT_TESTED |
| FR-26 | Actual native counts vs manual/video footfalls, iOS metre availability and supported pedestrian fallback distance | NOT_TESTED |
| FR-27 | Independent Indoor/Outdoor labels; include Uncertain, class confusion, output and decision coverage | NOT_TESTED |
| FR-28 | Independently timed real crossings, fallback/recovery events, misses/repeats and latency; distinguish source change from scene change | NOT_TESTED |
| FR-29 | Complete mixed-route wheel distance and source continuity; identify unsupported spans and preserve exclusive ownership | NOT_TESTED |
| FR-30 | Actual stationary/shake false GPS distance and native steps; retain false positives | NOT_TESTED |
| FR-31 | Background, permissions, screen lock, start/pause/resume/stop and lifecycle continuity on Android/iOS | NOT_TESTED |
| FR-32 | Actual offline/reconnect, final local persistence, remote synchronization, worker completion and History readback | NOT_TESTED |

Retain the protocol's inherited F01–F14 representative scenarios at their original scope: stationary, shake, slow/normal/change-speed walking, walk–stop–resume, shake-then-walk, known-distance Running/Cycling, indoor/outdoor transition, weak GNSS if available, background, offline/reconnect and continuous Cycling. These functional scenarios do not replace independently measured scientific references or reduce the32-requirement denominator.

## Analyze and update evidence

- [ ] Use the existing observed-field importer with actual saved application/video emissions and independent matched references; never substitute replay predictions for phone output.
- [ ] Validate IDs, device/build/configuration, capture/reference time alignment, ownership intervals, hashes and custody before scoring.
- [ ] Report signed/absolute error, MAE/RMSE/MAPE where defined, error tails and quality strata, evaluated/eligible coverage, abstention and unavailable time; keep absent references NOT_SUPPORTED.
- [ ] Report executed physical observations separately from software verification. Do not turn unperformed requirements into VERIFIED or call75% verification accuracy.
- [ ] Preserve every failure, excluded/unsupported endpoint and reason. No universal accuracy target is invented retrospectively; current undeclared targets remain NOT_DECLARED unless a justified prospective protocol revision is approved.
- [ ] Update the sole manuscript, claim/pending registers and defense material together. Keep thesis/defense authoring on `report/thesis`; use `research/final-refinement` as the research reference. Evaluated evidence remains pinned to frozen runtime `3cbc3333` and publication `6995939e`. No main merge or production deployment.

Until these observations exist, physical efficacy, native-phone fallback accuracy, real transition latency, background continuity and live synchronization remain unresolved. Production release gates are separate and remain open.
