# QA-019 — weekday distance candidate review, 2026-12-07

**Disposition: REQUEST_CHANGES; no selected runtime correction or native PASS.** Source `2bcf58b89099449e1b5764446811a4cb99917e19` on `research/adaptive-tracking` was verified against origin. The canonical 277 applicable laboratory pairs and 16 separate physical pairs are unchanged.

## Reproduction and scope

The existing weekday chart accumulates raw `distanceKm`, including positive compatibility scalars on malformed measurement coverage. A legacy zero-distance workout is indistinguishable from an empty weekday in the chart. Two new host controls reproduced these defects: a recorded legacy-zero Monday must not display `0 km`, and a day containing a known 0.25 km workout plus a malformed 5 km scalar must not display 5.25 km or claim a peak-day share. Before correction, the chart suite returned **10 PASS / 2 FAIL**. The experimental change applies the existing distance-availability gate to the weekday chart, retains a known subtotal with incomplete labeling, and suppresses period comparison and peak-day claims when current distance is incomplete. Both controls then pass.

The candidate is preserved in the QA Lead worktree and copied to the dedicated `.agent-qa-analytics-distance-20261207` worktree for further refinement. Its initial two-file binary diff SHA-256 is `538dc73973caf4a55b6c490fc2277598abee409a0782b5e4bfa434e5f40d966c`. It is intentionally not integrated into the selected runtime.

| Verification | Result | Scope |
|---|---|---|
| Chart RED suite | 10 PASS / 2 FAIL | Two newly reproduced host defects |
| Chart, Analytics screen and current-period truth GREEN | 44 PASS / 0 FAIL | Host-only initial candidate |
| Standard Flutter, `--exclude-tags external-data --concurrency 2` | 1226 PASS / 6 SKIP / 0 FAIL, exit 0 | Initial candidate only |
| `flutter analyze --no-pub` | 0 issues | Initial candidate only |
| Unfiltered Flutter on pre-candidate source | 1224 PASS / 25 SKIP / 28 FAIL, exit 1 | Includes external-data/private-fixture tests; no claim of full external-data pass |

Private log SHA-256: RED `9a513465cac2aeb599cacba691524837a4f74910e9a8cad0d957133e08886317`; GREEN `863e1347ee141b9674fc8173e4909c4932551113df4b71c32ebf83412a400745`; standard `c5f81ac1c175c4e49c1150f9641889b13252cda735c2553a70a2a52483725bc6`; unfiltered `718a97407ccecf04b7da5cedcea792934c8ad266131366aead219dc40a792365`.

## Independent review and next acceptance boundary

Independent reviewer requested changes: positive `partialEstimate` must carry incomplete semantics; confirmed zero should display as zero rather than unavailable; the previous-period aggregate also requires completeness information. Key Telemetry and Activity Mix still sum raw scalars, so the experimental story chart can disagree with the other cards. The existing scope is insufficient for cross-screen consistency. Use a single analytics interpretation of known, partial, unavailable, malformed and empty observations; preserve legitimate historical records and distinguish an absent workout from a measured zero. Add cross-card and prior-period tests before independent re-review. Do not change the stored canonical workout scalar or selected tracking algorithms.

Android `STATS-07` remains FAIL. An authenticated native E/Z/S cohort and dated period, language and lifetime-record oracles remain required. This checkpoint changes no test registry status or denominator. QA-001 remains open; the independent motion review confirms the 6.25 s candidate's 2.5 s native interval conflict in WP12 (expected 0, actual 5). No assertion or threshold is changed here. Physical sensor accuracy and summative Field Evaluation remain unmeasured.
