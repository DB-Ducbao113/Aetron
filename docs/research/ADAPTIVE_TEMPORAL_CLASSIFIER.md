# Temporal GPS/magnetic classifier — targeted development protocol

**Current correction:** the shared temporal rule now has an exposed ADVIO default
V=5.586760182306787 µT² and G=10m, recovered from the existing raw ZIPs with
original fix times. The bounded search retained the five FIT quantiles and
venue split below, but deliberately selected on **FIT** Macro F1; validation
was reported once. Only ADVIO supplied jointly compatible features for this
fit. No CIOD row timestamps or HAR-PMD GPS quality were invented. See
[correction and limitations](ADAPTIVE_TRACKING_CORRECTION_20261205.md) and
[full development receipt](adaptive_temporal_default_development_20261205.json).
The default propagates to Record; benchmark wiring and integrated verification
are in progress. The magnitude-only search remains closed.

The following is the historical pre-fit protocol and verification record;
its former uncalibrated status and validation-selection proposal are superseded
by the explicit correction above.

## Bounded source decision

- Zhou et al., IODetector (SenSys2012), DOI10.1145/2426656.2426668: magnetic variance over a10-second moving window; empirical alpha18; daylight>2000lux; original cellular/proximity modules. Magnetic indication is unreliable when stationary.
- Mansour & Chen, SUNS (Remote Sensing2022), DOI[10.3390/rs14205263](https://doi.org/10.3390/rs14205263), §§3.4.4–3.4.6: corroborates10-second magnetic variation with GNSS indicators. Original inputs are satellite SNR/count (25/9) and temporal SNR change(7); its magnetic bound is printed150µT despite variance units. These unavailable/ambiguous constants are not transplanted to iOS.
- MagIO2018 warns that variance alone also fails near vehicles/similar structures; its supervised ensemble is not a threshold model. Wang2016 requires GSM stations and ML; iOS Aetron does not acquire them. DeepIOD2024 needs a learned stack and its5m GPS-only split cannot establish Indoor. These were screened, not reimplemented.

This is an **Aetron statistical corroboration adaptation**, not a faithful full IODetector/SUNS reproduction or their reported accuracy. We implement the feasible common channels: reported location uncertainty and temporal magnetic variation. Native Android/iOS raw SNR parity, cellular data, artificial light/daytime, and unsupported barometer cues are not invented.

## Exact feature and rule

Let m_i be the observed1-second mean magnetic magnitude inµT. From10consecutive1Hz epochs compute sample variance v=sum((m_i-mean(m))²)/9 inµT². This is variance of epoch means, **different from raw10-second variance or average1-second variance**. Existing snapshot magneticMagnitudeMean supplies the same transform live and in dataset replay. Exactly one mean is accepted per integer-second bucket; missing buckets or capture gaps>=2s reset support; duplicate/out-of-order/future epochs cannot extend a window. The2s transport guard follows the existing1Hz snapshot freshness contract, not a fitted Indoor threshold.

For calibrated V>=0 and G>0: Outdoor requires v<=V **and** fresh observed GPS accuracy<=G. Indoor requires v>V **and** (observed GPS accuracy>G or a known prior fix aged>=5s). Other combinations are Uncertain; GPS absence before any known fix is not outage evidence. No weak-GPS-only Indoor decision. The5s freshness/outage boundary is the existing acquisition contract, not a source-paper environmental constant. A published unobstructed daytime light>2000lux can remain an explicit Outdoor indication, with conflicting magnetic evidence abstaining. Missing calibration cannot install V/G.

Stationary or near-window scenes and urban magnetic/GPS interference remain important failure modes. The full joint rule is evaluated; no individual magnetic threshold receives a classifier-quality claim.

## Registered development search and split

One bounded search: V and G are drawn from balanced per-source FIT quantiles [.1,.25,.5,.75,.9] of actual compatible features; No new magnitude-only fitting is performed. At most225joint candidates for three feature sources; no further family/parameter expansion if results disappoint. One common profile is preferred. Selection maximizes equal-dataset validation Macro F1 on complete offered epochs; Uncertain counts as a miss. Accuracy, per-class precision/recall/F1, Uncertain rate, support and confusion are retained per dataset. No score on decided rows only.

ADVIO split by physical venue (metro/urban_outdoor validation, othersfit); HAR-PMD by subject(cluster%3==1validation); SHL User2validation, User1/User3fit, with all correlated placements/windows kept together. Unknown SHL scene labels are never relabeled from Running. Report unsupported class/sensor combinations explicitly; missing compatible GPS in HAR yields abstention, not a synthetic channel. These are exposed DEVELOPMENT sources, not independent test datasets. Fit quantiles use no validation labels. Source hashes, precise membership and sensor coverage are recorded before scoring.

Freeze chosen algorithm/thresholds after this bounded development comparison, with negative results and limits. Independently timed transition latency and real device sensor-to-screen latency require Field Evaluation. Full system replay/independent membership are separately checked with Dataset Agent.

## Pre-fit code verification

Six permanent tests pass: known10-epoch sample variance, joint decision, weak/missing-GPS abstention, observed-outage corroboration, invalid/gap/duplicate/future handling and fast-callback/zero-accuracy rejection. Independent review reproduced and closed the compressed-window and live/replay-zero-accuracy defects;8permanent+independent checks passed in its re-review. No fitted threshold or runtime activation is claimed at this checkpoint. Logs: `/private/tmp/aetron-temporal-rules-red.log`, `/private/tmp/aetron-temporal-clock-red.log`, `/private/tmp/aetron-temporal-clock-green.log`; review `/private/tmp/aetron-targeted-review/05-code-review.md`.
