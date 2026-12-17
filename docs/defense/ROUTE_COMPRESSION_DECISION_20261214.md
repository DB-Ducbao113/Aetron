# Route compression: explanation correction and decision evidence

Date: 2026-12-14. This is a retrospective comparison of the current local route-cache design, separate from the frozen measurement-engine benchmark and independent physical field evaluation.

## Explanation failure and corrective action

The initial explanation called Polyline6 a suitable balance using compression percentage and pointwise coordinate error, but did not show the practical consequence of using Polyline4, which saved more bytes. The owner had to ask why the smaller alternative was rejected before the comparison covered adjacent-point collapse and geometric length distortion. This made the reasoning incomplete and encouraged a misleading single-metric interpretation. A later comparison cannot establish that these measurements motivated the original historical selection.

Corrective rule: explain what must be preserved, how the algorithm works, the strongest competing options and their practical trade-offs in the first substantive answer. Use the same dataset, state the scope and denominators, and explain the absolute cost of preserving quality. Do not invent acceptance thresholds or historical rationale. See the algorithm explanation rule in [AGENTS.md](../../AGENTS.md).

## Mechanism and application scope

Encoded Polyline rounds latitude and longitude to a chosen decimal precision, encodes coordinate deltas as nonnegative integers, and represents them using variable-length groups of five payload bits. Polyline4 has a coordinate grid of about 11.1 m per latitude increment near the equator; Polyline5 about 1.11 m; Polyline6 about 0.111 m. Points are not deleted by the codec, but distinct neighboring points can round to the same coordinate. A coarse grid can also make paths zigzag and inflate or shrink their geometric length. Higher decimal precision does not improve the original GPS sensor accuracy.

Illustration: latitudes 10.776881 and 10.776899, at equal longitude, differ by about 2 m. Both round to 10.7769 at four decimal places, while six decimal places preserve the difference. This is an illustration, not a field trial.

Current implementation: `lib/features/workout/domain/services/polyline_compression_service.dart` and `lib/features/workout/data/local/schema/local_workout.dart`. Only server-confirmed display geometry with eligible coordinate-only segments is compressed in the local cache, and only when the encoded representation is shorter. Pending uploads and routes carrying per-point metadata retain JSON. Raw GPS upload and canonical workout distance are separate. Reference: [Google Encoded Polyline Algorithm Format](https://developers.google.com/maps/documentation/utilities/polylinealgorithm).

## Read-only comparison on actual stored routes

On 2026-12-14, read-only queries against Aetron Supabase retrieved `workout_sessions.filtered_route_json`. The later precision comparison covered 10 eligible routes, 6,113 coordinate entries and 5,696 originally distinct adjacent pairs within route segments. Compact JSON baseline: 316,429 bytes. The size estimate includes the precision prefix and JSON array of encoded segments, retaining original JSON when smaller. The comparison used a Python reproduction of the Dart rounding and encoding logic, not an instrumented Isar write. Point displacement used a local metre approximation; geometric path length used Haversine distances with radius 6,371,000 m, summing within segments only. Original total geometry length was 42,551.48 m. All figures refer to this comparison sample, not the entire database.

| Precision | Encoded/cache bytes | Size reduction | Maximum displacement | Distinct adjacent pairs collapsed | Decoded geometric length | Signed aggregate length change |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 4 | 16,086 | 94.916% | 7.72141 m | 2,052/5,696 (36.025%) | 46,767.91 m | +9.909% |
| 5 | 16,562 | 94.766% | 0.776825 m | 58/5,696 (1.018%) | 42,690.43 m | +0.327% |
| 6 | 24,773 | 92.171% | 0.077216 m | 0/5,696 (0%) | 42,552.33 m | +0.002% |
| 7 | 32,594 | 89.699% | 0.007784 m | Not measured | Not measured | Not measured |
| 8 | 39,605 | 87.484% | 0.000774 m | Not measured | Not measured | Not measured |

Polyline5 costs only 476 additional bytes over Polyline4 and reduces coordinate collapse substantially. Polyline6 costs 8,687 additional bytes over Polyline4 and 8,211 over Polyline5, but preserves every originally distinct adjacent pair in this sample and reduces aggregate length distortion. This supports retaining Polyline6 for detailed display geometry when fidelity is prioritized. Polyline5 remains a plausible lower-storage alternative if a defined visual/geometry tolerance permits it. Polyline4 could suit coarse overviews but loses substantial detail here. There is no universal optimal precision without an explicit fidelity budget. The aggregate length change can mask individual segment errors; zero collapsed edges does not establish exact shape preservation or zero pointwise error.

## Verification boundaries

- This is a retrospective, sample-specific engineering comparison; no claim of superior GPS measurement accuracy or a historical preselection benchmark.
- The earlier database query covered 5,928 eligible coordinates and reported 92.262% reduction. Do not mix those denominators with the later 6,113-point comparison, which reported 92.171%.
- Byte counts represent compact serialized route geometry, not physical PostgreSQL/Isar storage or actual HTTP transfer. No raw GPS or database record was modified. Runtime, memory, visual rendering and per-route distortion distributions were not measured by this comparison.
- For future precision changes, use a fixed identified dataset, compare against explicit product fidelity requirements and verify decoded geometry and actual cache behavior. Do not silently switch codec precision or rewrite historical raw measurements.
