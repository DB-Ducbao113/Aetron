# FDA Walking public sample results

**4 December 2026 · One participant, two iPhone X placements · Exploratory finite-pass count diagnostic.** Both frozen Forest Oak pins undercounted the publisher's bilateral pressure-mat reference. Predictions were byte-identical. Re-running preparation reproduced the observation and reference files, and repeat scoring reproduced the result. [Frozen protocol](FDA_PUBLIC_SAMPLE_PROTOCOL_20261204.md) · [Per-pass results and digest receipt](system_verification_evidence/fda-public-sample-component-20261204.json)

| Placement | Offered passes | Scored passes | Scored seconds | Reference steps | Each detector | MAE, steps per pass |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Lower back | 8 | 7 | 37 | 51 | 31 | 3.14 |
| Thigh | 12 | 11 | 54 | 78 | 56 | 2.36 |
| **Combined** | **20** | **18** | **91** | **129** | **87** | **2.67** |

Mean signed error was **−2.33 steps per pass**. Five passes had zero estimated steps and remain in the score. The retained back pass exclusion varied by one step over the fixed clock sensitivity range. The retained thigh pass exclusion lacked a complete guarded interval. The complete-bout endpoint had **0** eligible 10 s intervals.

The nominal clock join and ±100 ms sensitivity check are described in the frozen protocol. A 4–7 s pressure-supported crop tests isolated flush behavior on one participant. The full Synapse release has 20 enrolled participant groups, and its versioned data endpoint required an authorized registered account in the live probe. Anonymous attempts to read aligned files and the raw phone, Contact and Sensors files returned HTTP 403. The full-cohort step-count evaluation therefore remains blocked by Synapse access. [Publisher access instructions](https://www.synapse.org/Synapse:syn51664250/wiki/623160) · [FDA dataset description](https://www.fda.gov/medical-devices/regulatory-science-tools-catalog/open-access-wearables-dataset-evaluate-factors-impacting-accuracy-smartphone-gait-metrics)

To reproduce, verify the pinned ZIP and use `audit_fda_public_sample.py <sample.zip> --observations <private.jsonl>`, retaining its stdout as the private reference file. Execute `fda_public_sample_replay.dart` on the observation file using each clean runtime's Dart package configuration. Score with `score_fda_public_sample.py <private-reference.json> <candidate.jsonl> <control.jsonl>`. Raw accelerometry and contact series remain outside Git.
