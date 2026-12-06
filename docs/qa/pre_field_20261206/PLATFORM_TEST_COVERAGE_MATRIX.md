# Platform coverage

Status: **IN_PROGRESS; PRE-FIELD GATE NOT PASSED**. Baseline application0098f9420fc25d74dd5ae126f6813c533e3ec9f1; iOS1.0.1(6120601), Debug, iPhone17Pro/iOS26.5, dedicated simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. Evidence working directory: `/private/tmp/aetron-application-qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

|Environment|PASS|FAIL|BLOCKED|NOT_SUPPORTED|NOT_TESTED|Executed/applicable|
|---|---|---|---|---|---|---|
|ios|26|0|0|0|97|26/123|
|android|0|0|0|0|123|0/123|
|host|3|2|0|0|21|5/26|
|physical_ios|0|0|0|0|8|0/8|
|physical_android|0|0|0|0|8|0/8|

Actual GPS reception, native pedometer false-trigger/step accuracy, magnetometer behavior, battery use, real indoor/outdoor transitions, background reliability and signed installation require physical devices. Simulator-native counter injection is a software contract exercise. Physical trials are neither counted as lab passes nor substituted by the existing research32 requirements.
