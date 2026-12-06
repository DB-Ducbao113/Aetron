# Regression execution

Status: **IN_PROGRESS; PRE-FIELD GATE NOT PASSED**. Baseline application0098f9420fc25d74dd5ae126f6813c533e3ec9f1; iOS1.0.1(6120601), Debug, iPhone17Pro/iOS26.5, dedicated simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. Evidence working directory: `/private/tmp/aetron-application-qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

|Check|Actual result|Evidence|
|---|---|---|
|All Flutter, including external-data|1130 PASS /25 SKIP /27 FAIL; exit1|logs/flutter-baseline.log; automated-baseline-failures.json|
|Standard Flutter excluding declared external-data|1129 PASS /6 SKIP /0 FAIL; exit0|logs/flutter-standard-baseline.log|
|Analyzer baseline|0 issues; exit0|logs/analyze-baseline.log|
|Deno baseline|201 PASS /0 FAIL|logs/deno-baseline.log|
|Adaptive Python baseline|Executed; inspect retained log|logs/adaptive-python-baseline.log|
|Native pipeline characterization|33 PASS including1 opt-in matrix test;16 synthetic trials; assertions pass does not mean anti-shake criterion passes|logs/native-motion-pipeline-final.log|
|Fresh native Record exports to real canonical computation|17 PASS;16 fixture comparisons|logs/native-worker-final-retest.log|
|Isolated backend|35 migrations and6 SQL suites passed|logs/backend-startup.log|

Initial harness runs and their failures remain in logs/native-motion-pipeline.log. No runtime tracking behavior has been changed. Related correction/regression and final source/build verification are still pending.
