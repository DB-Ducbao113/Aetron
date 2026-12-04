# Algorithm research cards — completion screening

Each card contains the 23 fields required by Master Plan §8. Missing published details are recorded as `not recorded`. These are source/input screens. Runtime adoption requires all mandatory criteria and the corresponding reproduction and paired evidence.

## C07-ADI-2554

| Field | Recorded evidence |
|---|---|
| Algorithm name | ADI AN-2554 peak recurrence |
| Full citation and DOI | Analog Devices, AN-2554, Step Counting Using the ADXL367; DOI not recorded. |
| Official implementation URL | https://www.analog.com/en/resources/app-notes/an-2554.html (source download referenced via product tools) |
| Source version or commit | AN-2554 web revision inspected 2026-12-04; firmware commit not recorded |
| Formula and equations | Absolute-axis sum; moving mean; paired extrema and recurrence. |
| Published parameter table | 50 Hz; filter/threshold order 4; window 17; sensitivity 0.1 g; eight candidates. |
| Input/output contract | 14-bit XYZ acceleration to cumulative count. |
| Sampling requirements | 50 Hz. |
| Sensor requirements | ADXL367 three-axis accelerometer. |
| Activity assumptions | Walking and Running. |
| Device/carry conditions | Wrist-mounted ADXL367; ±2 g. |
| Causal or offline processing | Streaming with buffered peak-confirmation delay. |
| Original datasets | Five prototype tests. |
| Ground truth | Actual step count in validation table. |
| Original benchmark protocol | Wrist prototype trial protocol. |
| Published benchmark results | 97.4% reported aggregate accuracy; 24 microseconds mean processing on prototype. |
| Implementation availability | Vendor refers to downloadable firmware; mobile artifact/version not recorded. |
| License | Firmware redistribution terms not recorded at inspected note; verification pending. |
| Existing Aetron implementation | None. |
| Known differences | Aetron smartphone/SI acceleration and carry context differ from the source wrist/ADC profile. |
| Selection criteria results | Provenance PASS; fixed published parameters PASS; causal buffered design PASS; input/carry equivalence BLOCKED; distribution terms BLOCKED; iPhone cost not measured; nuisance/recovery evidence absent. |
| Selection decision | BLOCKED for live adoption. |
| Limitations | Source-specific setup and parameter scope preclude silently changing sensitivity or window to fit ShakeUnlock. Artifact, rights and input equivalence precede paired replay. |

## C07-KHEDR-2017

| Field | Recorded evidence |
|---|---|
| Algorithm name | Adaptive IMU/magnetic step verification |
| Full citation and DOI | Khedr, M.; El-Sheimy, N. Sensors 2017, 17, 2573. DOI 10.3390/s17112573. |
| Official implementation URL | https://www.mdpi.com/1424-8220/17/11/2573 (Algorithms 1–7) |
| Source version or commit | Published 8 November 2017; executable commit not recorded. |
| Formula and equations | Acceleration norm; adaptive filtering; gyro/magnetic peak matching; step validation. |
| Published parameter table | Source pseudocode/notation; standalone complete executable parameter artifact not recorded. |
| Input/output contract | Co-timed acceleration, angular velocity and magnetic vectors to steps. |
| Sampling requirements | Exact released acquisition-rate profile not recorded in inspected material. |
| Sensor requirements | Accelerometer, gyroscope, magnetometer. |
| Activity assumptions | Walking, slow Walking, Running and mixed motion. |
| Device/carry conditions | HTC m9 and iPhone 6, multiple phone poses. |
| Causal or offline processing | Sequential peak confirmation, one-epoch delay reported. |
| Original datasets | Ten-person source experiments and six free-motion tests. |
| Ground truth | Source reference count and manual false-positive review. |
| Original benchmark protocol | Original phone-pose/activity protocol. |
| Published benchmark results | 99.6% mixed/free-motion result; source reports false-positive-adjusted results. |
| Implementation availability | Paper pseudocode available; pinned author executable/data release not established. |
| License | Paper CC BY 4.0; executable license not recorded. |
| Existing Aetron implementation | None. |
| Known differences | Aetron nuisance roster is acceleration-only; current advisory buffers lack a compatible co-timed vector pipeline. |
| Selection criteria results | Provenance PASS; declared causal method PASS; full release/artifact parity BLOCKED; required live/input channels BLOCKED; performance on eligible nuisance/slow-walk/recovery pairs unknown. |
| Selection decision | BLOCKED. |
| Limitations | Published results do not determine present G08 nuisance performance. The source adaptive procedure would require faithful reproduction before any runtime decision. |

## C07-APPLE-NATIVE

| Field | Recorded evidence |
|---|---|
| Algorithm name | Apple native pedometer Walking authority |
| Full citation and DOI | Apple Core Motion CMPedometer official platform specification; DOI not recorded. |
| Official implementation URL | https://developer.apple.com/documentation/coremotion/cmpedometer.md |
| Source version or commit | SDK API; algorithm/weights and tested iOS build not recorded. |
| Formula and equations | System-generated cumulative counts; rebase/difference under platform contract. |
| Published parameter table | Internal detector coefficients/weights not recorded. |
| Input/output contract | Authorized platform updates/history to count and optional distance/cadence. |
| Sampling requirements | OS-managed reporting; no app-selected detector sampling rate. |
| Sensor requirements | Compatible Apple motion hardware; permission and availability. |
| Activity assumptions | Live Walking data. |
| Device/carry conditions | Supported Apple devices; carry-specific nuisance validity requires measurement. |
| Causal or offline processing | Live asynchronous OS publication. |
| Original datasets | not recorded |
| Ground truth | not recorded |
| Original benchmark protocol | not recorded |
| Published benchmark results | not recorded |
| Implementation availability | Platform SDK API available. |
| License | Apple SDK/platform terms; no redistributed detector model. |
| Existing Aetron implementation | NativeStepSensorAdapter and Walking OS fallback already present. |
| Known differences | Offline acceleration archives cannot be injected into Apple system step inference. |
| Selection criteria results | Official contract PASS; existing platform integration PASS; physical nuisance/slow-walk/recovery efficacy DEVICE_EVIDENCE; offline native count coverage absent in acceleration-only cohorts. |
| Selection decision | DEVICE_EVIDENCE; retain current interim authority pending matched device comparison. |
| Limitations | Selecting native-only Walking would remove offline step output on accelerometer-only datasets. Compare genuine steps, false steps, timing, pause/stop and coverage on the same physical input. |

## C07-ANDROID-NATIVE

| Field | Recorded evidence |
|---|---|
| Algorithm name | Android native TYPE_STEP_COUNTER Walking authority |
| Full citation and DOI | Android Sensor TYPE_STEP_COUNTER official platform specification; DOI not recorded. |
| Official implementation URL | https://developer.android.com/reference/android/hardware/Sensor#TYPE_STEP_COUNTER |
| Source version or commit | API level 19 contract; OEM detector version not recorded. |
| Formula and equations | Cumulative integer-valued float count since activation/reboot; event time is latest counted step. |
| Published parameter table | Detector coefficients/weights not recorded. |
| Input/output contract | Registered sensor reports cumulative steps and timestamp. |
| Sampling requirements | Hardware/OS-managed batching. |
| Sensor requirements | Available step-counter hardware plus ACTIVITY_RECOGNITION permission. |
| Activity assumptions | Fitness step counting. |
| Device/carry conditions | Android device/OEM-specific behavior. |
| Causal or offline processing | Asynchronous on-change reports. |
| Original datasets | not recorded |
| Ground truth | not recorded |
| Original benchmark protocol | not recorded |
| Published benchmark results | not recorded |
| Implementation availability | Android SDK sensor API available. |
| License | Android platform terms; no app-bundled inference model. |
| Existing Aetron implementation | Native platform adapter and Walking OS fallback already present. |
| Known differences | Replay IMU cannot reproduce vendor hardware step inference; Android supplies no native distance field here. |
| Selection criteria results | Contract PASS; existing host adapter PASS; phone/OEM nuisance and batch support DEVICE_EVIDENCE; primary iPhone physical scope does not validate Android. |
| Selection decision | DEVICE_EVIDENCE; current fallback contract retained. |
| Limitations | Hardware, resets, aggregation and background registration require observed device timelines. Native-only selection needs explicit coverage trade-off evidence. |
