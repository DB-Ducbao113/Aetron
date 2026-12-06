# Platform coverage

Status: **IN_PROGRESS; PRE-FIELD GATE NOT PASSED**. Baseline0098f942, build1.0.1(6120601); corrected Debug QA build1.0.1(6120604), base d5ad2ecf plus source fingerprint88ddaa56. iPhone17Pro/iOS26.5 simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C; Android35 arm64 emulator-5580. Per-case build identities distinguish executions.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. Evidence working directory: `/private/tmp/aetron-application-qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

|Environment|PASS|FAIL|BLOCKED|NOT_SUPPORTED|NOT_TESTED|Executed/applicable|
|---|---|---|---|---|---|---|
|ios|38|0|0|0|85|38/123|
|android|13|0|0|0|110|13/123|
|host|10|2|0|0|14|12/26|
|physical_ios|0|0|0|0|8|0/8|
|physical_android|0|0|0|0|8|0/8|

Actual GPS reception, native pedometer false-trigger/step accuracy, magnetometer behavior, battery use, real indoor/outdoor transitions, background reliability and signed installation require physical devices. Simulator-native counter injection is a software contract exercise. Physical trials are neither counted as lab passes nor substituted by the existing research32 requirements.
