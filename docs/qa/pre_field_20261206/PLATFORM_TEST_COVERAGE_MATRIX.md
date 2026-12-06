# Platform coverage

Status: **RESUMED BY OWNER 2026-12-06; QA INCOMPLETE; PRE-FIELD GATE NOT PASSED**. Baseline0098f942, build1.0.1(6120601); corrected Debug QA build1.0.1(6120606), base8175aeaa plus source fingerprintf71588f0. iPhone17Pro/iOS26.5 simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C; Android35 arm64 emulator-5580. Trusted TLS Debug build1.0.1(6120607) at5736aefa preserves403 runtime source hashes and the same fingerprint; backend transport changes to trusted TLS18867. Per-case build identities distinguish executions. Relocated QA environment verified;6120609 captures reconciled independently. Source56656bb2 rebuilt as6120610 on both platforms with data retained; per-case provenance in CONT-build-6120610-provenance.json. iOS6120612 source6140ec60 was independently verified for scoped STATS-02, STATS-04 and UI-05 native retests; see OWNER_STOP_REVIEW.md.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. See [resumption evidence](RESUMPTION_VERIFICATION.md) and [completion execution](COMPLETION_EXECUTION.md) for the executed scope. Current remaining-case ownership and shared-environment scheduling are in [QA resumption dispatch](QA_RESUMPTION_DISPATCH_20261206.md); no new result is credited by assigning a worker. Evidence working directory: `/Users/baobungbu/.gemini/antigravity-cli/brain/cb8bb1ef-7ce9-4066-b023-9f4c571d6100/scratch/qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

|Environment|PASS|FAIL|BLOCKED|NOT_SUPPORTED|NOT_TESTED|Executed/applicable|
|---|---|---|---|---|---|---|
|ios|113|0|0|0|13|113/126|
|android|109|1|0|0|16|110/126|
|host|22|2|1|1|0|24/25|
|physical_ios|0|0|0|0|8|0/8|
|physical_android|0|0|0|0|8|0/8|

Actual GPS reception, native pedometer false-trigger/step accuracy, magnetometer behavior, battery use, real indoor/outdoor transitions, background reliability and signed installation require physical devices. Simulator-native counter injection is a software contract exercise. Physical trials are neither counted as lab passes nor substituted by the existing research32 requirements.
