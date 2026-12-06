# Bug register

Status: **IN_PROGRESS; PRE-FIELD GATE NOT PASSED**. Baseline0098f942, build1.0.1(6120601); corrected Debug QA build1.0.1(6120604), base d5ad2ecf plus source fingerprint88ddaa56. iPhone17Pro/iOS26.5 simulatorEE14940A-27AF-432E-92BA-4B3A0DB5BF9C; Android35 arm64 emulator-5580. Per-case build identities distinguish executions.

Only the present execution is counted. Historical research/simulator receipts are context, not fresh passes. Software QA is separate from the32 research requirements and measurement accuracy. Evidence working directory: `/private/tmp/aetron-application-qa-evidence-20261206/`. Synthetic account/data only; no production deployment or production writes. Raw logs/trees and large JSON receipts are retained as gzip with original uncompressed hashes in evidence/manifest.json.

|ID|Severity / priority|Disposition|Platform/build|
|---|---|---|---|
|QA-001|High / P1|OPEN; owner acceptance absent|Selected native pipeline, baseline0098f942|
|QA-002|Medium / P2|FIXED; code reviewed; iOS runtime retest PASS|iOS6120601 →6120602/04|
|QA-003|High / P1|FIXED; both native runtimes retested|Android/iOS6120601 →6120603/04|

## QA-001: injected false native reports receive workout credit

Preconditions: selected NativeStepSensorAdapter→StepTrackingService→Record; synthetic170cm male profile; Walking120spm or Running168spm. Reproduce by injecting baseline then60seconds of native counter increases under assigned stationary ground truth, without GPS and with startup/warmed stationary GPS. Expected owner criterion: false motion must not inflate workout metrics. Actual: all12 stationary-labeled trials credit native steps/cadence. No-GPS distance: iOS Walking/Running90m each, Android Walking84.66m/Running176.511m. Established stationary GPS holds distance at zero but not steps. Startup transition residual is distinct from warmed behavior.

Evidence: evidence/native-motion-pipeline-final.json.gz;33-pass native pipeline log;17-pass real canonical computation log. Native events enter the actual selected adapter and service, then Record persistence and worker reconciliation. Native and Record fixture clocks have explicitly separate scopes. Duration/energy fields are unavailable in this matrix; their numeric placeholders are not measured zero false energy or moving time.

Root cause: the selected native counter is trusted as step authority. Historical Oak/StepMotionGate detector tests do not protect this path. Stationary and genuine-labeled counter streams can be identical; their labels alone cannot justify a rejection threshold. GPS no-displacement also cannot distinguish treadmill activity. Synthetic counter retention100% is not genuine gait retention or physical step-count accuracy. Hardware false-trigger frequency, physical false steps/min, genuine error/retention and physical recovery are NOT_TESTED.

Fix commit: none; no arbitrary threshold or algorithm reselection introduced. Retest: conditional-credit behavior reproduced; acceptance criterion FAIL. Regression: opt-in selected native pipeline characterization, frozen source/ledger tests and real worker comparison. No simulated evidence establishes actual iPhone/Android shake resistance. Release disposition: unaccepted high gap blocks the pre-field gate.

## QA-002: live metric values absent from accessibility tree

Preconditions: live/paused Walking on iOS6120601. Steps: start workout, inspect compact and expanded metrics, pause and inspect XCUI tree. Expected: metric labels expose values/units and secondary information. Actual baseline: screenshots contain values while native accessibility tree omits them. Evidence: REC-W06-active/REC-W07-paused; corrected QA002-03/04/05.

Root cause: rich metric child text was not exposed reliably as a value on the semantic container. Correction: explicit value/unit on distance, metric tiles and mini columns; average/moving/cadence notes remain in value, independent of spoken-hint preferences. Visual metrics and arithmetic unchanged. Fix commit: correction checkpoint recorded in PUBLICATION.md after push. Retest: compact, expanded and paused native iOS trees PASS;20 related widget tests PASS. Regression includes distance, time, energy, pace, moving time, average pace and cadence. Independent reviewer approved the correction; audible screen-reader traversal remains unexecuted.

## QA-003: denied Motion prevents GPS-only Cycling

Preconditions: GPS allowed, Motion denied on Android6120601. Steps: select Cycling, Start Cycling, decline motion sheet. Expected: GPS-only Cycling starts without pedestrian permission. Actual: ENABLE MOTION DATA and Motion Permission Needed block startup. Evidence: AND-BUG003-cycling-motion-blocked; AND-BUG003-denied-cycling-result.

Root cause: Record startup applied pedestrian motion preflight to all activity types. Correction: skip that preflight only for Cycling; GPS preflight and Walking/Running checks remain. Fix commit: correction checkpoint recorded in PUBLICATION.md after push. Red reproduction:4 pedestrian cases PASS and2 Cycling cases FAIL. Green:6 platform/activity cases PASS, then20 combined focused tests PASS. Independent reviewer approved source ownership and permission scope.

Native retest: Android6120603 starts, pauses/resumes, cancels finish and saves with ACTIVITY_RECOGNITION denied (QA003-AND03..06 and permission identity); iOS6120604 with TCC Motion revoked starts, pauses/resumes and saves0.22km simulated GPS (QA004-IOS03..06). Denied Walking still shows guidance on both6120604 runtimes (QA004-IOS07 and QA004-AND03). Android test used stationary emulator GPS; moving replay delivery is a separate environment investigation. Cycling sensor/distance algorithms unchanged.

Environment/dependency limitations are separate from defects:27 missing historical fixture/model/private-snapshot failures; external identity/email/AI/storage provisioning; physical sensors; distribution signing. They remain visible in regression and coverage reports.
