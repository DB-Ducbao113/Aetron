> **Current quality-aware field preparation, 6 December 2026:** frozen runtime `3cbc33331e02c2c84625c2c75f2353250857e62f`, fingerprint `13d420957df637a8f51167e560721b11d42b9a81174d942309f5a1023b98241b`. Android profile and unsigned iOS profile compiled with real-location/mock=false. [Current receipt](QUALITY_AWARE_FIELD_BUILD_RECEIPT_20261206.json) identifies preserved artifacts. Signed iOS build is blocked by missing app/extension provisioning profiles; no installation or physical measurement was performed. Earlier build receipts below remain historical. Physical Field Evaluation is NOT_TESTED.

> **Current corrected build:** runtime `9c7800d2e77475b801787752f089a97a8a2af6f7`,
> source fingerprint `6ea955c114024ef9bb8ad93e0b70bad212eea645ffd4a0fb37e44442ff1e76a6`.
> Android profile APK and unsigned iOS profile both compiled successfully with
> real-location/mock-playback flags false. [Current artifact receipt](ADAPTIVE_CORRECTED_BUILD_RECEIPT_20261205.json)
> verifies363 source files and embedded iOS identity. Earlier receipts keep their
> own historical pins. iOS installation still needs the owner's Xcode account
> and app/extension provisioning. No device installation or physical measurement
> is claimed; Field Evaluation remains **NOT_TESTED**.

> **Current correction:** evaluate the Unified Workout Engine and repeated GPS/native-fallback transitions using the current corrected identifiable build. Historical build hashes below remain historical. The default temporal rules and Running development estimate need device-transfer assessment; optional personal calibration is not a prerequisite for normal tracking. Every physical result remains NOT_TESTED.

# Adaptive tracking — field collection sheet

The corrected frozen engine has [verified Android/iOS build artifacts and host checks](FINAL_FIELD_BUILD_PREPARATION_20261205.md). The [historical native-calibration build receipt](FINAL_FIELD_BUILD_RECEIPT_NATIVE_20261205.json) retains runtime `f89db54f`; the current corrected receipt is linked above; iOS still requires signing before installation. Physical measurements remain NOT_TESTED.

**Prepared, not measured.** This is the primary assessment of the completed application under [the final DSRM/FEDS record](AETRON_FINAL_RESEARCH_REPORT.md#16-field-evaluation-methodology-and-results-where-available). Use Android and iOS devices after runtime, build, configuration and profiles are frozen. The exposed System Benchmark is supporting evidence. Android Walking uses measured height and the approved Pratama coefficient; it does not require a personal stride fit. Running normally uses supported native metres or the bounded height/native-cadence development estimate. Android personal calibration is an optional refinement; if used, collect calibration and development-validation sessions separately from final evaluation. Missing supported native/height/cadence inputs must explicitly report unavailable distance. Any field-driven tuning makes those sessions formative; refreeze and use new summative sessions.

## Collection

Use the existing [field protocol](app_validation/CLOSURE_PHYSICAL_FIELD_PROTOCOL_20261203.md)
for device/build custody and matched intervals, with the owner's new simplified
scope taking precedence over historical estimator or algorithm restrictions.
Distance reference: independently surveyed measuring-wheel path. Record wheel
model, pre/post checks over a known length, resolution, repeat measurements and
observed spread; display resolution is not measurement uncertainty. This follows
the reference-instrument approach of [Gilgen-Ammann et al. (2020)](https://mhealth.jmir.org/2020/6/e17118/),
without claiming their watch experiment was reproduced on an iPhone.

Count walking/running steps manually or from independently reviewed video for
the exact recorded interval. Mark indoor/outdoor entry boundaries physically
and record observer timestamps, direction, clock offset/uncertainty and stable
environment labels. Keep `uncertain` output visible. GPS quality is not the
environment ground truth. A second observer or synchronized video establishes
transition time independently of the application's classifier.

| Scenario | Reference / checks |
|---|---|
| Outdoor Walking, Running, Cycling | Wheel distance over each actual path; same start/end marks and recording interval |
| Indoor Walking, Running | Wheel-measured path, manual steps; record phone placement and native-distance availability |
| Walking and Running: Indoor → Outdoor; Outdoor → Indoor | Wheel distance and independently timed environment boundaries; retain partial coverage |
| Weak GPS outdoors | Observer confirms outdoor location; record naturally degraded reception, no fabricated indoor label |
| Stationary | Independently observed stationary interval; absolute false metres/steps, no percentage error against zero |
| Sensor interruption and source switching | Record interruption/return times; inspect missing intervals, reanchors and duplicate distance |
| Client/backend consistency | On every trial compare live → local completed → synced worker → History after offline/reconnect and pause/resume |

Cycling remains **outdoor-only** in the selected application scope. Pedometer movement cannot serve as Cycling distance. Record failed and
unattempted cases explicitly. Repeat trials where feasible; report individual
trials and device/placement conditions, without population generalization.

## Input and analysis

Copy [the empty template](../../tooling/verification/app_validation/adaptive_field_reference_template.json)
into private storage. All reference values and outputs are intentionally absent.
Fill actual wheel/time/manual-step observations, then use the existing evaluator's
`export_json` source for real recorded results from the new build. Set
`runtime_commit` to its full 40-character Git SHA after checking the private build
receipt. A caller-declared SHA is labelled unverified by the evaluator; it does not
replace build custody. Null means no build is yet declared. The historical
`p8_private_dir` extractor supports only its original frozen P8 build and is
rejected for a different or undeclared runtime. Keep raw GPS,
device exports and observer video private. Preserve build SHA, configuration,
trial/session IDs, acquisition metadata and hashes with each private result.

```sh
python3 tooling/verification/app_validation/app_validation_eval.py /private/tmp/adaptive-field-input.json --descriptive --output /private/tmp/adaptive-field-report.json
python3 -m unittest discover -s tooling/verification/app_validation -v
```

The evaluator already preserves unavailable values, matched step intervals,
single-trial APE versus multi-trial MAPE, MAE and signed bias. Use the existing
System Benchmark `shl_score.py` classification helpers only on their documented
epoch schema. Their 1 Hz boundary-response proxy is **not physical transition
latency**. Real classifier accuracy/F1 and physical latency require actual
observer labels and application emission timestamps; use the observed-application bridge below. Likewise, do not infer zero duplicate distance merely from equal totals.

Report distance/step errors separately by mode and condition, denominator and
missing-measurement coverage, stationary false distance, classification confusion
including abstentions, transition misses/latency, duplicate intervals and
client/worker disagreements. Compare frozen baseline/GPS-only/pedometer-only/
adaptive outputs only where the same measurements support each arm. Calories
remain a MET estimate; wheel/step measurements do not validate physiology.

The `field-v1` importer checks separately recorded reference/channel custody; `aetron-benchmark run --field` remains a host replay diagnostic. For physical conclusions use actual saved application metrics with `app_validation_eval.py`, and actual timestamped application emissions or synchronized screen video for classification/latency. Neither importer invents physical observations. All final Android/iOS trial outcomes remain `NOT_TESTED`.


## Quality-aware field analysis continuation — 6 December 2026

Use `--descriptive` on the existing application evaluator for this iteration.
It preserves error/coverage/custody calculations while removing the historical
universal 5% distance and controlled-step targets. No new universal threshold is
introduced; legacy invocations retain their historical behavior.

For actual classifier emissions and independently observed boundaries use:

```sh
PYTHONPATH=tooling/verification/integrated_benchmark python3 -m system_benchmark.observed_field --reference /private/tmp/field-reference.json --application /private/tmp/app-observed-output.json --labels /private/tmp/independent-scene-labels.json --report /private/tmp/observed-field-report.json
```

`--reference` is the existing strict field-v1 reference/capture file, with wheel,
manual/video steps and observed physical boundary times. `--application` is a
separate saved application export or synchronized screen-video transcription:
recording_id, session_id, full runtime_commit/source_fingerprint, origin
(`actual_saved_app_export` or `synchronized_screen_video`), evidence_id,
start_ms=0, end_ms=recording duration, and `output` containing actual distance_m,
step_count and chronological snapshots. Snapshot fields are timestamp_ms,
environment, active_source and any actually exported distance/credit spans.
Use null for genuinely absent values, never synthesize measurements. Whole-route
reference totals cannot be compared to partial exports. Actual snapshots at
recording start and termination are required, scalar/final snapshot totals must
agree, and any exported duration must match the independently referenced span.
Cycling requires a verified wholly Outdoor course; its pedestrian/classifier/
source-switch accuracy endpoints remain NOT_SUPPORTED. Walking/Running whole-
route distance describes the integrated workout, without inferring source-
specific accuracy.

The optional `--labels` file contains recording_id, observer_id, evidence_id,
independent_from_app=true, documented clock_alignment, and independently
annotated `labels: [{timestamp_ms, label}]`. Timestamp units are actual recorded
elapsed milliseconds, aligned with measured offset/uncertainty. Do not infer
physical labels from GPS strength or classifier output. Exact-timestamp matching
keeps missing outputs visible; report decision coverage with conditional accuracy.
No labels means classification accuracy is NOT_SUPPORTED. Doorway directions
alone can support directional latency, not source-switch correctness. Indoor does
not require fallback, and Outdoor does not require GPS when observations are bad.

The bridge **does not execute the tracking engine**. It scores supplied saved
application emissions using the established scorer. Identity and evidence claims
remain declared until reviewed against the private build, reference logs/video
and actual export hashes. Missing ownership spans remain unverified; equal totals
alone do not prove zero duplication. Template/schema tests are software evidence
only. All Android/iOS physical outcomes remain **NOT_TESTED**.
