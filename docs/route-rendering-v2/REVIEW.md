# Route Rendering V2 — isolated implementation review (2026-12-07)

## Evidence and attribution

- Base commit: `759781f982daab40d2cbdbc60d5ae122b29e0315` (`research/final-refinement`); changes on `feat/route-rendering-v2` in an isolated worktree.
- Client-reported revision `96d390dd926196872e7c253365c5b05686815cdd` exists and is an ancestor of the base commit. It is a documentation commit, not independent proof that the installed device executed a particular source tree.
- User-provided field session `855d3394-c932-4f3c-8b5e-e5b1d1d738de`, Outdoor Cycling, reports 14.3890588 km, 1,359 displayed vertices, 140 route segments, and 49 singleton segments. Those counts are *client/inspection reports*, not independently replayed sensor observations. The actual 07/12 route coordinates are not present in the inspected repository; raw GPS rows were reported unavailable in Supabase. No geographical accuracy or field before/after visual conclusion is claimed.

## Causes found in the current source

1. Live route pre-simplified with Douglas–Peucker before display cleanup and curve subdivision in `tracking_map_widget.dart`. This could remove shallow turns before the curve algorithm saw them. Tolerance was based on coordinate degrees, not metres.
2. `bridgeShortDisplayGaps` merged disconnected segments by endpoint proximity (45 m) before drawing measured-looking continuous strokes. It discarded unmerged singleton segments. The same bridge operation was repeated by the Glassline polyline builder.
3. Live and saved maps applied two passes of Chaikin subdivision in their geometry preparation and one more pass in `buildAetronRoutePolylines`. This could compound corner cutting. `PolylineLayer` also applied its own 0.25 logical-pixel simplification.
4. Saved-display refinement and repository fallback discarded segments of size one, losing potentially useful standalone accepted observations. The summary's stale-singleton fallback is preserved explicitly.

These are demonstrable *display-layer* issues. AEKF and pipeline break reasons were not established as causes of the field session's 140 segments. The measurement engine, route persistence schema, distance ledger and GPS validation have not been modified.

## Implementation

- Preserve segment boundaries regardless of metric proximity. Use dashed connections only as visibly inferred gaps, and retain singleton observations as markers.
- Run display preparation once per measured segment; remove preliminary Douglas–Peucker and repeated Glassline smoothing. Disable Flutter Map's redundant polyline simplification. Keep the map identity and existing paint layers.
- Bound local Chaikin-style subdivision using the existing activity-specific display-shift limits (1.4 m walking, 1.8 m running, 2.4 m cycling) and preserve strong reversals. These limits are existing application engineering policies, not scientific GPS accuracy guarantees.
- Use the same segment-aware renderer for live maps and saved previews (including summary, history, details and full-screen map via their existing shared widgets). The map may still select a different source geometry (matched vs filtered) depending on record status.

## Verification (synthetic, not field ground truth)

| Check | Outcome |
| --- | --- |
| 90° walking turn with known input polyline | 14 output vertices, maximum geometric deviation 0.050 m from *input* on tested fixture |
| Near U-turn | Original reversal point retained |
| 3,000-point synthetic cycling trace | 1,266 display vertices; 7.6–12.6 ms across observed host test runs (not mobile-frame evidence) |
| Synthetic field-sized topology | 1,359 points organized into 140 segments; all 49 singleton segments remain isolated |
| Two measured segments with a 20 m gap | No solid bridge; inferred gap gets a dashed connector |
| Existing route, GPS pipeline and workout-summary checks | 32 focused tests passed; analyzer clean on modified files |

The geometry deviation measure compares display points with supplied measurements. No tested route had independently surveyed geographic truth. Host timing is indicative and must not be used as a mobile FPS guarantee.

## Unresolved acceptance items

- Obtain actual persisted filtered route coordinates and segment provenance for the 07/12 workout before field baseline/candidate plots, geographical gap classification, and before/after visual assessment can be produced. Do not manufacture those coordinates from aggregate statistics.
- Confirm whether 140 breaks arise from GPS rejection, AEKF resets, stationary periods, manual pauses, source transitions or actual GNSS outages. Rendering layer currently cannot distinguish all these causes from coordinate-only segments.
- Evaluate zoom-adaptive LOD and live route update cost on physical Android/iOS devices. This change prioritizes geometry fidelity and removes layered simplification; long routes need measured frame and memory profiles.
- Compare bounded Chaikin against bounded Hermite/Catmull–Rom using the field polyline and a suitable reference. Synthetic pass results alone do not establish which approach is best.
- Validate the invariant that recording metrics and persisted measurement artifacts remain identical on identical capture input, using a source replay available from device logs or a fixture.

## References

- G. M. Chaikin (1974), *An algorithm for high-speed curve generation*, Computer Graphics and Image Processing: https://www.sciencedirect.com/science/article/pii/0146664X74900288
- Flutter Map v7, *Polyline Layer* (automatic zoom-scaled simplification): https://docs.fleaflet.dev/v7/layers/polyline-layer

This is a reviewable partial implementation. Full field acceptance remains open until the data and device evidence above exist.
