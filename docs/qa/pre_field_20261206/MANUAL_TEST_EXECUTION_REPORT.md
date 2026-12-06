# Application execution report

Status: **IN_PROGRESS; PRE-FIELD GATE NOT PASSED**. Baseline application0098f9420fc25d74dd5ae126f6813c533e3ec9f1; iOS1.0.1(6120601), Debug, iPhone17Pro/iOS26.5, dedicated simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. Evidence working directory: `/private/tmp/aetron-application-qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

Lab execution: **31/272 applicable environment-case pairs**; **29/31 passed/executed**; failures2; blocked0; unexecuted241. NOT_SUPPORTED0. Physical cases are reported separately.

Only ios/android UI entries with action/tree/screenshot evidence are manual-style application tests. Host replay, SQL, HTTP and automated widget checks retain their separate layers. Native system-prompt acceptance may be performed by XCTest’s default interruption handler; the actual chosen button must be recorded.

|Case|Environment|Result|Evidence|Observation|
|---|---|---|---|---|
|AUTH-01|ios|PASS|AUTH-01-login-initial|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|AUTH-02|ios|PASS|AUTH-02-empty-validation|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|AUTH-04|ios|PASS|AUTH-03-invalid-login|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|AUTH-05|ios|PASS|ONB-01-welcome|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-01|ios|PASS|ONB-01-welcome; ONB-02-welcome; ONB-03-welcome; ONB-04-welcome|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-03|ios|PASS|ONB-07-empty-name-validation|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-04|ios|PASS|ONB-08-profile-setup|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-05|ios|PASS|ONB-09-profile-validation|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|ONB-08|ios|PASS|HOME-01-empty; service.jsonl|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|NAV-01|ios|PASS|HOME-01-empty|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|NAV-02|ios|PASS|HOME-01-empty; HIST-01-empty; REC-01-activity; STATS-01-empty; PROF-01-overview|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|HIST-01|ios|PASS|HIST-01-empty|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|STATS-01|ios|PASS|STATS-01-empty|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|MAP-01|ios|PASS|REC-W07-paused.png|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|PROF-01|ios|PASS|PROF-01-overview|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|SET-01|ios|PASS|SET-01-light; SET-08-footer|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|SET-03|ios|PASS|SET-05-imperial; SET-06-language-options|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|SET-04|ios|PASS|SET-07-vietnamese; NOTIF-01-settings|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|PERM-01|ios|PASS|PERM-01-location-dialog; PERM-02-denied-recovered; PERM-03-settings-opened; PERM-04-return-from-settings|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|PERM-02|ios|PASS|REC-W02-gps-ready; REC-W06-active|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|PERM-03|ios|PASS|REC-W05-live.png; PERM-05-motion-allowed; logs/driver-run.log|XCTest default interruption handler tapped Cho phép; dedicated TCC auth_value=2 verified. No native counter accuracy claim.|
|PERF-03|ios|PASS|REC-W12-summary|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|SEC-06|host|PASS|worker-dispatch-1796536067467211000.json|Real isolated HTTP worker completed then returned noop for consumed signed nonce.|
|REC-W01|ios|PASS|REC-W06-active|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|REC-W03|ios|PASS|REC-W10-stop-confirm; REC-W11-interruption-return|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|REC-W04|ios|PASS|REC-W12-summary|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|REC-W06|ios|PASS|REC-W11-interruption-return|Actual XCUI interaction; screenshots and trees retained. Scope limited to stated case.|
|TRK-09|host|PASS|native-motion-pipeline-final.json; native-worker-results.json; logs/native-worker-final-retest.log|Record in-memory persistence versus real canonical worker; full adaptive snapshot and coverage compared. Actual simulator Isar readback tracked separately in DATA-01.|
|ANTI-01|host|FAIL|native-motion-pipeline.json; native-worker-results.json|Conditional false counter reports credited under synthetic stationary ground truth. Hardware false event frequency unmeasured; QA-001.|
|ANTI-02|host|FAIL|native-motion-pipeline-final.json|Established stationary GPS holds distance at zero but injected native counts/cadence still receive credit. No physical sensor false-trigger rate claim.|
|ANTI-03|host|PASS|native-motion-pipeline.json|Only synthetic valid-counter retention, not real gait/treadmill accuracy.|
