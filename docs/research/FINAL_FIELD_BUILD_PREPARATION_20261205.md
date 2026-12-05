> **Current corrected build:** runtime `9c7800d2e77475b801787752f089a97a8a2af6f7`,
> source fingerprint `6ea955c114024ef9bb8ad93e0b70bad212eea645ffd4a0fb37e44442ff1e76a6`.
> Android profile APK and unsigned iOS profile both compiled successfully with
> real-location/mock-playback flags false. [Current artifact receipt](ADAPTIVE_CORRECTED_BUILD_RECEIPT_20261205.json)
> verifies363 source files and embedded iOS identity. Earlier receipts keep their
> own historical pins. iOS installation still needs the owner's Xcode account
> and app/extension provisioning. No device installation or physical measurement
> is claimed; Field Evaluation remains **NOT_TESTED**.

# Frozen-engine build preparation and verification

Walking and Running use the current corrected build above. Native distance or
the supported activity estimate enables fallback without a personal calibration
session. Walking uses the Pratama height estimate. Running uses the bounded
RBDS height/native-cadence development estimate, with optional personal Android
refinement. Missing supported inputs yield explicit unavailable distance.
Keep any optional calibration sessions separate from final evaluation.

## Historical build verification before the adaptive correction

The earlier runtime was `f89db54fa75b651a094cb88951e5a23ed83c3d37`, including the native-count calibration denominator correction. All **362** frozen source-file hashes matched that build checkout. The [historical machine receipt](FINAL_FIELD_BUILD_RECEIPT_NATIVE_20261205.json) records its commands, build identity, artifact hashes, raw-log hashes and limitations. The [earlier receipt](FINAL_FIELD_BUILD_RECEIPT_20261205.json) and its separate artifacts preserve the previous `4e83c0b3` identity. The intermediate `7e1d9e6e` builds were superseded by the corrected `9c7800d2` artifacts above. Physical installation and evaluation remain **NOT_TESTED**.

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

Use the current [field protocol](ADAPTIVE_FIELD_EVALUATION.md) and its private empty collection template. The historical runtime required an Android Running personal profile; the corrected build supports the default estimate described above. Independently record wheel distance, manual/video steps and boundary timestamps, and confirm the installed build identity before collecting evidence. An unsigned iOS bundle is not an installable signed IPA: the attempted local archive confirmed that an available Apple Development certificate does not supply the missing Xcode account/profiles. No artifact has been installed on a physical device, and no production deployment or merge into `main`/`ekf` is authorized by this checkpoint.
