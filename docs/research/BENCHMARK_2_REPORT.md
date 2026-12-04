# Benchmark 2 — Physical iPhone and field evaluation

**2026-12-04 · T6a · NOT TESTED.** All 14 registered physical scenarios and all 18 proposed measuring-wheel trials await physical execution. The current runtime is **DEVELOPMENT CANDIDATE — NOT FROZEN**. Runtime/build approval and the registered device, reference and custody conditions apply before execution. [Physical field protocol](app_validation/CLOSURE_PHYSICAL_FIELD_PROTOCOL_20261203.md) · [P8 owner checklist](P8_OWNER_FIELD_CHECKLIST_20261201.md)

## Physical scenario roster

| ID | Record | Registered scenario | Result |
|---|---|---|---|
| F01 | R01 Walking | Standing still | NOT TESTED |
| F02 | R01 Walking | Standing phone shake | NOT TESTED |
| F03 | R01 Walking | Slow walk, 100 manually counted steps | NOT TESTED |
| F04 | R01 Walking | Known-distance Walking segment | NOT TESTED |
| F05 | R01 Walking | Comfortable/fast/comfortable Walking cadence | NOT TESTED |
| F06 | R01 Walking | Automatic stop and resume | NOT TESTED |
| F07 | R01 Walking | Shake-to-genuine-Walking recovery | NOT TESTED |
| F08 | R02 Running | Known-distance Running segment | NOT TESTED |
| F09 | R03 Cycling | Known-route Cycling | NOT TESTED |
| F10 | R01 Walking | Outdoor/indoor/outdoor transitions | NOT TESTED |
| F11 | R02 Running | Natural weak GNSS and recovery | NOT TESTED |
| F12 | R02 Running | Lock/unlock and background continuity | NOT TESTED |
| F13 | R03 Cycling | Offline finish, local save and reconnect | NOT TESTED |
| F14 | R03 Cycling | Continuous recording and stability | NOT TESTED |

The approved three-record functional outing and proposed wheel pilot have distinct evidence sheets in the protocol. Record capture, publication, decision and receipt clocks, source authority, availability and supported/unknown time with each observed outcome. Cloud readback requires the authorized test context and a recorded deployed identity. Existing host, simulator and build checks supply readiness evidence. Physical observations remain pending. [Protocol and blank collection sheets](app_validation/CLOSURE_PHYSICAL_FIELD_PROTOCOL_20261203.md)

## Measuring-wheel pilot

The registered proposal has six one-way trials per mode, three in each direction, across two blocks. It uses one participant and one iPhone with fixed placement/course per mode. The table below assigns planning IDs to the protocol's mode/block/direction slots. The physical collection sheet must bind actual course, device, build and reference records before collection. All observed distances and error fields are pending.

| Trial | Block | Mode | Direction | Distance / error | Result |
|---|---|---|---|---|---|
| W01 | 1 | Walking | A → B | — | NOT TESTED |
| W02 | 1 | Walking | B → A | — | NOT TESTED |
| W03 | 1 | Walking | A → B | — | NOT TESTED |
| R01 | 1 | Running | A → B | — | NOT TESTED |
| R02 | 1 | Running | B → A | — | NOT TESTED |
| R03 | 1 | Running | A → B | — | NOT TESTED |
| C01 | 1 | Cycling | A → B | — | NOT TESTED |
| C02 | 1 | Cycling | B → A | — | NOT TESTED |
| C03 | 1 | Cycling | A → B | — | NOT TESTED |
| C04 | 2 | Cycling | B → A | — | NOT TESTED |
| C05 | 2 | Cycling | A → B | — | NOT TESTED |
| C06 | 2 | Cycling | B → A | — | NOT TESTED |
| R04 | 2 | Running | B → A | — | NOT TESTED |
| R05 | 2 | Running | A → B | — | NOT TESTED |
| R06 | 2 | Running | B → A | — | NOT TESTED |
| W04 | 2 | Walking | B → A | — | NOT TESTED |
| W05 | 2 | Walking | A → B | — | NOT TESTED |
| W06 | 2 | Walking | B → A | — | NOT TESTED |

Reference calibration, wheel resolution, pre/post line readings, course passes, uncertainty and trial eligibility follow the existing protocol. Score terminal client distance against calibrated course distance with signed error, MAE and APE/MAPE on positive references, then report canonical readback and coverage when available. Field count reference requires manual/video annotation; duration requires aligned markers; environment requires observed labels. Position RMSE and physiological energy accuracy require additional matched references. The present pilot has no measured result or population-level inference. [Wheel reference and scoring procedure](app_validation/CLOSURE_PHYSICAL_FIELD_PROTOCOL_20261203.md#b-proposed-measuring-wheel-accuracy-pilot)
