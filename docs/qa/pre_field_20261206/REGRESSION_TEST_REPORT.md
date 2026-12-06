# Regression execution

Status: **IN PROGRESS; QA INCOMPLETE; PRE-FIELD GATE NOT PASSED**. Baseline0098f942, build1.0.1(6120601); corrected Debug QA build1.0.1(6120606), base8175aeaa plus source fingerprintf71588f0. iPhone17Pro/iOS26.5 simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C; Android35 arm64 emulator-5580. Trusted TLS Debug build1.0.1(6120607) at5736aefa preserves403 runtime source hashes and the same fingerprint; backend transport changes to trusted TLS18867. Per-case build identities distinguish executions.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. See [resumption evidence](RESUMPTION_VERIFICATION.md) and [completion execution](COMPLETION_EXECUTION.md) for the executed scope. Evidence working directory: `/private/tmp/aetron-application-qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

|Check|Actual result|Evidence|
|---|---|---|
|Receipt/Resume corrections latest standard|1156 PASS /6 SKIP /0 FAIL; source candidate, native rebuild pending|FIN-qa009-flutter-standard.log; NATIVE_TIMING_CORRECTIONS.md|
|Real-clock selected native controls|12 synthetic combinations;1 Flutter test PASS;13 real canonical checks PASS; analyzer0|FIN-native-custody-controls.json; FIN-native-controls-worker.log; FIN-qa009-analyze.log|
|Strict historical WP14 baseline/candidate|Contract32PASS/6FAIL; future19PASS/2FAIL; service15PASS/2FAIL; identical failures on cleanf04 and candidate|FIN-qa009-baseline-contract.log; FIN-qa009-wp14-contract-pinned.log; FIN-qa009-wp14-baseline-comparison.json|
|Resumed targeted verification|11 copied-Isar reads PASS; avatar security3 PASS; helper analyzer0; legacy output unchanged|RESUME-*-workouts.json; RESUME-*-raw.json; RESUME-legacy-snapshot.log; RESUME-avatar-security.log; RESUMPTION_VERIFICATION.md|
|All Flutter, including external-data|1130 PASS /25 SKIP /27 FAIL; exit1|logs/flutter-baseline.log; automated-baseline-failures.json|
|Standard Flutter excluding declared external-data|1129 PASS /6 SKIP /0 FAIL; exit0|logs/flutter-standard-baseline.log|
|Latest standard Flutter|1147 PASS /6 SKIP /0 FAIL; exit0|logs/flutter-standard-qa006.log|
|Calendar related regression|21 PASS /0 FAIL; component/platform-layout layer|logs/qa006-related-regression.log|
|Recovery/goal related regression|106 PASS /0 FAIL; exit0|logs/qa004-qa005-expanded-final.log|
|Native boundary regression|46 PASS /0 FAIL; host layer|logs/native-boundary-regression.log|
|Corrected standard Flutter|1137 PASS /6 SKIP /0 FAIL; exit0|logs/flutter-standard-corrections.log|
|Corrected focused widget regression|20 PASS /0 FAIL; exit0|logs/qa002-qa003-final-focused.log|
|Corrected analyzer|0 issues; exit0|logs/analyze-corrections-final.log|
|Analyzer baseline|0 issues; exit0|logs/analyze-baseline.log|
|Deno baseline|201 PASS /0 FAIL|logs/deno-baseline.log|
|Adaptive Python baseline|33 PASS /0 FAIL|logs/adaptive-python-baseline.log|
|Native pipeline characterization|33 PASS including1 opt-in matrix test;16 synthetic trials; assertions pass does not mean anti-shake criterion passes|logs/native-motion-pipeline-final.log|
|Fresh native Record exports to real canonical computation|17 PASS;16 fixture comparisons|logs/native-worker-final-retest.log|
|Isolated backend|35 migrations and6 SQL suites passed|logs/backend-startup.log|

Initial harness runs and their failures remain in logs/native-motion-pipeline.log. Recovery lifecycle metadata now finalizes partial checkpoints; sensor/distance algorithms remain unchanged. QA-002 adds metric semantics; QA-003 removes the pedestrian permission prerequisite from GPS-only Cycling. Red/green tests, independent review and native retests are documented in CORRECTION_VERIFICATION.md. Earlier failed harness runs remain retained, including the corrected worker coverage-key assertion.
