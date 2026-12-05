> **Current authority:** [AETRON_FINAL_RESEARCH_REPORT.md](AETRON_FINAL_RESEARCH_REPORT.md) supersedes conflicting historical activation/planning statements below. Android Walking now uses the approved Pratama path, Android Running requires measured calibration, and the selected environment rule requires independent corroboration even for strong light. This artifact retains its original evidence and protocol scope.

# Adaptive environment rules: implementation and evidence

Status: **DEV implementation only; scientifically uncalibrated on real AETRON recordings.**
This component emits Indoor, Outdoor or Uncertain. The existing Record/UI
serialization spells Uncertain as TrackingEnvironment.detecting.
No environment decision supplies distance, and fallbackSuggested is always
false. Source arbitration must independently establish whether a native
step-distance or GPS observation is usable.

## Source and transferability

- Zhou et al. (2012), *IODetector: A Generic Service for Indoor Outdoor
  Detection*, SenSys 2012, DOI
  [10.1145/2426656.2426668](https://doi.org/10.1145/2426656.2426668),
  section 3.2.2: daytime light intensity **above 2000 lux** supports
  outdoor/semi-outdoor. The original algorithm also uses proximity, magnetism,
  and changes in cell-tower signals. Those other modules are not reproduced.
- [Independent 2014 re-evaluation](https://homepages.inf.ed.ac.uk/rsarkar/papers/sensys14_io.pdf),
  section 3.2: in cloudy weather, outdoor light can stay below 2000 lux; a
  fixed magnetic-variance cutoff was not transferable between test settings.
  Thus this source-labeled light rule does **not** establish universal
  classification accuracy. Low daylight does not alone prove indoor.
- IODetector's magnetic-variance features use a **10-second window**.
  AETRON currently emits magnetic variance in **one-second** IOD snapshots.
  The paper's numeric magnetic threshold cannot be transplanted directly.
- GPS uncertainty or interruption alone does not identify an indoor
  environment. Outdoor urban canyons and trees also attenuate GPS.

## Actual AETRON sensor inputs

| Sensor channel | Android | iOS | Rule status |
| --- | --- | --- | --- |
| Geolocator fix, accuracy and fix age | Yes | Yes | Calibrated corroboration only |
| Ambient lux via native TYPE_LIGHT | Available on supported Android hardware | Current bridge returns unavailable | Published daylight indication; darkness never establishes indoor |
| Raw GNSS status and satellite C/N0 | Native Android channel | Current bridge returns unavailable | Optional calibrated corroboration |
| Magnetic variance (sensors_plus) | When hardware permits | When hardware permits | Optional device-calibrated corroboration |
| Barometer and 10-second pressure delta | When hardware permits | When hardware permits | Optional device-calibrated corroboration |
| Cellular RSS variation | Not acquired in selected path | Not acquired | Never synthesized |
| Proximity | Snapshot field, no verified active acquisition | No verified active acquisition | Known optical obstruction invalidates light; missing proximity cannot validate low light |
| Native walking/running steps | Yes | Yes | No indoor inference or cycling contribution |

Implementation sources:
- lib/features/iod/data/datasources/iod_sensor_acquisition_service.dart
- lib/features/iod/data/datasources/native_sensor_platform_channel.dart
- lib/features/iod/domain/models/iod_sensor_snapshot.dart

Availability flags, finite values, ordering, and freshness are checked for
every sensor observation. Missing and conflicting signals yield Uncertain.
The original IODetector's cellular and proximity logic cannot be declared
cross-platform when the inputs are not acquired.

## Deterministic rules and calibration

The RuleBasedEnvironmentClassifier resolves:

- **Outdoor** if valid, unobstructed daytime light is strictly above the
  source's 2000-lux threshold without contradictory evidence. Another route
  for devices without light needs **calibrated** quiet magnetic variance AND
  either calibrated high-quality GPS or calibrated GNSS C/N0.
- **Indoor** needs **calibrated** magnetic variance corroborated by daytime
  dim light, or by both a calibrated pressure change and calibrated GPS-fix
  outage. No default indoor threshold is installed.
- **Uncertain** for GPS-only input, weak GPS outside, steps-only activity,
  night darkness, missing iOS optical/GNSS channels without calibration,
  inconsistent cues, stale measurements, or otherwise insufficient evidence.

The result is a deterministic rule match, not a calibrated class probability.
ClassifierEvent.confidence is deliberately **0** pending independent
reliability calibration; no invented likelihood, accuracy, or F1 is reported.
The two-second snapshot age limit accommodates two nominal 1-Hz sensor
epochs and is a transport-freshness safeguard, not an environment threshold.
ClassifierEvent.fallbackSuggested is always false; distance authorization
belongs to a separate interval source arbiter.

The existing Record one-second ticker also checks whether the last IOD epoch
has expired. Therefore, even if GPS, steps and IOD all stop, a previously
resolved environment returns to Uncertain; this does not switch distance
authority. Older/repeated packets are rejected before a packet-age check, so
a delayed sample cannot erase a newer valid decision.

The barometer's last valid **received** timestamp must be within the same
two-epoch transport freshness window as the IOD snapshot. The acquisition
path no longer fills a 10-second pressure-change feature from a stale cached
reading, or from a partial 10-second history. Missing support yields null
and cannot trigger the pressure/GPS-outage indoor rule. A zero magnetic
variance is physically valid in a constant sensor epoch, and is accepted as
a device-calibrated bound; all other positive-valued rules retain their
existing validation.

Device-specific DEV fitting exists in
EnvironmentRuleDevelopmentCalibrator.fit. The caller supplies independently
labeled EnvironmentDevelopmentObservation rows with actual snapshots, a
nonempty training reference, a deviceKey, and an explicit
maximumDevelopmentFalsePositiveRate defined **before** examining DEV labels.
There is no implicit error budget.

The fit enumerates observed feature values as candidate cutoffs for each
device and selects the threshold with maximum DEV recall under the supplied
per-feature false-positive limit. Ties favor lower false positives, then
stricter cutoffs. If either verified class is missing, features cannot
separate classes, or independent corroboration is absent, it emits
calibration=null with an explicit uncalibrated_* status. Different-device
rows and unknown/transition labels are excluded from the binary fit.
The fitted calibration retains its device key and data reference. Applying
it to a different device is rejected.
After fitting individual cutoffs, the complete combined classifier is
evaluated against the same labeled development observations; calibration
is rejected if either class exceeds the **caller-declared** false-positive
budget. This is a development sanity check only. It cannot replace grouped
out-of-sample development validation or guarantee field accuracy.

**A DEV fit is not a held-out accuracy result.** No independent labeled
AETRON DEV dataset or approved per-device thresholds were loaded for this
implementation. Freeze the labels, selection protocol, feature windows,
false-positive tolerance, and test roster before independent evaluation.
The evaluation must include low-light outdoor conditions, urban canyon,
near-window indoor, pocket, stillness, transitions in both directions,
coverage, confusion/F1, transition latency and per-device failure modes.

## Integration boundary

WorkoutEnvironmentController.start optionally accepts ruleCalibration and
deviceKey. Record forwards the existing 1-Hz IOD snapshot with
addSensorSnapshot(snapshot, now: clock.now()), only for active, matching
sessions. Legacy addPosition/addStepDelta keep their public contract but
cannot independently resolve an environment. The historical learned IOD
prediction stays research-only and no longer overrides the selected
classification hint. The independent benchmark adapter input contract is
specified in [ADAPTIVE_BENCHMARK_INPUT_CONTRACT.md](ADAPTIVE_BENCHMARK_INPUT_CONTRACT.md).

There is **no validated physical environment accuracy, held-out system
benchmark, accepted cross-platform generalization, real device calibration
or production release** at this checkpoint.
