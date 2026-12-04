# CiTIUS reserved component results

**4 December 2026 · 20 reserved participants, 26 recordings · Descriptive comparison.** The selected `e8eb18d` detector and frozen `b2f2a97` control produced byte-identical outputs. The scorer reproduced its full result byte for byte. All **182** selected source files matched their Git blobs within the pinned 364-blob reserved tree. The replay received only main-phone acceleration and relative timestamps. The restricted custody directory holds the separated bilateral label and mask stream. [Frozen protocol and amendment](PUBLIC_COMPONENT_EVALUATION_PROTOCOL_20261204.md#citius-reserved-comparison) · [Participant results and custody digests](system_verification_evidence/citius-independent-component-20261204.json)

## Recognition

| Matched seconds | TP | FN | TN | FP | Pooled F1 | Participant median F1 |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2,242 | 1,174 | 621 | 411 | 36 | 78.14% | 82.21% |

Both pins had **65.40%** recall, **97.02%** precision and **8.05%** false-positive rate on eligible stable seconds. All mask-qualified seconds had common predictions. The binary mask excluded 448 of 2,690 seconds in complete detector bouts for label transitions or insufficient supported time. This is support from the Walking detector's positive cadence estimates against the CiTIUS walking label. Real-time recognition, native delivery, simultaneous phone placement and event latency fall outside this component replay. [Publisher labels and apparatus](https://www.mdpi.com/1424-8220/20/4/1189#sec5dot1-sensors-20-01189)

## Count results and reference restrictions

The original literal-union check yielded **0** eligible 10 s bouts. The pre-score amendment used the publisher's combined labels when each final event had a unique bilateral provenance match. Of 74 bouts with plausible Walking and both-leg capture, 68 failed the boundary or empty-reference rule, one additional stable-boundary bout failed unique traceability and five qualified. Seven recordings had duplicate peaks or invalid peak/valley pairs at intake. Across the 74 audited bouts, 1,137 side candidates were absent from the combined label and 27 combined events were unmatched or ambiguous under exact timestamp tracing. [Publisher reference file definitions](https://gitlab.citius.gal/fernando.estevez/walking-recognition-dataset/-/blob/2878087e552c48ee867bb5bf78c2998929496f96/README.md)

| Participant | Bouts | Reference steps | Each detector | MAE, steps per bout |
| --- | ---: | ---: | ---: | ---: |
| user12 | 2 | 36 | 34 | 2.00 |
| user2 | 1 | 13 | 0 | 13.00 |
| user38 | 1 | 18 | 18 | 0.00 |
| user48 | 1 | 13 | 0 | 13.00 |
| **Total** | **5** | **80** | **52** | **6.00** |

Signed error averaged **−5.60 steps per bout**. The two zero-count outcomes remain in the result. Eighteen participants had no traceable count output or fewer than two bouts, and 16 had no eligible count bout at all. These sparse results compare against combined leg-IMU peaks. The extent of manual verification in this reserved subset and whether any true contacts are absent remain unknown.

## Reproduction

Run `independent_citius_fetch.py <private_dir> <split.json>` to retrieve the registered asset roles, then `independent_citius.py prepare <private_dir> <split.json>`. Execute `independent_oak_replay.dart` on the private observation file using the package configuration from each clean detached runtime. Use `independent_citius.py score <private_dir> <candidate.jsonl> <control.jsonl> <results.json>` for the joined scores. The receipt pins source, observation, reference, prediction and evaluation digests. [Exact split](v2_locomotion/CITIUS_SPLIT_CUSTODY_MANIFEST_20261202.json)
