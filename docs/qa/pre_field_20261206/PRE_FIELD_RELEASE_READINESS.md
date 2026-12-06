# Pre-field readiness

Status: **IN PROGRESS; QA INCOMPLETE; PRE-FIELD GATE NOT PASSED**. Baseline0098f942, build1.0.1(6120601); corrected Debug QA build1.0.1(6120606), base8175aeaa plus source fingerprintf71588f0. iPhone17Pro/iOS26.5 simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C; Android35 arm64 emulator-5580. Trusted TLS Debug build1.0.1(6120607) at5736aefa preserves403 runtime source hashes and the same fingerprint; backend transport changes to trusted TLS18867. Per-case build identities distinguish executions.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. See [resumption evidence](RESUMPTION_VERIFICATION.md) and [completion execution](COMPLETION_EXECUTION.md) for the executed scope. Evidence working directory: `/private/tmp/aetron-application-qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

Lab execution: **196/275 applicable environment-case pairs**; **192/196 passed/executed**; failures4; blocked2; unexecuted79. NOT_SUPPORTED1. Physical cases are reported separately.

**Verdict: NOT READY; QA resumed from QA_CONTINUE.md.** No physical-device release artifacts are approved by this checkpoint.

Open gates: QA-001 motion-validation acceptance gap; unexecuted critical platform/UI/E2E cases; all relevant regression checks and preserved actual evidence; isolated backend live/client/Isar/worker reconciliation; remaining Android runtime coverage; iOS signing/provisioning. No scientific accuracy, physical anti-shake protection or unexplained-crash absence is inferred from aggregate test counts. No main/ekf merge or production deployment.

Physical pilot must independently measure sitting/standing/rhythmic/random shaking/tapping/repositioning, indoor loss and outdoor stationary GPS, Walking/Running/treadmill controls, pause/resume/recovery/Cycling isolation, false steps/min, false distance, failure-trial percentage, genuine count error, valid retention and canonical consistency on iPhone and Android. Record receipt/Resume timing corrections are separately documented with a candidate source fingerprint, affected endpoint reverification and pending rebuilt-native checks in NATIVE_TIMING_CORRECTIONS.md. Selected method families and historical scientific/physical limits remain preserved.
