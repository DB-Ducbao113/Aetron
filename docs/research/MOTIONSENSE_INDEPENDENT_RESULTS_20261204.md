# MotionSense reserved component results

**4 December 2026 · Descriptive reserved-participant component evidence.** Both selected runtime `e8eb18d` and archived comparator `b2f2a97` ran the unchanged Forest Oak detector on the same label-blind inputs. All 75 reserved recordings were available. The output files matched byte for byte, including bout estimates, cadence-support bins and capture-time fields. Both scorings reproduced the same result digest. Formal G04 acceptance and the integrated G06/Z3 gate remain open. [Frozen protocol](MOTIONSENSE_INDEPENDENT_PROTOCOL_20261204.md) · [Aggregate result and custody receipt](system_verification_evidence/motionsense-independent-component-20261204.json)

## Primary comparison

On the five reserved participants, scripted level Walking versus sitting and standing gave pooled F1 **96.20%**, precision **100%**, recall **92.68%** and specificity **100%**. The participant-median F1 was **97.44%** (range **90.21–100%**). Both pins had 899 true positives, 71 false negatives, 2,250 true negatives and zero false positives against the scripted task labels. Each of the 3,860 offered guarded seconds had common detector support. The guard retained interior bouts in 59 trials. Sixteen short recordings had no interior complete bout and remained in the all-complete sensitivity analysis.

| Publisher participant | True positives | False negatives | True negatives | False positives | F1 |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 4 | 189 | 41 | 370 | 0 | 90.21% |
| 7 | 200 | 10 | 460 | 0 | 97.56% |
| 11 | 190 | 0 | 490 | 0 | 100% |
| 13 | 130 | 10 | 470 | 0 | 96.30% |
| 14 | 190 | 10 | 460 | 0 | 97.44% |

## Challenge tasks and sensitivity

| Publisher task | Interior cadence-positive seconds | All complete cadence-positive seconds |
| --- | ---: | ---: |
| Level Walking | 899/970 | 1,164/1,270 |
| Sitting | 0/1,200 | 0/1,400 |
| Standing | 0/1,050 | 0/1,250 |
| Downstairs | 80/150 | 229/400 |
| Upstairs | 145/210 | 322/480 |
| Jogging | 0/280 | 3/460 |

All complete bouts offered 5,260 common seconds. Including boundary bouts yielded pooled F1 **95.65%** and recall **91.65%** on the same positive and negative task classes. The challenges show limited stair support and near-zero support during jogging under the selected **Walking** detector. The Running detector falls outside this comparison. Scripted sit and stand trials leave nuisance and shake false-step behavior outside this endpoint.

## Evidence and limits

The archive bytes for all three publisher ZIPs matched the frozen SHA-256 checksums and Git object IDs. Preparation opened only the 75 reserved DeviceMotion CSV members and kept the reference manifests and the 284,268 sensor rows in private custody. The observations and references are reproducible from the frozen archive, with a retained private salt for exact identifiers. The first and last complete bouts are excluded from the primary score for phone handling. Exact per-second physical truth and device serials remain unavailable. The five participants share a study setting and front-pocket setup. The remaining unsupported endpoints include hardware-generalization, native iOS classification, true steps, distance and exercise-stop timing. [Publisher dataset and terms](https://github.com/mmalekzadeh/motion-sense/tree/261cb0d60611a049ab38127738e42cc510ed50f4) · [Publisher paper](https://doi.org/10.1145/3302505.3310068)
