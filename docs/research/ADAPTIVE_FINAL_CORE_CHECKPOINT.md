> **Historical concurrent checkpoint:** superseded as active configuration by [the reconciled selected engine](FINAL_SELECTED_ALGORITHMS.md). Its first-order Running IIR/Haversine path and inactive Android Walking conversion are not selected. Additional source classes/tests are preserved as inactive comparators.

# Final-core algorithm and benchmark checkpoint — 2026-12-05

**Governing requirements:** [FINAL_CORE_IMPLEMENTATION_20261205.md](FINAL_CORE_IMPLEMENTATION_20261205.md).
Research branch only: no main/ekf merge, production deployment, independent
test result, or device Field Evaluation.

## Walking

The source is Caramaschi et al. (2024), *Assessing the Effect of Data Quality
on Distance Estimation in Smartphone-Based Outdoor 6MWT*,
[DOI 10.3390/s24082632](https://doi.org/10.3390/s24082632), §3.3.
`caramaschi_walking_kalman.dart` implements two independent causal 1D
coordinate/velocity Kalman filters, each with state `[p,v]`,
`F=[[1,dt],[0,1]]`, `H=[1,0]`, process
`Q=[[36,12],[12,4]]` from published position/speed process standard
deviations 6 m / 2 m/s, and `R=(phone reported accuracy metres)^2`.

**Explicit Aetron adaptations:** local tangent north/east projection
(6378137 m radius), antimeridian unwrap/rewrap, zero initial velocity,
`P0=diag(initial accuracy², 4)`, irregular captured `dt`, rejection of
duplicate/out-of-order/invalid fixes, and route-gap reset. The original
publication does not establish those exact initial-state/projection choices.
The accepted-fix quality gate remains outside the filter. Contiguous
Walking distance uses the filtered point geometry and the existing exclusive
distance ledger; no filter may mint a second source interval. The six
synthetic unit tests establish arithmetic, not smartphone accuracy.

## Running

`running_speed_iir.dart` implements causal speed-only
`v_t=v_(t-1)+alpha*(observed GNSS speed-v_(t-1))`, where
`alpha=dt/(tau+dt)` and
`tau=1.5 s*clamp(horizontal_accuracy_m/10 m,1,4)`.
These time constants are **Aetron engineering choices**, not published or
measured Running calibration. The filter consumes actual native speed and
capture timestamps, rejects stale/missing evidence, and resets across
pause/source/anchor changes. The selected geographic lane keeps accepted
GNSS/Haversine geometry and the canonical ledger: filtered speed is **never
integrated into distance**. Running physical accuracy is not established.

## Cycling

The activity selects admitted GNSS coordinates and Haversine, with the
existing cycling quality/speed checks, continuity and pause/ledger gates.
The obsolete assertion that Cycling distance must be shorter than raw GNSS
was corrected to assert geometric/canonical parity. No environment or native
step-derived distance authority is activated for Cycling.

## Android Walking and source boundary

`pratama_walking_step_length.dart` implements the walking-only
`step_metres=height_metres*k` model with gender-specific coefficients
`k=0.415` (male) and `0.413` (female), as in Pratama, Widyawan and
Hidayat (2012) and
[Sensors 2015, 15(12), 29827](https://doi.org/10.3390/s151229827).
It refuses missing/non-finite/zero height, unknown coefficient, unavailable
native step deltas, non-Walking mode and nonfinite distance. It does **not**
infer a user profile. The model is a population estimate, not per-user
measured accuracy. **It is deliberately not enabled in Record yet**:
existing client/Isar/worker native source provenance v1 identifies iOS
`CMPedometerData.distance`, and Android native capture-span and worker
contract must be versioned before safely crediting Android metres. Do not
mislabel a Pratama Android estimate as iOS. Android Running remains explicitly
unavailable without a separately measured running calibration; Cycling
never uses pedestrian step length.

## Nine exposed development sources

The host System Benchmark now inventories Caramaschi, TU Wien Walking,
TU Wien Cycling, Oxford WPD, Hervanta, SHL, CIOD, HAR-PMD and ADVIO.
Oxford WPD adds original author hardware-count observations and
reference-device counts, **not independent manual steps, native capture-time
records or an indoor measured course**. Hervanta adds original GNSSLogger
static-window observations and nominal author-stationary context, **not a
wheel-measured active workout**. Those two sources are
`component_only` with exercise distance/step endpoints
`NOT_SUPPORTED`, rather than fabricated zero error. Original seven
sources and their exposed-development designation are preserved.

The benchmark engine projection now validates/allowlists channel availability
and rejects reference-like or nested ground-truth event keys. A
`full-thesis` run rejects dirty/uncommitted source to preserve valid
Git-revision attribution. Its host bridge exercises genuine Flutter/Dart
GPS domain components but **not** Record-only Running IIR, native Android/iOS
sensor acquisition, ledger, persistence or cloud worker. Existing benchmark
methodology hashes/immutable historical outputs are left unchanged. The
previous one-track 94.6003% One Euro diagnostic is **not** a result for this
new Walking configuration.

**Limitations:** no independent field wheel/manual steps or observer-timed
Indoor/Outdoor crossings; no physical Running distance truth; no claim of
superiority, full-system coverage, device acceptance or production release.
