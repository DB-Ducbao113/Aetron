# Adaptive calibration protocol — registered before search, 2026-12-05

Baseline code: research branch `da69431`, plus the preserved fixed-configuration
Tracelet candidate `f413da4`; existing working native/Haversine
checkpoints stay unchanged. Scope: system development, not Benchmark 1A,
original-paper reproduction, independent testing or physical accuracy validation.

## Provenance and mathematical boundary

One Euro: Casiez, Roussel & Vogel (CHI 2012), DOI 10.1145/2207676.2208639.
Official Python source `3e2b68b692be3465444057698819ac258ddcdc71`, BSD-3-Clause.
`alpha = 1/(1 + tau/Te)`, `tau = 1/(2*pi*cutoff)`;
`dx = (x - previous_filtered_x)/Te`; low-pass derivative; then
`cutoff = min_cutoff + beta*abs(filtered_dx)` and low-pass position.
Pin the Python variant's derivative convention; do not mix implementations.
Author defaults: min_cutoff=1 Hz, beta=0, d_cutoff=1 Hz. Timestamp-aware
sampling is preserved. GPS adaptation: independent East/North metre axes in a
local spherical frame, longitude unwrapping, reset at measurement gaps/handovers;
positive relative timestamp origin avoids Python's false-y timestamp-zero case.
These adapters and calibration are Aetron choices, not authors' GPS experiments.

## Development sources and split

Reuse only already exposed acquisitions recorded in
[the dataset registry](SYSTEM_DATASET_PREPARATION.json): CIOD, HAR-PMD, ADVIO;
TuWien Walking/Cycling, PedROAM, wheel-referenced Timed Walk, stationary Hervanta,
and Running SHL where its actual reference supports an endpoint. Verify hashes
against retained manifests and record the exact chosen membership before scoring.
No new unassigned or protected payload is needed for this calibration.

Group by acquisition/session/person (correlated device/gap copies share a group).
Report every dataset separately and equal dataset macro summaries. A grouped
development validation split is still development evidence, not the final test.
CIOD has sequence order but no physical timestamps; HAR/ADVIO context labels are
not independently timed doorway crossings. Do not manufacture timestamp, daytime,
GPS, native step, height or accuracy channels absent from the source.

## Search boundaries and selection

GPS grid: min_cutoff `[0.05, 0.1, 0.25, 0.5, 1, 2]` Hz;
beta `[0, 0.001, 0.01, 0.1, 1]` per metre;
d_cutoff `[0.5, 1, 2]` Hz. The bounds include author defaults and logarithmic
orders of magnitude as recommended on the authors' tuning page. In metre input,
beta changes cutoff in proportion to measured m/s; record this unit dependence.
Min cutoff spans time constants about 3.18–0.08 s. These are declared search
bounds, not scientific constants or a claimed optimum. Include raw and original
pre-thesis comparators where the same observed input permits a fair replay.

Classifier family: deterministic magnetic-magnitude/light rules, motivated by
IODetector (10.1145/2426656.2426668) and MagIO (10.3390/mi9100534), with explicit
Indoor/Outdoor/Uncertain. Preserve the light-only 2,000 lux published daytime
rule as a scoped baseline where daylight is actually observed; missing input
abstains. Magnetic threshold values are **not published MagIO defaults**.
Search finite magnitude cutoffs within the observed development distributions
(quantile grid), and light cutoffs including 500/1,000/2,000/5,000 lux. Use the
same rule configuration for supported sensor profiles; score both light-present
and light-free availability without inventing channels. GPS is not an Indoor rule.

Rank measured GPS endpoint errors within each dataset, then average ranks within
dataset and across datasets. This selection utility is not an application
accuracy score. Keep endpoint values and negative results visible. Require
improvement on at least two development datasets before replacing the original
default by a calibrated candidate. Break ties in favor of author defaults.
For classification maximize equal-dataset Macro F1 with abstentions counted as
misses, and retain per-class precision/recall, total Accuracy and coverage.
Never optimize Accuracy only on decided samples. Report nearest-grid sensitivity
and worst-dataset results; do not choose from one source's best number.

Eligible GPS endpoints: distance MAE/MAPE/bias; matched position RMSE; observed
stationary false distance; corner position error on independently defined truth
turns; trajectory-response lag only when matched dynamic reference is present.
Running without independent GPS truth is N/A for those accuracy endpoints.
Non-timed labels support classification, not physical transition latency.

## Integration and evaluation boundary

The source FSM owns each active measurement interval once; environment labels
are separate from source availability. Native cumulative batches crossing a
handover/pause are indivisible and cannot be prorated or retroactively credited.
Canonical totals, availability and the frozen profile/calorie snapshot must
survive live → final → Isar → Supabase → worker without a second calculation.
Deterministic synthetic fixtures prove these contracts only. No deployment or
independent/field result is claimed until those separate gates are actually run.

## GPS replay membership and split — recorded before score

The new Dart component search uses the already exposed `global_system_search/confirm` input manifest and requires all three input/reference SHA-256s to match. Masked duplicates are excluded. Only actual GPS channels enter filtering; Running SHL without distance truth contributes causal behavior only. Group IDs come from the retained reference manifest. Within each source with at least two groups, sort group IDs, take the first floor(2N/3) for fit and remaining groups for development validation. Single-group PedROAM/Hervanta are diagnostic only. Each physical group has equal weight before dataset aggregation. The component is not Record or a whole-system benchmark; native observations and unavailable truth endpoints are not fabricated.

Secondary RTK diagnostics are defined after the primary development selection and cannot retune it: truth-derived turn centers use a 5-second arm on each side, at least 5 m per arm and a turn of at least 30 degrees; report position RMSE at those centers. Estimate trajectory phase lag over integer offsets -5..5 seconds using moving truth (>=1 m/s), nearest RTK samples within 0.5 s, common eligible outputs for all offsets, and at least 20 observations. This is coarse trace response, not measured sensor-to-screen latency; RTK/GPS adapter alignment can affect it. No surveyed corner radius or device receipt/display timestamps are invented.
