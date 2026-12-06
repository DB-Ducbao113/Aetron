# Dataset Compatibility and Quality Registry

The [recording-level registry](dataset_quality_registry_20261206.json) contains
all 914 original views, observed-channel statistics, endpoint-specific Q1–Q4
categories, reasons, reference provenance and fixed development partitions.
It contains no raw coordinates. Rules were declared before candidate evaluation
in the [Quality-Aware protocol](QUALITY_AWARE_SYSTEM_BENCHMARK_PROTOCOL.md).

| Source | Applicable roles | Accuracy/reference limitation |
|---|---|---|
| Caramaschi (203) | B01 Walking; B02/B04 native availability; B06 | Wheel whole-recording distance; 99 Q1, 99 Q2, 5 Q3 GPS endpoints. No independent step/fallback/source truth. Paper membership differs |
| TU Wien Walking (10) | B01/B06 | Q1 phone input under declared operational rules; exact-time phase RTK reference; 5 correlated route groups |
| TU Wien Cycling (14) | B01/B06 | Q1 phone observations; phase/phase-code tiers retained; 4 correlated rides |
| ADVIO (8) | B03/B06 | Observed magnetic/GPS quality/freshness plus scene labels; exposed development, one rig; source-level Q1 does not mean every epoch has a decision |
| SHL Running (88) | B01 input diagnosis, B03/B06 | 38 scene-labeled views (Q1 environment observations); 50 with no compatible scene truth (Q4); no independent Running distance/steps |
| CIOD (85) | B03/B06 | Q3 environment: ordinal rows, no physical clock/temporal magnetic windows; all original label misses/abstentions retained |
| HAR-PMD (52) | B03/B06 | Q3 environment: missing GPS quality/freshness; normalized epochs are not native workout captures |
| Oxford WPD (12) | B02/B06 | 6 changing hardware/reference-device totals Q1 for that scoped count endpoint; 6 lack observed hardware changes Q3. Native event capture absent; not manual footfalls |
| Hervanta (3) | B06 stationary | Q1 scoped stationary GPS windows; publisher static scenario, not wheel-measured moving route. No MAPE against zero |
| FitRec (432) | B01 missing-input diagnosis/B06 | Q4 distance: no independent reference, accuracy or verified GNSS-speed provenance. No accuracy scored |
| Nantes (1) | B01/B02/B04/B05/B06 diagnostics | No independent route, source-transition, native steps or physical boundary truth; absent measured scale. Mixed-route accuracy/latency Q4 |
| ULISS (6) | B01 input/coverage diagnosis/B06 | Receiver GNSS observations; absent independent route reference and phone-native fallback. Q4 accuracy |

Registry categories apply to endpoints, not entire datasets. For example,
Oxford count totals may be Q1 while its native capture continuity is Q3.
GPS-quality diagnostics, native timestamp integrity, counter resets and magnetic
epoch availability are retained even when accuracy is Q4. Missing references
never become zero-error trials. Native fallback/transition accuracy is not
inferred from public coordinates or algorithm-generated labels.

All 12 existing groups passed the existing checksum/schema/roster admission on
6 December 2026; the receipt is `quality_aware_dataset_validation_20261206.json`.
The historical full-scope run and its 6,398 attempts are untouched. Quality
categories do not alter their eligibility or score. No added broad dataset was
downloaded. Physical Android/iOS assessment remains NOT_TESTED.

Caramaschi physical-session linkage is incomplete: simultaneous shared-wheel
walks may cross participants. Descriptive legacy track/group counts are not
independent subject counts. Country-blocked formative partitions avoid sharing
a country across fit/validation. All remain historically exposed; TU Wien route
views and reference tiers are never partitioned separately.
