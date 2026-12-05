# Independent classifier-only review

Reviewer: independent_audit; no reviewed implementation was authored by this reviewer.
Base:128b2e70 (runtime unchanged from74b190e). Reviewed working-tree source hashes are recorded in `classifier_review_source_sha256.json`.

Scope: default activation in `environment_detector.dart`, corroboration correction in `temporal_environment_classifier.dart`, bounded ADVIO calibration script/JSON, the new default/controller tests and changed reason assertion. Whole Record source arbitration, System Benchmark adapter wiring, engine freeze, build/persistence and physical evaluation are outside this approval.

## Stage1 — specification, design and functionality

The default `RuleBasedEnvironmentClassifier()` now instantiates the existing temporal classifier using explicitly identified Aetron development thresholds, not claimed IODetector/SUNS constants. `EnvironmentClassifier` and `WorkoutEnvironmentController.start()` inherit the same default without provider overrides. Compatible common inputs are observed1Hz magnetic magnitude means and actual GPS uncertainty/fix age; Android-only light is optional. The implementation retains three states and requires joint corroboration. Missing/warming temporal evidence, contradictory GPS/magnetism, GPS absence before any known fix, duplicates, interrupted epochs and invalid quality retain Uncertain. Daylight now needs independent GPS/magnetic corroboration and conflicting temporal magnetism abstains. Cycling runtime isolation remains an integration responsibility outside this diff.

The feature is sample variance of ten contiguous1Hz magnitude means inµT², different from either raw10s variance or mean1s variance. The calibration extractor closes each actual magnetic epoch before using a CoreLocation fix and retains original fix age. It resets at missing seconds. The source uses the shared clock and units documented by the [ADVIO authors](https://github.com/AaltoVision/ADVIO#iphone). No native channels, synthetic timestamps or doorway truth are added.

The bounded search uses only FIT observed feature quantiles (15joint candidates after duplicate quantiles collapse), selects FIT MacroF1, counts Uncertain as a miss, and validates by venue: metro/urbanoutdoor are separate from mall/office/outdoor FIT. All sources remain exposed development. Only ADVIO supplies jointly compatible physical epochs/GPS quality for this fit; missing CIOD/HAR channels are not invented. Validation retains50urban-outdoor falseIndoor epochs,370outdoor abstentions and707total offered rows. No universal transfer/accuracy claim is supported.

Independent regeneration from authenticated existing raw ZIPs exactly reproduces the candidate JSON (full JSON equality), selectedV5.586760182306787µT²/G10m, FIT912rows and validation707rows. Independent actual-Dart replay agrees with the Python joint-rule prediction on all1619epochs, with zero mismatches. This checks both label logic and the threshold boundary in the real Dart arithmetic.

## Stage2 — quality and tests

No new dependencies, platform-specific APIs, alternate classifier family or duplicate window implementation were introduced into live source. The extra constructor option preserves existing explicit device-profile behavior. Public classes remain small and the source provenance is explicit. The narrow diff adds no authentication, storage, network requests, raw logging or other security-sensitive surface.

Tests rerun independently in `/private/tmp/aetron-distance-audit-20261205` after copying only the reviewed files:

```sh
flutter test --no-pub --concurrency=1 --reporter expanded test/adaptive_default_environment_test.dart test/adaptive_temporal_environment_test.dart test/tracking_logic_test.dart
python3 -m unittest discover -s tooling/verification/adaptive_tracking -p 'test_calibrate_temporal_default.py' -v
python3 tooling/verification/adaptive_tracking/calibrate_temporal_default.py --data-root /Users/baobungbu/Aetron/tooling/data --output /private/tmp/aetron-correction-audit/independent_temporal_calibration.json
flutter test --no-pub --concurrency=1 --reporter expanded test/independent_temporal_dataset_parity_test.dart
```

Results: Flutter28passed; Python2passed; raw calibration completed and matched exactly; additional1619-epoch parity test1passed/zero mismatches. Dependency initialization used `flutter pub get --offline`. Test inputs and raw dataset sensor observations stay outside this report directory. `independent_temporal_parity.json` contains only aggregate counts.

## Findings and disposition

**[SHOULD FIX — documentation publication follow-up, root agent]** `docs/research/ADAPTIVE_TEMPORAL_CLASSIFIER.md:3,17,23` still says calibration has not run, no reusable profile is installed, and selection maximizes validation MacroF1. Current code/script selects FIT MacroF1 and installs a default. Update the active protocol/status and explicitly identify the owner-authorized change to FIT-only selection plus ADVIO-only compatible development calibration. Preserve historical rejected/exposed evidence. This is required for an accurate published checkpoint, but no source-code defect was found in the reviewed classifier diff.

**[NIT — follow-up]** `environment_detector.dart:354` retains a pre-default comment stating the optional multi-cue rules require independent device/site calibration; clarify that this describes optional older device profiles and that the new cross-platform default is an exposed ADVIO development fit requiring transfer evaluation.

## Verdict

**APPROVE — classifier implementation and its bounded development evidence only.** No implementation blockers. The documentation follow-up belongs in the coherent checkpoint before publication. This is not approval of the complete corrective task or independent whole-application validity. Real Record integration/source switching, remaining benchmark adapters, iOS/Android transfer, background sensor timing and physical transition accuracy still need their separately scoped evidence.

Publication disposition: the protocol/status documentation follow-up was addressed in ADAPTIVE_TEMPORAL_CLASSIFIER.md and ADAPTIVE_TRACKING_CORRECTION_20261205.md.
