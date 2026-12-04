# WP-12 fixed causal STAGA execution

**Submitted 2026-12-01 · executable 261bae5f0a91ef6072256e39462cf55db6127005.** Ran the approved test patch against the source-digest-verified STAGA archive. The parser admitted the first 40,000 chronological rows. Fresh comparators scored the exposed ordinal interval 20,000–39,999 inclusive. No fitting or threshold search. Coordinates and UTC capture go to the fixed detectors. The 10 m accuracy argument is a constant proxy, not a measured field. [Frozen command and comparisons](wp12_staga_fixed_results_20261201.json) · [Approved patch and scope](WP12_G04_ADDENDUM_20261201.md#a-fixed-historical-staga-comparison)

| Fixed arm | STOP TP / FP / FN / TN | STOP F1 | False onsets / elapsed h | Matched STOP, median delay | Matched resume, median delay |
|---|---:|---:|---:|---:|---:|
| Legacy below 0.5 m/s | 10,149 / 453 / 3,761 / 5,637 | 82.808% | 1.0535 | 78/81, 20 s | 70/81, 5 s |
| Causal Zheng, 200 m/20 min | 11,668 / 531 / 2,242 / 5,559 | 89.379% | 0.0038 | Outside approved timing arm | Outside approved timing arm |
| Causal Zheng, 100 m/120 s | 13,335 / 630 / 575 / 5,460 | 95.677% | 0.2282 | 66/81, 120 s | 69/81, 50 s |
| Causal IMM, 0.99 both stays / 0.5 moving SD | 13,231 / 1,087 / 679 / 5,003 | 93.744% | 1.0269 | 74/81, 20 s | 79/81, 20 s |

All common historical score values and transition outputs agree exactly where offered. The fixed arms add explicit confusion counts. The 946,566 s elapsed denominator spans 2000-01-12 13:22:49 UTC to 2000-01-23 12:18:55 UTC, including gaps. A false onset is the first predicted STOP epoch of a predicted bout when its true class is TRIP. Truth matching begins at each complete reference run and gives no credit to a preexisting state alone. One arm can have few false onsets and still label many TRIP epochs as STOP. The table uses epoch F1, count and paired delay rather than event F1. The coarse source, labeled mobility states and all-gap elapsed denominator do not quantify exercise stop latency or continuous exposed exercise hours. [Historical context](WP12_RESULTS_20261201.md) · [STAGA author release](https://doi.org/10.5194/isprs-archives-XLVIII-4-W1-2022-443-2022)

**Decision — DEFER replacement.** This verifies fixed exposed scoring with no tuning. Spang original reproduction remains partial. Device and protected Z3 remain blocked. Actual Record diagnostics use the separately authorized synthetic runtime fixture.
