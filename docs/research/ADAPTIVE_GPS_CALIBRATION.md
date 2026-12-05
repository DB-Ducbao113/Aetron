# GPS development calibration and runtime selection

Date: 2026-12-05. **Exposed development evidence; no independent System Benchmark or physical acceptance.**

## Source and original algorithm

| Item | Verified reference / adaptation |
|---|---|
| Paper | Géry Casiez, Nicolas Roussel, Daniel Vogel (2012), *1€ Filter: A Simple Speed-based Low-pass Filter for Noisy Input in Interactive Systems*, [DOI](https://doi.org/10.1145/2207676.2208639), [author PDF](https://gery.casiez.net/publications/CHI2012-casiez.pdf) |
| Original comparison | Interactive input: the authors report reduced lag at comparable jitter. This is not a GPS Walking/Running/Cycling distance result, and those experiments were not rerun |
| Official implementation | [casiez/OneEuroFilter](https://github.com/casiez/OneEuroFilter), Python revision `3e2b68b692be3465444057698819ac258ddcdc71`, BSD-3-Clause; source SHA-256 `cdd79ec70e001a671bd8cc72351c074815e529d33a378d97725c7986404d7d14` |
| Author parameters | `min_cutoff=1 Hz`, `beta=0`, `d_cutoff=1 Hz`; timestamp-derived frequency |
| Aetron development parameters | **`min_cutoff=0.25 Hz`, `beta=0`, `d_cutoff=1 Hz`**, shared across Walking/Running/Cycling |
| Inputs | Valid coordinates and ordered capture times. Accuracy belongs to the common input gate, not the One Euro equations |
| Port and integration | `adaptive/one_euro_filter.dart`, `gps_smoothing_service.dart`, Record ledger/finalizer |

The scalar equations are unchanged: `alpha=1/(1+tau/Te)`, `tau=1/(2*pi*cutoff)`, derivative from previous filtered position, low-pass derivative, `cutoff=min_cutoff+beta*abs(filtered_derivative)`, then low-pass position. The retained license and 28 official-Python reference outputs verify this variant. GPS metre-axis projection, longitude unwrapping, positive relative clock, handover/gap resets and parameter fitting are explicit Aetron adaptations. Beta=0 is a valid selected boundary: it reduces the speed-dependent term to zero; we do not force nonzero adaptation to obtain a preferred label.

Tracelet remains an unchanged, verified comparator. Its complete software configuration does not establish the requested fitness-specific peer-reviewed comparison. Under the owner’s updated fallback instruction, `forActivity` now selects One Euro. Earlier Tracelet checkpoints and source-vector tests are preserved.

## Registered development search

The [protocol](ADAPTIVE_CALIBRATION_PROTOCOL.md) fixes 90 combinations: min `[0.05,0.1,0.25,0.5,1,2]`, beta `[0,0.001,0.01,0.1,1]`, derivative cutoff `[0.5,1,2]`. The [author tuning guide](https://gery.casiez.net/1euro/) motivates cutoff/lag and order-of-magnitude beta exploration; these declared GPS bounds are not literature constants. Beta depends on metre input units.

All three retained input/reference file SHA-256s were checked. Exposed `global_system_search/confirm` sources only; masked copies excluded. Group by source acquisition/person before sorted two-thirds fit / remaining development-validation split. Single-group PedROAM/Hervanta are diagnostic only. The receipt records exact membership, hashes, per-dataset scores, all configurations and nearest-grid sensitivity: [machine-readable result](adaptive_gps_development_20261205.json).

Raw validated GPS, original Tracelet and author-default One Euro are retained comparators. All use ordered finite coordinates, actual accuracy in (0,100] m, no chord across gaps >5 seconds and the common 6,378,137 m Haversine sphere. This component replay does not reproduce the rest of Record’s admission/stationarity rules or the complete pre-thesis engine. A missing measured edge yields no distance accuracy result.

Selection averages endpoint ranks within each dataset, then weights datasets equally; physical groups receive equal weight before aggregation. This is a selection utility, not an accuracy score. A calibrated replacement needs lower distance MAE on at least two development sources; the selected point improves over author defaults on four. Parameter ties favor author defaults: with beta=0 all derivative cutoffs tie, so d_cutoff remains 1 Hz. No activity-specific parameter split was introduced.

## Actual development-validation outcomes

| Dataset | Groups / workouts | Author MAE m → selected | Author MAPE % → selected | Author bias m → selected | Author position RMSE m → selected |
|---|---:|---:|---:|---:|---:|
| Caramaschi | 6 / 61 | 48.699 → 47.220 | 10.213 → 9.589 | -15.231 → -24.687 | N/A → N/A |
| TuWienWalk | 2 / 4 | 6.073 → 3.183 | 10.246 → 5.735 | 6.073 → 2.121 | 1.746 → 1.878 |
| ULISS | 1 / 3 | 0.820 → 0.577 | 2.255 → 1.650 | 0.776 → 0.032 | N/A → N/A |
| TuWienBike | 2 / 9 | 26.742 → 26.215 | 12.347 → 9.669 | -13.223 → -17.823 | 5.330 → 5.985 |

Position error regresses on both validation RTK sources. Cycling distance MAE also remains worse than original Tracelet (25.686 m versus 26.215 m). These are retained trade-offs, not a claim that the candidate dominates every baseline. Single-group Hervanta stationary false distance is 0.346 m for author defaults and 0.335 m selected; it cannot establish universal drift behavior. Some ULISS diagnostic windows have near-zero reference distance and very large MAPE; no result was clipped or hidden.

## Secondary corner and response diagnostics

These diagnostics were specified after the primary development selection and **excluded from fitting**. Turn centers come from RTK geometry (5 s arms, >=5 m per arm, >=30° change, 5 s separation). Corner position RMSE measures position distortion at those centers, not surveyed corner radius. Response lag minimizes position RMSE over -5..5 s in integer steps, using moving RTK, nearest reference within 0.5 s, common eligible captures and at least 20 observations. Fractional dataset means reflect averaging integer workout lags. It is coarse, reference-alignment-dependent trace response, not sensor-to-screen latency.

| RTK validation | Corners | Raw → author → selected corner position RMSE m | Raw → author → selected trajectory lag s |
|---|---:|---:|---:|
| TuWienWalk | 4 | 1.385 → 1.386 → 1.528 | 0.500 → 0.500 → 1.000 |
| TuWienBike | 31 | 6.688 → 6.862 → 7.555 | 0.833 → 0.833 → 1.667 |

The chosen lower cutoff increases corner error and response lag here. This negative result remains visible; no later parameter changes were made from these diagnostics. Whole-system evaluation must assess whether the distance/response trade-off is acceptable.

## Activity coverage and remaining gates

- Walking: 221 GPS-bearing development traces, 64,208 valid filtered captures; 221 have an independent distance reference in this component adapter.
- Running: 88 GPS-bearing development traces, 88,473 valid filtered captures; 0 have an independent distance reference in this component adapter.
- Cycling: 14 GPS-bearing development traces, 3,530 valid filtered captures; 14 have an independent distance reference in this component adapter.

Running has no independent distance/position truth in these inputs; no Running accuracy is claimed. A replay without truth establishes execution and causality only. iOS receipt/background/UI latency, actual source-switch truth, walking/running native distance accuracy, independently timed environment transitions and physical ground truth remain Field/Independent System Benchmark work. No holdout was opened, no Benchmark 1A or full paper experiment was run, and no deployment occurred.

Runtime uses one filtered geometry for Haversine distance and the displayed route; the selected path retains every distance-authorizing filtered vertex, including a short final edge. Rejected ownership spans break the displayed route, and suppressed distance holds the displayed point. Historical comparator thinning remains unchanged. Source interruption resets/anchors before any new interval can credit distance. The canonical archive remains fixed through finalizer, Isar, Supabase serialization and worker validation.

Reproduce the component development receipt:

```sh
dart run tooling/verification/adaptive_tracking/calibrate_gps.dart /path/to/exposed/global_system_search/confirm /tmp/gps-search.json
flutter test --no-pub test/adaptive_gps_calibration_test.dart test/adaptive_one_euro_runtime_test.dart
```

Verification: scorer tests cover Haversine/gap arithmetic, absent support, equal physical-group weights, Running truth absence and known 2-second lag. Runtime tests match the actual GPS adapter with irregular capture times across all three modes and reanchor after gaps. Actual Record geometry/native fixtures are consumed by the worker tests. Test totals and independent review are recorded in [status](ADAPTIVE_TRACKING_STATUS.md).

Final scoped verification: standard Flutter **1058 pass / 6 skip**, worker/shared **177 pass**, analyzer **no issues**. Independent review APPROVE; it reproduced selected/default validation metrics on 77 traces, checked all input hashes/grouping/ranks, and closed the short-tail route-decimation defect. Broad logs are linked by path in status.
