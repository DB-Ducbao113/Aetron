# Software Verification — Quality-Aware continuation

**A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**.
Selected runtime `3cbc33331e02c2c84625c2c75f2353250857e62f`, source fingerprint
`13d420957df637a8f51167e560721b11d42b9a81174d942309f5a1023b98241b`.
The [machine receipt](quality_aware_refinement_verification_20261206.json)
records actual results, log digests and retained failures. Suites overlap and
are not summed into an inflated verification count.

| Check actually executed | Result | Scope |
|---|---|---|
| Standard Flutter, existing external-data exclusion | 1,129 PASS; 6 existing SKIP; 0 FAIL | Application/unit/widget/host integration contracts |
| Focused GPS admission tests | 4 PASS | Initial80m/s guard, precise/noisy Walking turns, Running/Cycling isolation |
| Actual Record causal/canonical replay | 32 PASS; 14 exports | Shared native fallback, repeated source changes, default classifier, actual final payloads |
| New actual Record cases, debug location/mock both false | 3 PASS | Corrupt UI/stream startup followed by valid recovery, five-point Walking U-turn under normal preprocessing |
| Static analysis | 0 issues | Current Dart application and tests |
| Deno canonical/shared | 201 PASS; 0 FAIL | Includes 14 newly archived actual Record exports; live/final/worker distance/time/steps/calories consistency and tamper rejection |
| Separate fresh-export worker check | 14 PASS | Same archived outputs; overlapping verification, not additional accuracy observations |
| System Benchmark Python | 122 PASS | Existing106, quality10 and observed-field6 tests; source/oracle separation, seals, metrics and applicability |
| Existing adaptive Python | 33 PASS | Previously selected calibration/data/temporal policies |
| Existing application evaluator | 35 PASS | Includes descriptive policy; matched intervals, provenance, missing evidence preserved |

Commands retain the established configuration:

```sh
flutter test --no-pub --exclude-tags external-data --concurrency 4 --reporter expanded
flutter analyze --no-pub
AETRON_CANONICAL_RECORD_OUTPUT=/private/tmp/record-canonical.json flutter test --no-pub --concurrency=1 --reporter expanded test/wp12_record_causal_replay_test.dart
flutter test --no-pub --dart-define=FLOWFIT_DEBUG_LOCATION=false --dart-define=FLOWFIT_DEBUG_MOCK_PLAYBACK=false --concurrency=1 --reporter expanded test/wp12_record_causal_replay_test.dart --name 'corrupt startup|precise Walking U-turn'
deno test --allow-env --allow-read backend/supabase/functions/_shared backend/supabase/functions/deterministic-finalize-worker
PYTHONPATH=tooling/verification/integrated_benchmark python3 -m unittest discover -s tooling/verification/integrated_benchmark/system_benchmark -v
python3 -m unittest discover -s tooling/verification/adaptive_tracking -p 'test_*.py' -v
python3 -m unittest discover -s tooling/verification/app_validation -v
```

The standard Flutter run uses existing debug defaults. The explicit real-location
flags apply to the three named new Record cases and independently reviewed
focused checks; no claim is made that every standard test ran in production
configuration. The public domain bridge omits Record's streaming preprocessor.
Neither host scope establishes device sensor accuracy.

## Defects, regression evidence and review

D1's original seed-speed bypass was reproduced in both pedestrian modes and
through UI startup state. The corrected path applies safety admission before
seeding and prevents hard-invalid sensor values from contaminating preprocessing.
H1's five-point fixture fails on unchanged9c7800d2 with a180-degree heading
rejection and loss of GPS support, then passes selected Record with real-location
flags. The original four-point fixture was insufficient because batched route
state concealed its reversal; it was strengthened, not counted as discriminating
evidence. Source ownership and source-transition tests retain interval invariants.

Initial compile/test failures are preserved in the receipt: omitted required
null anchor, an invalid assumption about UI route snapshot counts, and prepended
canonical fixtures changing a legacy index-based negative control. Each was
corrected and the affected suite rerun. Existing historical all-tag results retain
27 missing-fixture failures; that run is not relabeled as passing. No unavailable
private export, model or backup was fabricated or downloaded.

Independent `reference_review` approved scoped D1 and verified actual Record
RED/GREEN with production flags. `candidate_review` independently reconciled
all648 result keys per formative variant, patches, statuses and numerical results
and approved D1+H1 selection within that scope. `quality_review` approved the
baseline and field tooling after denominator, custody and Cycling-applicability
corrections. Approval scopes do not include physical performance or production.

## Device/build and remaining evidence boundary

Android profile APK and unsigned iOS profile compiled with debug location/mock
false. [Build receipt](QUALITY_AWARE_FIELD_BUILD_RECEIPT_20261206.json) records
the preserved artifacts, definitions and digests. A signed iOS attempt failed
because provisioning profiles are missing for `com.aetron.app` and
`com.aetron.app.WorkoutLiveActivity`; unsigned output is preserved. The automatic provisioning retry also failed
(exit65: no Xcode account/authentication and missing profiles). A local signing
identity and connected iPhone do not establish provisioning or a measured field
trial. No installation or production deployment was performed.

The [requirement matrix](FUNCTIONAL_REQUIREMENT_AND_PERFORMANCE_COVERAGE.md)
records24verified software requirements and8NOT_TESTED physical application
requirements. Wheel distance, manual footfalls, actual native APIs, independently
timed transitions, background/lifecycle and live remote synchronization still
need the primary Android/iOS assessment. Automated persistence and worker checks
are not substituted for those observations.
