# iPhone field validation and measuring-wheel pilot

**2026-12-03 · Prepared for review. Physical execution pending.** All 14 P8 scenarios are **NOT TESTED**. The accepted P8 outing uses one iPhone and three workout records for functional evidence. The measuring-wheel pilot is a separate proposed study of distance on a marked outdoor course. Physical execution and scientific approval remain with the owner and supervisor. [Master plan §11 and §13](../MASTER_RESEARCH_PLAN.md#11-agreed-iphone-field-protocol) · [Accepted P8 scope and readiness](../RESEARCH_EXECUTION_STATUS.md#526-scientific-supervisor-verdict--p7-closure-and-restricted-p8-authorization-2026-12-01) · [Owner checklist](../P8_OWNER_FIELD_CHECKLIST_20261201.md)

## A. P8 functional outing

### Preflight and common workflow

1. Record the approved runtime commit and tree, full `GIT_COMMIT_SHA` and `FLOWFIT_SOURCE_FINGERPRINT`, signed artifact SHA-256, installed build/version, effective flags and profile, iPhone model and iOS version. Check build identity, signing and registered device before installation. The existing P8 baseline is `6579d87ca5a98b16307905926d09b44c44c75d19`. A separately approved post-selection build needs its own pin and affected regression evidence. [P8 build and device preflight](../P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md#preflight-before-authorized-execution) · [Accepted build-readiness limits](../RESEARCH_EXECUTION_STATUS.md#527-scientific-supervisor-verdict--p8-autonomous-readiness-accepted-physical-execution-deferred-2026-12-01)
2. Record Location authorization, precise/reduced location, background setting, and Motion & Fitness status before and after the ordinary first-use flow where observable. Log prompt response, source for steps and cadence, and actual channel error or fallback. Treat the legacy native `requestPermission` mismatch as a diagnostic on its pinned build when reached. Mark already-decided or unobserved prompt and fallback paths **NOT TESTED**. Record `RUN-01`/`RUN-02` if supplied. Pending decisions limit Running fallback distance, steps, cadence and dependent energy to diagnostic observations. [Native preflight](../P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md#preflight-before-authorized-execution) · [Running decision register](../P7_CONSOLIDATED_CLOSURE_20261201.md#running-metric-eligibility-owner-decision-register)
3. Choose an ordinary safe route per mode, with a doorway for F10 where available. Record placement, reference methods, clock domain/time zone and access to private logs. Use naturally weak GNSS for F11 when observed. Cloud readback requires an authorized test account and backend alias. Capture the deployed worker/schema identity if authorized and available. Each record can supply local evidence when the cloud subcheck is **NOT TESTED**. [Owner checklist preflight](../P8_OWNER_FIELD_CHECKLIST_20261201.md#before-leaving)
4. For each of R01, R02 and R03, select the mode, tap Start once, and mark when recording becomes active. Pause and resume manually during a safe break outside labeled intervals. Note late publication separately from new capture. Finish and save, verify Summary, reopen the single corresponding History entry and check local persistence. Use the offline Finish sequence for F13. For cloud, record upload/retry and canonical worker readback separately. Keep elapsed active, manually paused, supported moving, confirmed stationary and unknown time separate. Retain actual distance authority and metric availability alongside steps, cadence, speed/pace and available gross estimated kcal. [Approved workflow and evidence](../P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md#three-records-and-fourteen-scenarios)

### Scenario cards

| Record | ID | Action and boundary markers | Functional evidence and reviewed expectation | Initial outcome |
| --- | --- | --- | --- | --- |
| R01 Walking | F01 | Stand still with the usual phone placement. Mark interval. | Before/after steps and meters, stationary markers and unknown support. Record any unexplained increase. | NOT TESTED |
| R01 Walking | F02 | Remain standing, shake the securely held phone and mark the shake interval. | Before/after steps and meters, any pause transitions and source. Ground observation is zero genuine steps during the shake. | NOT TESTED |
| R01 Walking | F03 | Walk slowly for exactly 100 manually counted steps. Mark both endpoints. | Compare the app count, source and publication timing to the manual count. Retain missing counts and delayed delivery. | NOT TESTED |
| R01 Walking | F04 | Walk the known-length segment if available. Mark its endpoints. | Record reference method, segment distance and route continuity. Keep whole-session totals separate from this segment. | NOT TESTED |
| R01 Walking | F05 | Walk comfortably, increase pace and return to comfortable pace. Mark the changes. | Follow the supported cadence/pace response and note direction of change, publication lag and unavailable metrics. | NOT TESTED |
| R01 Walking | F06 | Walk, stop fully and resume walking with manual Pause unused in this interval. Mark all three boundaries. | Capture actions, sensor capture, publication and decision times if available. Observe Auto-Pause/Resume, moving support and false stops. | NOT TESTED |
| R01 Walking | F07 | Shake standing still, stop shaking and begin ordinary walking. Mark shake end and first genuine step. | Retain both false-motion output and recovery of genuine walking, including missed counts or delayed recovery. | NOT TESTED |
| R01 Walking | F10 | Walk outdoors, indoors and back outdoors. Mark both doorway crossings. | Observe IOD advice, GPS/step authority, missing/rejected fixes, recovery anchors and any phantom geographic connectors or duplicated meters. Report advice and metric authority separately. | NOT TESTED |
| R02 Running | F08 | Run the known-length segment if available. Mark the endpoints. | Record reference distance, eligible GNSS distance/pace, route and source availability. Record diagnostic fallback under the owner boundary. | NOT TESTED |
| R02 Running | F11 | Note natural GNSS weakness and subsequent recovery if encountered. Mark both boundaries where observed. | Distinguish absent from rejected fixes. Record outage coverage, coordinate gaps, recovery anchors and any scalar fallback. Leave unavailable reference and conditions unscored. | NOT TESTED |
| R02 Running | F12 | Lock at a safe point during the active recording, continue the route and unlock when safe. Mark both times. | Check background continuity, source availability, delayed delivery and terminal stop/flush/save. | NOT TESTED |
| R03 Cycling | F09 | Ride the known route if feasible. Interact with the phone only while safely stopped. Mark the route boundaries. | Record reference, GPS distance/speed and route gaps. Check zero pedestrian-derived meters in authorized evidence. | NOT TESTED |
| R03 Cycling | F13 | At the safely stopped finish, disconnect network, finish/save, inspect History and reconnect. Mark each action. | Preserve offline save and single visible record, retry and authorized worker readback where available. Ordinary retry covers the observed duplicate check. Exact-key conflict custody remains a separate case. | NOT TESTED |
| R03 Cycling | F14 | Ride a continuous portion of the same record before the F13 stop sequence. | Check recording continuity and crashes/hangs. Record battery/RAM observations with their method and duration if available. | NOT TESTED |

### Blank P8 result sheets

Copy into the private collection packet. Keep exact routes, credentials, raw logs, workout/account IDs and device identifiers private. Share pseudonymous aliases, scoped outcomes and evidence hashes/locators. [P8 evidence tools](../../../tooling/verification/p8/README.md)

**Build and outing sheet**

| Approved runtime/tree and full fingerprints | Artifact digest and installed version/build | iPhone/iOS and permission states | Date, zone and clock source | Placement/reference method | RUN-01/02 decision or restriction | Cloud/worker/schema and availability |
| --- | --- | --- | --- | --- | --- | --- |
| | | | | | | |

**Session lifecycle sheet**

| Record | Pseudonym | Start, pause/resume and finish markers | Summary and one History entry | Local persisted/readback evidence | Cloud, worker and availability | Outcome and evidence locator |
| --- | --- | --- | --- | --- | --- | --- |
| R01 Walking | | | | | | NOT TESTED |
| R02 Running | | | | | | NOT TESTED |
| R03 Cycling | | | | | | NOT TESTED |

**Scenario and subcheck sheet**

Repeat one row per scenario and any separately available subcheck. Use the 14 IDs above for the roster. Enter **PASS** for an evidenced applicable invariant, **FAIL** for an evidenced violation and **NOT TESTED** with a reason for missing support. For critical failures, retain the original evidence and identify affected retests on a separately reviewed pin. [P8 evidence and disposition](../P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md#evidence-and-disposition)

| Scenario / subcheck | Record alias | Start, end and clock | Setup and reference | Expected invariant | Observed value, units, source and availability | Outcome / reason | Private evidence locator/hash and retest |
| --- | --- | --- | --- | --- | --- | --- | --- |
| | | | | | | NOT TESTED | |

## B. Proposed measuring-wheel accuracy pilot

### Fixed scope and repetitions

Before data collection, register the already selected app profile(s), exact build, phone, operator, mounted placement per mode, course aliases and centerlines, route surfaces, direction and run order, measurement gear, allowable route deviations and exclusion rules. Lock the plan before seeing app distances. Baseline membership is one participant, one physical iPhone and one level, open-sky marked course per mode. A shared course is appropriate where safe and permitted. A cycle-safe alternative can have its own known length and is reported with its own course alias. Aim for a practical 400–800 m segment without road crossings or sharp turns, with room to stop safely. Displayed device metrics play no role in drawing the course or choosing which trials count. [Master plan field scope](../MASTER_RESEARCH_PLAN.md#11-agreed-iphone-field-protocol)

Schedule **six one-way trials per mode**, three A → B and three B → A, across two time blocks with three trials per activity per block. Alternate direction each block and reverse the initial direction in the second block. Use Walking → Running → Cycling in block one and Cycling → Running → Walking in block two, with safe rest breaks. This yields 18 planned trials with balanced direction per mode. Each trial uses a separate app record and exactly one course traversal. Keep the phone placement, route and target comfortable steady pace policy fixed within each mode. Direction and block address directional and timing effects within the pilot. An added canopy/urban or alternative placement stratum needs its own prospective plan and results. The P8 three-record outing can run on its own schedule. [Gilgen-Ammann et al., marked courses and repeated wheel measurements](https://mhealth.jmir.org/2020/6/e17118/)

### Reference distance and calibration

1. Define and mark A and B and the exact wheel/participant line through the course. The primary reference is the length along that line on the ground in meters. Record surface, slope, turns, markings and known hazards. Carry out wheel passes on foot before the trials. Use the same line and the appropriate walking or cycling clearance. Never tow or push the wheel during Running or Cycling.
2. Use the same wheel/operator and documented setup for line calibration and course passes. Record wheel ID, counter units and resolution, the known line length and its provenance and uncertainty, and line/ground conditions. Measure a defensible known calibration line three times before and three times after the session, alternating direction and recording each reading. A known length can come from a verified surveyed baseline or a calibrated tape measured with its method and uncertainty recorded. A nominal marking or mapped distance alone provides an approximate reference. Compute `k_before = L_line / mean(R_before)`, `k_after = L_line / mean(R_after)` and `k = (k_before + k_after)/2`. Record both factors even if close.
3. Measure the marked course three times in each direction. Use the same wheel contact, reset or note signed counter differences, log all six raw readings and note slips or path excursions. Correct each valid course pass with `k × reading` and average the valid readings for `D_ref`. Record counts, both direction means, range and standard deviation, and keep the per-pass readings. If a wheel pass is interrupted or slips, record it as invalid with reason and redo that measurement before freezing the reference. Freeze the pre-session calibration and course readings, the selected line and the correction rule before the phone trials. After post-session calibration, calculate and lock the final reference before inspecting saved app distances. Repeat calibration when wheel setup or relevant surface conditions materially change. [NIST TN 1297, measurement methods and calibration](https://www.nist.gov/pml/nist-technical-note-1297/nist-tn-1297-appendix-d4-measurand-defined-measurement-method)
4. Keep a reference uncertainty budget per course. Report known-line standard uncertainty propagated by `D_ref / L_line`, wheel display resolution, repeat scatter, calibration factor change and route/end-mark alignment as separate contributions. Use `abs(k_after − k_before) × mean(R_course) / 2` as a drift sensitivity and retain the observed measurements behind it. Record any participant route offset and whether it is bounded. Apply a combined or expanded uncertainty only with a justified dependence model and documented component conversions and coverage factor. Otherwise report components and the calculated sensitivity, label unresolved systematic components, and restrict the result to the documented reference method. The counter increment supplies the readout resolution. Report distance uncertainty separately. [NIST TN 1297, reporting uncertainty](https://www.nist.gov/pml/nist-technical-note-1297/nist-tn-1297-7-reporting-uncertainty)

### Record and score each trial

- Mark Start/Finish with an observer, fixed markers and a dedicated stopwatch or time-stamped evidence on a documented clock. Capture phone location readiness and physical go/stop times. Start the app while stationary at the assigned start marker, traverse the marked line, then stop safely at the opposite marker before using the phone. Capture app activation, finish and stationary dwell. On Cycling use a safe closed or separated route, wear a helmet and operate the phone when fully stopped. Stop the trial for hazards and log the interruption.
- The primary paired observation is the **original finalized client distance over the one recorded course traversal** versus its calibrated `D_ref`. Use the field build’s client archive and preserve its workout and source pins. Treat the terminal app distance as delivered, including any residual distance accumulated while stationary at the endpoints. Preserve capture/receipt times and confirm the session contains one traversal with fixed endpoints. Record a canonically reconciled distance and reason separately when available from authorized disposable readback. Use course crossing elapsed time for `D_ref / T_cross` as a segment-average speed reference. Compare an app speed only if its numerator and interval definitions match, and leave those comparisons unscored when alignment is unavailable. GNSS position, instantaneous speed, gait or pedal cadence, motion class, IOD, energy and altitude lack a reference from this wheel procedure. [Field benchmark custody and export](FIELD_BENCHMARK_ISOLATED_CUSTODY.md)
- Plan exclusions before collection. Exclude a reference pair for missing calibration/uncertain route reference, unsafe abort, course deviation beyond the predeclared boundary or unverifiable linkage to the marked traversal. Retain all attempted trial IDs and explicit reasons. For a valid reference with an app crash/absent terminal value, record missing output against the eligible denominator. Preserve finite zero and finite large errors as observations. Report planned, attempted, reference-eligible, local output and canonical output counts separately. Preserve any coverage/authority restriction in the report. Record primary Walking, Running and Cycling strata separately and note shared participant, route, phone and calibration.
- For each eligible measured pair report `client − reference` (signed meters), absolute meters and `100 × abs(client − reference) / reference` (APE). Report worker errors on the same matched reference support and worker minus client separately. Present signed mean, MAE and MAPE per mode/course with `n` and range, and show both direction/block subsets descriptively. With one matched trial report its APE. Six within-device trials are repeated observations, so present the individual results and within-pilot spread without population-level confidence or equivalence claims. Use the prespecified pilot design for descriptive evaluation after selection. [Related published measurement method](https://mhealth.jmir.org/2020/6/e17118/) · [Aetron matched distance and custody criteria](../INTEGRATED_SYSTEM_BENCHMARK_PROTOCOL_20261203.md)

### Blank wheel-pilot result sheets

**Course and reference sheet**

| Course alias / permitted modes | Surface, slope, centerline and endpoints (private) | Wheel and resolution | Traceable line source, length and uncertainty | Pre/post calibration readings and factors | Six route readings and direction | `D_ref`, spread, sensitivity and uncertainty limits | Reference evidence locator/hash |
| --- | --- | --- | --- | --- | --- | --- | --- |
| | | | | | | | |

**Trial sheet**

Preassign the 18 trial IDs before the first traversal. Maintain separate fields for blank, missing and observed zero values.

| Trial / block / order | Mode / course / direction / placement | App session alias | Marker crossings and app activation/finish | `D_ref` / observed course deviations | Saved local distance, authority and coverage | Canonical distance / reason / availability | Signed error / APE / worker−client | Eligibility / exclusion / failure | Evidence locator/hash |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| | | | | | | | | Pending | |

**Pilot summary sheet**

| Mode and course | Planned / attempted / valid reference | Local present / canonical present / matched | Signed mean, MAE and MAPE with matched `n` | Range, block/direction and reference sensitivity | Unsupported claims and exclusions |
| --- | --- | --- | --- | --- | --- |
| Walking | | | | | |
| Running | | | | | |
| Cycling | | | | | |

Physical P8, the pilot and any final release gates remain pending actual execution and review. The pilot addresses marked-course distance on the observed participant, device and conditions. It supplies no new selection evidence or protected holdout membership. [P8 and release gates](../RESEARCH_EXECUTION_STATUS.md#527-scientific-supervisor-verdict--p8-autonomous-readiness-accepted-physical-execution-deferred-2026-12-01) · [Frozen selection protocol](../ARCHITECTURE_AWARE_FACTORIAL_PROTOCOL.md)
