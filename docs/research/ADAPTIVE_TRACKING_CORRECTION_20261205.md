# Unified adaptive tracking correction

Owner correction supersedes conflicting historical claims that indoor Walking
and Running are separate engines or personal calibration is mandatory.
Checkpoint base: `74b190edf61bbd0d5612387dfbf68cede61d1efa`; preserved subsequent
manuscript commit `128b2e705642396cd75ff90085ec20eb2a75766a`.

## Operational default environment configuration

Audit confirmed that both Record and the benchmark constructed rules with no
calibration, while the old rules required calibrated corroboration. Their
all-Uncertain result was a functional gap. `RuleBasedEnvironmentClassifier`
now installs the existing causal temporal rule by default. This propagates
through `EnvironmentClassifier` and `WorkoutEnvironmentController.start` in
the real Record initialization, without provider overrides. Explicit optional
device profiles retain their existing distinct feature definitions.

Source: [IODetector](https://doi.org/10.1145/2426656.2426668),
[SUNS §§3.4.4–3.4.6](https://doi.org/10.3390/rs14205263), and
[ADVIO original sensor specification](https://github.com/AaltoVision/ADVIO#iphone).
The adaptation uses the sample variance of ten consecutive 1-Hz means of
magnetic magnitude, in µT², with actual reported horizontal GPS accuracy or
known fix age. It does not transplant SUNS' dimensionally ambiguous magnetic
constant, require Android GNSS APIs on iOS, or interpret weak GPS alone as Indoor.
Daylight above the published 2000 lux bound still requires independent
magnetic/GPS corroboration. Missing or conflicting evidence remains Uncertain.

`calibrate_temporal_default.py` reuses all eight existing ADVIO ZIPs, verifies
their publisher MD5, records SHA-256, and recovers real per-fix times. It never
creates timestamps for CIOD or treats magnetic magnitude as variance. HAR-PMD
lacks GNSS quality; neither source supplies the joint fit. SHL remains for
compatible evaluation. No additional datasets were screened or acquired.

The existing temporal protocol's five FIT quantiles and venue-disjoint split
are retained: mall/office/outdoor FIT, metro/urban-outdoor validation. There
are 15 distinct joint candidates after duplicate quantiles. A deliberate
adaptation selects using **FIT** Macro F1, with Uncertain counted as a miss;
validation is reported once, not used to tune these defaults. The earlier
protocol proposed selection on validation. This change reduces reuse of
validation labels and does not create an independent holdout.

Default V = **5.586760182306787 µT²**, G = **10 m**. Full measurements and
membership: [development receipt](adaptive_temporal_default_development_20261205.json).
FIT: 912 epochs, Macro F1 0.820509, accuracy 0.676535, Uncertain 0.323465.
Venue validation: 707 epochs, Macro F1 0.572957, accuracy 0.367751,
Uncertain 0.561528. Validation confusion (Indoor/Outdoor rows;
Indoor/Outdoor/Uncertain columns): `[[88,0,27],[50,172,370]]`.
The 50 false Indoor decisions in urban outdoor routes are retained.

This is a practical development default, not a universal device calibration or
claimed reproduction of either paper. ADVIO uses one iPhone rig and
uncalibrated magnetic measurements. Other hardware, magnetic surroundings,
static intervals and Running need physical evaluation. Optional device
refinement remains possible; unavailable evidence remains explicit.

Verification: the new default classifier and Record-controller tests first
failed with all-Uncertain behavior. They then passed with the installed
configuration. Existing explicit device-profile behavior is preserved.
The formula/fix-age Python verification checks an independently calculated
1000/9 µT² variance, stale/future fix handling and abstention in confusion/F1.

## Work remaining in this correction

Benchmark input wiring, unified source arbitration, default Running estimator
compatibility, recovery-quality regression, honest co-timed diagnostics,
integrated Record verification, corrected freeze/benchmark/comparisons and
identifiable builds remain in progress. The old `FINAL_ENGINE_FREEZE.json`
continues to identify the historical runtime; it must reject changed sources
until a new verified freeze is issued. Physical evaluation is NOT_TESTED.
