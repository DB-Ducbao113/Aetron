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
python3 tooling/verification/app_validation/app_validation_eval.py /private/tmp/adaptive-field-input.json --output /private/tmp/adaptive-field-report.json
python3 -m unittest discover -s tooling/verification/app_validation -v
```

The evaluator already preserves unavailable values, matched step intervals,
single-trial APE versus multi-trial MAPE, MAE and signed bias. Use the existing
System Benchmark `shl_score.py` classification helpers only on their documented
epoch schema. Their 1 Hz boundary-response proxy is **not physical transition
latency**. Real classifier accuracy/F1 and physical latency require actual
observer labels and application emission timestamps; that input bridge remains
pending. Likewise, do not infer zero duplicate distance merely from equal totals.

Report distance/step errors separately by mode and condition, denominator and
missing-measurement coverage, stationary false distance, classification confusion
including abstentions, transition misses/latency, duplicate intervals and
client/worker disagreements. Compare frozen baseline/GPS-only/pedometer-only/
adaptive outputs only where the same measurements support each arm. Calories
remain a MET estimate; wheel/step measurements do not validate physiology.

The `field-v1` importer checks separately recorded reference/channel custody; `aetron-benchmark run --field` remains a host replay diagnostic. For physical conclusions use actual saved application metrics with `app_validation_eval.py`, and actual timestamped application emissions or synchronized screen video for classification/latency. Neither importer invents physical observations. All final Android/iOS trial outcomes remain `NOT_TESTED`.
