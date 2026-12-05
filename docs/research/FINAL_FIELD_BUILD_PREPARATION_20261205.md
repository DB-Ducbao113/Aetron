> **Current corrected build:** runtime `9c7800d2e77475b801787752f089a97a8a2af6f7`,
> source fingerprint `6ea955c114024ef9bb8ad93e0b70bad212eea645ffd4a0fb37e44442ff1e76a6`.
> Android profile APK and unsigned iOS profile both compiled successfully with
> real-location/mock-playback flags false. [Current artifact receipt](ADAPTIVE_CORRECTED_BUILD_RECEIPT_20261205.json)
> verifies363 source files and embedded iOS identity. Earlier receipts keep their
> own historical pins. iOS installation still needs the owner's Xcode account
> and app/extension provisioning. No device installation or physical measurement
> is claimed; Field Evaluation remains **NOT_TESTED**.

> **Current corrected builds:** runtime7e1d9e6e Android profile APK and unsigned iOS profile Runner.app both compile successfully. [Current identifiable receipt](ADAPTIVE_CORRECTED_BUILD_RECEIPT_20261205.json) records full source identity, fingerprint, artifact hashes, commands and logs. No install, physical test or deployment is claimed. Prior receipts below retain historical identity. iOS device distribution still needs owner account/provisioning.

# Frozen-engine build preparation and verification

The selected runtime is `f89db54fa75b651a094cb88951e5a23ed83c3d37`, including the owner-required native-count calibration denominator correction. All **362** frozen source-file hashes match the build checkout. Outdoor methods/parameters and dataset manifests are unchanged. The [current machine receipt](FINAL_FIELD_BUILD_RECEIPT_NATIVE_20261205.json) records commands, build identity, artifact hashes, raw-log hashes and limitations. The [earlier receipt](FINAL_FIELD_BUILD_RECEIPT_20261205.json) and its separate artifacts preserve the previous `4e83c0b3` identity. Physical installation and evaluation remain **NOT_TESTED**.

| Executed check | Actual result |
|---|---|
| Standard Flutter regression, excluding `external-data`, concurrency 4 | 1,108 passed; 6 declared skips; 0 failed |
| Native calibration/packet regression | 13 passed; 0 failed; two tests failed before correction |
| Complete Flutter static analysis after offline dependency bootstrap | No issues |
| Deterministic worker/shared Deno tests | 182 passed; 0 failed |
| System Benchmark Python tests | 101 passed; 0 failed |
| Adaptive Python verification | 31 passed; 0 failed |
| Application/field evaluator Python tests | 34 passed; 0 failed |
| Existing dataset admission | 12 scoped exposed groups, 914 recording/view units; all admitted |
| Android debug APK | Built successfully with strict location behavior |
| Android profile APK for field performance measurement | Built successfully; separate artifact/hash in current receipt |
| iOS profile application, without signing | Built successfully; device signing required before installation |
| Signed development IPA | Build attempted; blocked by missing Xcode account and Runner/WorkoutLiveActivity development profiles; exit 1 |

Both builds embed the full runtime SHA and `FLOWFIT_SOURCE_FINGERPRINT=a1c216d2e8bc4d52cea49c7796debf948c5078437a902482b2410f6e03e10cf9`, the SHA-256 of the canonical frozen source-file hash roster. This source fingerprint is distinct from configuration SHA-256 `f37a56815b70a62461aa171a2797656054267affb12e4a33af8d777aa4d206cf`. The generated iOS compile definitions were checked for exact equality. `FLOWFIT_DEBUG_LOCATION=false` and `FLOWFIT_DEBUG_MOCK_PLAYBACK=false` are explicit in both commands. Artifacts stay outside Git at the paths in the receipt.

Android Gradle/Kotlin and iOS CocoaPods/Swift Package Manager compatibility warnings remain in the raw logs. No dependency-validation bypass was used. Deno and field-evaluator checks are retained executions on byte-identical corresponding sources; the current native-calibration, Flutter, analyzer and benchmark Python checks were executed after the correction. Earlier bootstrap/sandbox failures remain in the earlier receipt. The separately running frozen paired System Benchmark will have its own sealed result receipts; packaging is not a benchmark score.

Use the [field protocol](ADAPTIVE_FIELD_EVALUATION.md) and its private empty collection template. Android Running still needs a separately measured personal calibration profile. Keep calibration and evaluation outings separate, and independently record wheel distance, manual/video steps and boundary timestamps. Confirm the installed build identity before collecting evidence. An unsigned iOS bundle is not an installable signed IPA: the attempted local archive confirmed that an available Apple Development certificate does not supply the missing Xcode account/profiles. No artifact has been installed on a physical device, and no production deployment or merge into `main`/`ekf` is authorized by this checkpoint.
