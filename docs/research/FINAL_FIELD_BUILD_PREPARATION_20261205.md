# Frozen-engine build preparation and verification

The selected runtime is `4e83c0b389540a6c6670e4fa66797d068cb5caeb`. All **362** frozen source-file hashes match the build checkout. Methods, parameters and source manifests remain unchanged. The [machine receipt](FINAL_FIELD_BUILD_RECEIPT_20261205.json) records commands, build identity, artifact hashes, raw-log hashes and limitations. This is a completed host-verification/build checkpoint; physical installation and evaluation remain **NOT_TESTED**.

| Executed check | Actual result |
|---|---|
| Standard Flutter regression, excluding `external-data`, concurrency 4 | 1,106 passed; 6 declared skips; 0 failed |
| Complete Flutter static analysis after offline dependency bootstrap | No issues |
| Deterministic worker/shared Deno tests | 182 passed; 0 failed |
| System Benchmark Python tests | 101 passed; 0 failed |
| Application/field evaluator Python tests | 34 passed; 0 failed |
| Existing dataset admission | 12 scoped exposed groups, 914 recording/view units; all admitted |
| Android debug APK | Built successfully with strict location behavior |
| iOS profile application, without signing | Built successfully; device signing required before installation |

Both builds embed the full runtime SHA and `FLOWFIT_SOURCE_FINGERPRINT=96c0f23202463671f0cb9a4948742c491149ea25313e1407144a460b83b3b04a`, the SHA-256 of the canonical frozen source-file hash roster. This source fingerprint is distinct from configuration SHA-256 `51aa7bff6187cc834b378d3433269776ac98afcee126fb06e20f376a9f1d9c3c`. The generated iOS compile definitions were checked for exact equality. `FLOWFIT_DEBUG_LOCATION=false` and `FLOWFIT_DEBUG_MOCK_PLAYBACK=false` are explicit in both commands. Artifacts stay outside Git at the paths in the receipt.

Android Gradle/Kotlin and iOS CocoaPods/Swift Package Manager compatibility warnings remain in the raw logs. No dependency-validation bypass was used. An initial analyzer invocation in an unbootstrapped checkout failed because dependency configuration was absent; the complete rerun after offline bootstrap passed. Duplicate benchmark attempts constrained by the SDK cache sandbox were interrupted and supply no accepted empirical result. The separately running frozen paired System Benchmark will have its own sealed result receipts; packaging is not a benchmark score.

Use the [field protocol](ADAPTIVE_FIELD_EVALUATION.md) and its private empty collection template. Android Running still needs a separately measured personal calibration profile. Keep calibration and evaluation outings separate, and independently record wheel distance, manual/video steps and boundary timestamps. Confirm the installed build identity before collecting evidence. An unsigned iOS bundle is not an installable signed IPA. Neither artifact has been installed on a physical device, and no production deployment or merge into `main`/`ekf` is authorized by this checkpoint.
