# Continued native application execution

The owner requested continued execution through the remaining executable application cases. This is a progress checkpoint, not a completed QA gate. Work continues after publication. The dirty original checkout remains preserved; publication targets research/adaptive-tracking only.

## Registration, onboarding and password controls

Twenty-two previously unexecuted platform–case pairs passed on Debug6120606. Actual native registration created separate disposable iOS and Android owners through GoTrue, followed by the normal onboarding screens. Invalid/duplicate registration did not replace user1. Android traversed all four welcome pages, Back and Skip, required fields, valid athlete setup, empty Home/History/Analytics and the Security sheet. Both platforms rejected verified biometric inputs29kg/99cm/9years and301kg/251cm/121years;70kg/170cm/30years persisted. Android rejected weak/mismatched password updates, accepted a strong update and, after logout/process restart, rejected the old password and accepted the new password. Original user1 credentials and its12 workouts were preserved. These observations do not establish the still-pending A→B→A data-isolation case.

FIN-result-updates.json identifies all22 entries; screenshots and complete accessibility trees/XML establish the actual values and outcomes. Earlier iOS field-index/scroll-focus attempts and an Android incomplete username were harness input errors, not counted successes. Final inputs were verified before submission.

## Trusted TLS avatar fixture

The HTTP fixture blocker is resolved without changing application code or its HTTPS-only storage-path policy. A private CA is trusted only by the dedicated simulator/emulator. The host TLS gateway forwards to the same labeled isolated backend. Strict host TLS checks reject the untrusted CA and accept the trusted CA. The first leaf lacked an authority-key identifier and failed strict validation; its certificate extensions were corrected without weakening validation. An attempted Docker port-mapped proxy was unreachable from the host and was removed; it supplied no application evidence.

Debug1.0.1(6120607) was built and installed on both platforms with the TLS backend URL. All403 frozen runtime source hashes still match fingerprintf71588f07d061c80c9165e1387c231197592423a7b8b9a2091d64ada67abcb6f. Auth bypass, relaxed GPS and mock playback remain false; field benchmark remains true. Build commands exited0. FIN-tls-build-provenance.json records binary/bundle hashes; private defines, keys and original build logs are excluded. This is a Debug laboratory fixture, not a physical release build.

Both native pickers uploaded a synthetic JPEG. The application persisted its own relative owner/object path; authenticated sign and image fetch returned200 and JPEG256×256. Cold relaunch screenshots show the same avatar. PROF-09 changes from BLOCKED to PASS on both platforms. Android's first process termination occurred before the profile PATCH; that attempt did not establish persistence. A later settled upload, backend readback and cold relaunch did. No database avatar PATCH was performed by the test harness.

Android uses the scoped system photo picker; its screen explicitly limits access to selected photos. iOS full Photos authorization was used for the successful upload. Denied/limited permission cases remain separately unexecuted here. The Android CA was added ephemerally alongside preserved stock roots on this debuggable emulator; application TLS validation and platform security policies were not disabled. The installed Dart3.13.1 Android root path is documented in the [pinned SDK implementation](https://github.com/dart-lang/sdk/blob/3.13.1/runtime/bin/security_context_linux.cc).

## Checkpoint outcome and limits

This checkpoint adds24 PASS pairs, reaching159/273 executed:157 PASS,2 FAIL,1 BLOCKED,113 NOT_TESTED and1 NOT_SUPPORTED. All16 physical pairs remain unexecuted. The two failures still refer to the single open High QA-001; scientific/physical acceptance and production release remain blocked. The former HTTP-avatar blocker is historical evidence, superseded by the TLS results above.

No application or measurement source changed. The previous standard Flutter1147 PASS/6 SKIP/0 FAIL and disclosed external-data1130 PASS/25 SKIP/27 FAIL retain their original scope. Report regeneration, evidence integrity, secret screening and whitespace checks are run for this documentation/evidence checkpoint; the full suite is not represented as rerun.

The evidence audit also normalized391 legacy manifest byte-length fields to the actual stored file length, including previously omitted screenshot lengths and pre-compression sizes. Existing SHA256 identities were verified and preserved. All889 curated artifacts now pass stored-size/hash checks; gzip entries also pass their uncompressed hash checks.
