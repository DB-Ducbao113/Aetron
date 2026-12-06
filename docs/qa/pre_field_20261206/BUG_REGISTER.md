# Bug register

Status: **IN_PROGRESS; PRE-FIELD GATE NOT PASSED**. Baseline application0098f9420fc25d74dd5ae126f6813c533e3ec9f1; iOS1.0.1(6120601), Debug, iPhone17Pro/iOS26.5, dedicated simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. Evidence working directory: `/private/tmp/aetron-application-qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

|ID|Severity / priority|Status|Platform/build|
|---|---|---|---|
|QA-001|High / P1|OPEN acceptance gap; physical false-trigger frequency unmeasured|Native pipeline host injection, baseline0098f942|
|QA-002|Medium / P2|UNDER INVESTIGATION; live accessibility metric values|iOS1.0.1(6120601)|

## QA-001: false native reports receive workout credit

Preconditions: selected NativeStepSensorAdapter→StepTrackingService→Record; synthetic170cm male profile; Walking120spm or Running168spm. Reproduce: inject native cumulative baseline and60seconds of counter increases under assigned stationary ground truth; repeat with no GPS, startup stationary GPS and genuine-counter labels. Expected owner criterion: false motion must not inflate workout metrics. Actual: injected counter increases receive steps/cadence; eligible native/step-derived distance is credited without GPS. Evidence: native-motion-pipeline.json, native-motion-pipeline-retest.log and native-worker-results.json. Root cause: native counter is trusted step authority; historical Oak-only suppression is not a native discriminator. Stationary and genuine labeled streams can be identical; GPS no-displacement alone would also reject treadmill movement. No arbitrary rejection threshold is justified by these data. Hardware false-trigger frequency and real valid-movement retention remain NOT_TESTED. Fix commit: none. Retest: conditional-credit behavior reproduced. Regression: opt-in native pipeline characterization plus native/source/ledger tests. Release disposition: owner has not accepted this high acceptance gap; no QA release PASS.

## QA-002: live values absent from runtime accessibility snapshot

Preconditions: live or paused Walking on dedicated iOS simulator. Reproduce: start GPS replay, pause and capture XCUI tree. Expected: distance, time, pace/speed and energy have readable values/units or unavailable status. Actual observation: tree exposes Distance and controls while screenshots show metric values. Evidence: REC-W06-active/REC-W07-paused tree and screenshot. Root cause/fix/retest/regression: investigation pending; not yet classified as a confirmed Flutter defect.

Environment limitations are tracked separately:27 historical fixture/model/private-snapshot failures; Android provisioning; third-party identity/email/AI; physical sensors; iOS distribution signing. They are not silently closed application defects.
