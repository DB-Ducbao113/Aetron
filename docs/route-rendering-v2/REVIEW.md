# Route Rendering V2 — implementation and evaluation (2026-12-07)

## Scope and evidence

Implemented in the existing isolated `feat/route-rendering-v2` worktree, continuing `e96b190a`. Original comparison revision: `759781f9`. The client-reported field revision `96d390dd926196872e7c253365c5b05686815cdd` is available locally; the source diff from its preceding build revision `111fb74e` contains only verification documents. This supports source attribution, not independent verification of the installed binary.

The authorized, read-only Supabase query for workout `855d3394-c932-4f3c-8b5e-e5b1d1d738de` returned the actual filtered trajectory. Matched route was empty (`not_requested`); an independent raw GPS count query returned **0 rows**. The reported workout distance is 14.3890588 km; not recomputed or changed by this work. The field geometry was exported to a permission-restricted temporary directory outside the repository. No coordinates or private figures are included in Git.

| Field input property | Verified from filtered geometry |
| --- | ---: |
| Vertices | 1,359 |
| Segments | 140 |
| Singleton segments | 49 |
| Mean / p95 intra-segment spacing | 11.791 / 17.797 m |
| Maximum intra-segment spacing | 27.571 m |
| Gaps <=45 m | 135 / 139 |
| Maximum gap | 164.924 m |

Spacing above uses unrounded Haversine; benchmark geometry uses a local metric-plane approximation (hence small differences in aggregate spacing).

## Root causes and fragmentation

The original display chain performed Douglas–Peucker simplification, heuristic point rejection, repeated Chaikin smoothing, short-gap stitching and map-library simplification. `e96b190a` removed premature simplification, solid bridging and redundant renderer smoothing, but retained a destructive spike heuristic and different live/saved processing. A genuine 20 m + 20 m right angle satisfied the detour/angle criterion and was replaced by a diagonal. The older saved path also discarded singleton observations. These are display failures independent of the scientific filter.

Source trace at the reported revision establishes possible break paths, not their individual field-session counts:

- `workout_tracking_engine.dart`: raw GNSS outage/recovery, weak accuracy and implausible jump/speed combinations can set `shouldBreakRouteForDisplay`; resume also resets the anchor. Cycling recovery uses activity-specific jump/accuracy limits.
- `record_providers.dart`: resume/source arbitration, non-tiny rejection, an unapplied P02 measurement and step-fallback recovery can reset an anchor or request a display break. Failed selected-distance ledger admission can also cause a break. Stationary handling alone is not proof of a GNSS outage.
- `gps_pipeline.dart`: break admission begins a fresh route segment. Consecutive breaks can leave singletons; `workout_session_finalizer.dart` serializes coordinate lists without per-break reason or timestamp provenance.

Thus 139 boundaries are not 139 confirmed outages. No raw observations exist in the authorized query to classify each one. The additional metadata query could not be executed because the tool safety check blocked it; no alternate attempt was made. Scientific admission and distance accounting remain untouched.

## Final architecture

Measurement coordinates -> authoritative segment interpretation -> bounded local quadratic rounding -> zoom-dependent tessellation -> shared Glassline layer.

- Remove coordinate-only spike deletion, tiny-segment deletion, corridor tightening and repeated bearing/Chaikin cleanup. A suspected spike without provenance is retained. Sharp turns (>=75 degrees), near-straight points (<3 degrees), endpoints and singletons remain exact. Roundabouts and continuous bends are rounded locally. This angular policy is an explicit engineering choice, not a learned GPS classifier.
- Use one local quadratic inside the triangle formed by adjacent edges, trimming each edge by at most one quarter of the shorter edge and the existing activity limit (walking 1.4 m, running 1.8 m, cycling 2.4 m). Curves cannot overshoot their local triangle. This bounds local geometric displacement, not geographic error against surveyed truth. Duplicate, overly long, polar and antimeridian cases conservatively fall back. No guarantee against pre-existing route self-intersection is asserted.
- Adaptive subdivision uses quadratic sagitta and a 0.25 logical-pixel tolerance, with bounded samples. Low zoom keeps original measured vertices rather than destructively decimating them; subpixel curves are omitted. Zoom bucket uses its upper edge. Cache local corner chunks and reuse unaffected segments/prefix on append. Prefix comparison/copying/flattening remains linear; this is not a constant-time streaming renderer.
- Live, summary, details, home and full-screen route use `AetronRoutePolylineLayer`; history opens the shared details map (no separate route preview in its card). Source geometry selection remains unchanged. Singleton-only routes now display their actual observation. Gaps remain dashed inferences where the existing display policy permits; no solid inter-segment bridge or curved missing road.
- Flutter Map native simplification is zero; shared layer caches paint objects, and conservative whole-stroke viewport culling avoids drawing off-screen gradient strokes (Flutter Map 7.0.2 skips built-in gradient culling). Crossing strokes, margins and wrapped geometry remain visible. No scientific data is clipped or changed.

## Reproducible comparison

`tooling/route_rendering_v2/run.sh PRIVATE_FIELD_EXPORT PRIVATE_OUTPUT_DIR` retrieves the actual sanitizer implementations from the two pinned revisions and evaluates them with the candidate. Run from the checkout root with Dart dependencies and Python numpy/matplotlib installed; use `-` instead of the field file for synthetic-only evaluation. `metrics.json` contains aggregate results without coordinates. Original saved comparison reproduces its saved geometry cleanup, short-gap bridging and renderer Chaikin pass; it excludes native viewport-dependent simplification and the distinct original live DP path. Candidate geometry is the exact Dart implementation. Experimental Hermite and centripetal Catmull–Rom are Python comparison implementations using Bezier control-point capsule/monotonicity checks and fallback, the same displacement budget and hard-corner policy. They are not installed in the app.

Deviation is symmetric nearest-edge distance, sampled at <=1 m along each trajectory, in a local metric plane. The maximum is the larger of forward and reverse maxima. The mean is pooled across the samples. All reference geometry is the same filtered input, not raw observations or surveyed truth. Hard-corner retention counts exact original vertices with turn >=75 degrees; heading discontinuity is sampling-dependent, so use it together with corner retention, not alone.

| Field method | Max m | Mean m | Exact hard corners | Vertices | Segments / singletons | Heading p95 degrees |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Original saved | 175.8068 | 0.6071 | 0/16 | 9,134 | 7 / 0 | 6.245 |
| e96b190a | 8.0625 | 0.3495 | 0/16 | 4,620 | 140 / 49 | 8.568 |
| Final zoom 12 | 0 | 0 | 16/16 | 1,359 | 140 / 49 | 47.003 |
| Final zoom 18 | 0.7905 | 0.0094 | 16/16 | 1,780 | 140 / 49 | 21.764 |
| Final zoom 22 | 0.7202 | 0.0118 | 16/16 | 3,176 | 140 / 49 | 7.516 |
| Prior bounded Chaikin alone | 0.5868 | 0.0087 | 0/16 | 4,717 | 140 / 49 | 7.660 |
| Bounded Hermite | 1.1034 | 0.0835 | 16/16 | 9,661 | 140 / 49 | 3.635 |
| Bounded centripetal Catmull–Rom | 1.3902 | 0.0826 | 16/16 | 9,696 | 140 / 49 | 4.090 |
| Unsmoothed control | 0 | 0 | 16/16 | 1,359 | 140 / 49 | 47.003 |

The original saved max is dominated by missing singleton geometry (reverse distance); its forward max is 19.3301 m. After dropping singletons the original made 84 solid segment merges; final and e96 make zero. Chaikin alone has lower maximum deviation than final but loses exact hard corners; Hermite/Catmull–Rom preserve anchors but require substantially more vertices (25/20 rejected curve edges respectively). Local quadratic is the chosen trade-off. It smooths gradual bends without using heading discontinuity as justification for deleting valid corners. A smooth heading percentile is not evidence of correct road geometry.

Synthetic cases include straight, gentle curve, right angle, U-turn, roundabout, dense noise, isolated spike, sparse samples, gap/singleton/pause and 3,000-point route. Both older saved versions cut the 90-degree corner by 14.142 m and the U-turn by 20 m; final preserves both with 0 m error. The isolated 18 m excursion is not silently removed. Roundabout max deviation is 0.311 m at z18; dense noise max 0.175 m at z22; sparse input max 0.372 m at z22. The long straight fixture retains its 3,000 points at z22. Complete results and individual forward/reverse, heading maxima and zoom transitions are in the aggregate JSON.

Across field zoom buckets 12–22, maximum sampled transition displacement is 0.24948 logical pixels at its zoom boundary. Geometry host median/p95: original saved 3.176/7.506 ms; e96 3.731/6.832 ms; final z18 0.136/0.218 ms; final z22 0.167/1.589 ms. Whole Dart process peak RSS 272,089,088 bytes includes runtime, all cases and accumulated outputs; not isolated algorithm/device memory. Python timings are not comparable to Dart timings. No mobile FPS claim follows from host data.

## Actual field visualization

Private output: `/private/tmp/aetron-route-field.vR84zb/final/index.html` (open locally). Six generated comparisons: entire route, three high-curvature windows, largest gap and a short gap. Each shows the measured points, rendered geometry and distinct inferred gaps as appropriate. Figures use translated actual coordinates, not fabricated or public data. They do not establish real intersection locations or road adherence without independent map/ground truth. Figure files were generated and verified to exist; visual inspection by the assistant was blocked by the approved-root restriction. The export and private figures are deliberately not committed; the benchmark can recreate them.

## Regression and device verification

129 tests passed across 15 route, map, summary, home, recording, workout detail, measurement and ledger test files. The finalizer replay compares distance, duration, moving time, average speed, calories, steps, lap splits, persisted filtered route JSON and GPS analysis before/after rendering identical inputs. The new geometry tests verify right angle/U-turn retention, curve bounds, zoom and incremental prefix preservation. After viewport culling, 32 focused tests passed, including the new viewport crossing/margin/wrap regression. No measurement, finalizer, eligibility, goal, achievement, anti-cheat or database implementation changed.

Android debug emulator `emulator-5580`: the actual Flutter Map layer rendered a synthetic field-sized workload of 1,359 points / 140 segments / 49 singletons, 36 camera changes and 12 appends, without map tiles or backend traffic. Initial integration attempt failed due to unavailable VM service; using actual frame timing callbacks then passed. Before viewport culling, 39 frames: build p50/p95 4.194/87.850 ms, raster 12.614/294.482 ms, total span 19.561/488.133 ms. After viewport culling, a second run passed with 39 frames: build p50/p95 3.943/72.045 ms, raster 12.386/51.201 ms, total span 19.501/436.645 ms. Raster p95 improved in this observed run, but these uncontrolled debug-emulator timings still show poor tail performance and do not establish acceptable release performance. The Flutter tool automatically replaced an existing newer app on the emulator after a version downgrade install error; this was confined to the emulator. No physical device or iOS profiling was performed.

## References and remaining acceptance

- G. M. Chaikin (1974), *An algorithm for high-speed curve generation*: https://www.sciencedirect.com/science/article/pii/0146664X74900288
- C. Yuksel et al., *Parameterization and Applications of Catmull–Rom Curves*: https://www.cemyuksel.com/research/catmullrom_param/
- Flutter Map v7 polyline layer: https://docs.fleaflet.dev/v7/layers/polyline-layer ; installed 7.0.2 source confirms gradient culling exception.

Geometry implementation and field comparison are complete within available evidence. Production frame performance, independent geographic accuracy, exact fragmentation causes and physical Android/iOS testing remain open. Independent worker review could not run because the connector could not allocate sibling worktrees under the approved root. No merge or deployment authorized or attempted.
