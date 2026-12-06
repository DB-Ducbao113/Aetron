# Regression execution

Status: **IN_PROGRESS; PRE-FIELD GATE NOT PASSED**. Baseline0098f942, build1.0.1(6120601); corrected Debug QA build1.0.1(6120604), base d5ad2ecf plus source fingerprint88ddaa56. iPhone17Pro/iOS26.5 simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C; Android35 arm64 emulator-5580. Per-case build identities distinguish executions.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. Evidence working directory: `/private/tmp/aetron-application-qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

|Check|Actual result|Evidence|
|---|---|---|
|All Flutter, including external-data|1130 PASS /25 SKIP /27 FAIL; exit1|logs/flutter-baseline.log; automated-baseline-failures.json|
|Standard Flutter excluding declared external-data|1129 PASS /6 SKIP /0 FAIL; exit0|logs/flutter-standard-baseline.log|
|Corrected standard Flutter|1137 PASS /6 SKIP /0 FAIL; exit0|logs/flutter-standard-corrections.log|
|Corrected focused widget regression|20 PASS /0 FAIL; exit0|logs/qa002-qa003-final-focused.log|
|Corrected analyzer|0 issues; exit0|logs/analyze-corrections-final.log|
|Analyzer baseline|0 issues; exit0|logs/analyze-baseline.log|
|Deno baseline|201 PASS /0 FAIL|logs/deno-baseline.log|
|Adaptive Python baseline|33 PASS /0 FAIL|logs/adaptive-python-baseline.log|
|Native pipeline characterization|33 PASS including1 opt-in matrix test;16 synthetic trials; assertions pass does not mean anti-shake criterion passes|logs/native-motion-pipeline-final.log|
|Fresh native Record exports to real canonical computation|17 PASS;16 fixture comparisons|logs/native-worker-final-retest.log|
|Isolated backend|35 migrations and6 SQL suites passed|logs/backend-startup.log|

Initial harness runs and their failures remain in logs/native-motion-pipeline.log. No distance/sensor algorithm or runtime tracking policy changed. QA-002 adds metric semantics; QA-003 removes the pedestrian permission prerequisite from GPS-only Cycling. Red/green tests, independent review and native retests are documented in CORRECTION_VERIFICATION.md. Earlier failed harness runs remain retained, including the corrected worker coverage-key assertion.
