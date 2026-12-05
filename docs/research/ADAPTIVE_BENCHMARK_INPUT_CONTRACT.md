> **Current authority:** [AETRON_FINAL_RESEARCH_REPORT.md](AETRON_FINAL_RESEARCH_REPORT.md) supersedes conflicting historical activation/planning statements below. Android Walking now uses the approved Pratama path, Android Running requires measured calibration, and the selected environment rule requires independent corroboration even for strong light. This artifact retains its original evidence and protocol scope.

# Adaptive candidate ↔ independent System Benchmark input contract

Date: 2026-12-05. Contract proposal for the **separately owned benchmark
adapters**, with **no fixture edits or evaluation run** on this branch.
Candidate code may consume actual development data for classification
calibration, but protected held-out data must never be used to fit thresholds.

## Identity and isolation

Each workout requires an immutable session ID, device/platform identifier,
activity type (Walking/Running/Cycling), timezone-aware capture and receipt
timestamps, accepted ground-truth provenance and declared DEV/held-out split.
Reject overlapping session IDs across sets and reject a dataset source that
does not establish its original sampling protocol. Keep raw data separate from
optional derived per-epoch features, and label derived feature provenance.

## Sensor epoch adapter

Use the existing
`lib/features/iod/domain/models/iod_sensor_snapshot.dart`
`IodSensorSnapshot` wire schema. Map actual `timestamp`, `hasGpsFix`,
`horizontalAccuracy`, `gpsFixAgeSeconds`, `hasLightSensor`, `ambientLux`,
`hasImuData`, `magneticVariance`, `hasGnssStatus`, `top4Cn0DbHz`,
`hasBarometer`, `pressureDelta10sHpa`, `isNightTime` and optional real
proximity. Flags reflect original sensor presence; missing numeric readings
stay **null**, never 0 or synthetic measurements. Record each variance's
window length and platform/source. Native iOS currently lacks live
ambient-lux and GNSS-status channels in this codebase.

Ground-truth labels are `indoor`, `outdoor` or `uncertain`, with independent
labeler and timestamped transition evidence. Only verified binary DEV labels
may enter `EnvironmentRuleDevelopmentCalibrator.fit`; uncertain/transition
rows are excluded from fit but retained for complete-system evaluation.
Calibration must include `deviceKey`, an immutable DEV provenance reference,
and a **predeclared** maximum DEV false-positive rate. A DEV fit is not a
held-out performance claim.

## Distance and authority adapter

For each accepted interval or fix, retain capture/receipt UTC time,
monotonic active time when recorded, pause/resume epoch, platform source,
source-lane owner (`gps`, `step_fallback`, `unavailable`), source
interruption reason, accepted GPS fix/accuracy, native cumulative steps,
native metre reading and its availability, and whether the interval was
reanchored. Do not interpolate distance across interruptions.
Unknown native distance is **null**; zero denotes a supported measured
no-distance interval only when the original data says so.

Per finalized workout retain the existing canonical audit:
`distance_selection_policy`, `gps_live_distance_m`, `step_distance_m`,
`live_distance_km`, `saved_distance_km`, `distance_authority_version`,
`distance_owner_total_m` and `step_distance_source`. The independent
benchmark must verify `total = accepted_GPS + admitted_native` and
nonoverlapping interval ownership from the raw timeline, rather than
accepting the client's unverified boolean provenance. Cycling native
distance and Android uncalibrated stride distance must remain unavailable.

Retain ground-truth walked/ridden distance with independent reference
instrument, measurement units, capture protocol, and physical route
conditions. For missing source support report coverage and unavailability,
not fabricated zero error. Per-device and per-environment confusion/F1,
distance MAE/MAPE/bias, transitions and switch latency, stationary false
distance, duplicate metres and canonical client/worker mismatch are
system-level outcomes computed from the same frozen candidate revision.

## Integration boundaries

The benchmark agent owns its dataset adapters, immutable rosters,
custody/exposure registers, and independent run outputs. This research
branch does **not** write to those locations, substitute placeholders
for missing traces, run Benchmark 1A/B, or select thresholds using the
protected evaluation data. The candidate SHA and any DEV calibration
reference must be supplied as explicit run metadata.
