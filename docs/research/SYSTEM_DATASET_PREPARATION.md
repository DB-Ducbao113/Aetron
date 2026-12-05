# AETRON Scientific Dataset Preparation

**Preparation audit: 2026-12-05.** This is a data registry, a coverage matrix, and the proposed **unified system benchmark protocol**. It is a supporting scientific exercise for the thesis; **smartphone Field Evaluation remains the primary application assessment**. No integrated System Benchmark was executed as part of this preparation. The core engine configuration and protected evaluation membership have not been frozen here.

## 1. Dataset Registry

The machine already holds approximately **26 GiB** under the existing ignored `tooling/data/`. The original registry is [SYSTEM_DATASET_PREPARATION.json](SYSTEM_DATASET_PREPARATION.json): it tracks **27 historical groups** and **16 new/gap candidates**. Each historical entry has a `local_audit` field generated from actual files by `tooling/verification/audit_system_datasets.py`. The associated machine-specific receipt is kept ignored at `tooling/data/adaptive_tracking_candidates/local_inventory_receipt.json`.

**Admission vocabulary**

- `READY_SCOPED_EXPOSED`: local observations, the indicated reference/labels, and a compatible **limited** analysis unit passed an automated admission check. This does **not** establish a new independent holdout, whole-app replay, or validated production algorithm.
- `PRESENT_UNVERIFIED`: a local source directory/file was found; schema, reference pairing and admissible sessions have **not** been reverified for this preparation. Valid session count remains **0 verified**, not necessarily zero existing.
- `NOT_LOCATED`: no mapped local payload found at the specified path. Historical reports may still document earlier processing.
- `METADATA_VERIFIED` / `ARCHIVES_VERIFIED_SCHEMA_PENDING`: publisher metadata or archive integrity respectively; neither suffices for `READY`.
- `BLOCKED_VERIFICATION`: a specific check failed. Do not silently substitute synthetic channels, timestamps, accuracy fields or labels.

### Ready for narrowly scoped exposed/development evaluation

| Historical source | Locally verified evaluation units | Observation/reference and admissible use | Distinctness and restrictions |
|---|---:|---|---|
| Caramaschi Dryad v6 | **203 walking tracks**: 146 full-input; 57 partial | Original Dryad archive checksum and all 203 trundle-wheel distances verified. Walking distance MAE/MAPE only where the selected engine input contract is satisfied | 19 participants; partial tracks lack some channels needed by the old complete pipeline; **not** 203 independent subjects |
| TU Wien Walking | **10 phone/phase-RTK paired windows** | Recorded phone latitude/longitude/accuracy and same-timestamp independent phase-measured RTK; walking GPS distance | Shared physical paths across phones; excludes code-only/navigated reference rows; no native steps |
| TU Wien Cycling | **14 reference-tier views** from 10 phone recordings and 4 rides | Existing pinned ZIP member receipt, observed phone fixes/quality, independent phase or phase+code RTK; cycling GPS distance | Reference-tier copies are correlated. Never report 14 independent rides |
| SHL Running | **88 labeled windows** from 54 replay jobs | Existing real SHL shards and recorded activity/scene labels: running-context IOD/classification where labels cover the tested windows | No independent running distance or native step count. Some scene classes may have limited support |
| Cambridge CIOD | **85 chronological recordings**, 1,473,287 labeled rows | Original source MD5, exact feature columns and indoor/outdoor labels verified. Epoch/recording level IOD classification | No clock-anchored doorway transitions, no trustworthy transition latency |
| HAR-PMD | **52 recordings**, 31,250 labeled normalized epochs | Recorded indoor/outdoor scene context; IOD classification only | Normalized epoch profiles are not raw mobile workout input |
| ADVIO | **8 routes**, 1,619 labeled normalized epochs | Existing route-context indoor/outdoor labels; scoped IOD diagnostics | Doorways are not independently timed source-switch events |

**Unit caution:** 203 tracks + 10 phone windows + 14 paired tier views + 88 windows + 85 recordings + 52 recordings + 8 routes are **different denominators**. Do not add them and label the sum “independent sessions.” Counts here describe locally verified admissible analysis units, before any new model scoring. The 27-entry registry records all other historical groups as `PRESENT_UNVERIFIED` or `NOT_LOCATED`; no extra READY claims follow from an old report or a nonempty directory.

The existing Caramaschi audit reuses `tooling/verification/integrated_benchmark/dataset.py`; cycling reuses `multisport.py` and the checked-in publisher member receipt. SHL reuse follows its original 54 shard and 88 window manifest. These are **not** newly invented adapters and they retain historical exposure flags.

### Acquisitions and candidate triage

Actual publisher metadata was retrieved successfully for **IPIN 2021 Track 3, IPIN 2023 Track 3, IPIN 2025 Track 3, IDOL CMU and Tampere/Nantes 2024**. Zenodo reported open **CC BY 4.0** records with ZIP byte lengths and MD5 checksums. Their data files were **not** acquired or normalized in that metadata-only run; preserve `candidate_unassigned`. The Nantes archive is approximately **5.6 GB**, so acquisition is not warranted merely to increase dataset count. Sparse IPIN checkpoints cannot be treated as continuous distance truth; IDOL is indoor-only.

**ExtraSensory** (official UCSD website) adds Android/iOS classification diversity. Its author-provided features/labels ZIP and cross-validation-fold ZIP have publisher lengths **225,374,973 bytes** and **10,803 bytes** respectively. The publisher does not advertise a cryptographic file digest with these URLs. The downloader records observed SHA-256 and ZIP CRC when local bytes are complete, while retaining a distinct `publisher_sha256: null` and **unverified redistribution rights**. ExtraSensory context reports are minute-scale and participant self-reported: suitable for a scoped development cross-platform IOD experiment **after** matching labels, actual sensor-feature coverage, participant grouping and rights; unsuitable as a timestamped source-switch ground truth or complete native workout replay. A complete archive checksum alone never promotes this candidate to READY.

**Not selected for additional bulk downloads now:** WUDataset is primarily inertial-local-trajectory, not GPS/native step; Mobile-GVIO and IPIN are mostly navigation/outage stress with unverified exercise transition labels; WeAllWalk is supporting stop/resume; Bike Safe and FitRec lack independently verified reference distance for GPS MAPE; SignAlign comparable phone/reference stream unavailable. Existing Caramaschi + TU Wien + SHL + CIOD/HAR-PMD/ADVIO already provide materially useful development evidence. Any further download needs a demonstrable missing claim, compatible observed features, rights and an independently measured target.

## 2. Dataset Coverage Matrix

| Capability / metric | Scientific dataset support | What the public data **cannot** establish | Required field reference |
|---|---|---|---|
| Indoor/outdoor environment classification; accuracy, macro-F1, class precision/recall | **CIOD**, **HAR-PMD**, **ADVIO** exposed classifier diagnostics; **SHL** on eligible labeled running windows. ExtraSensory candidate for additional Android/iOS participant diversity | A fully synchronous iOS/Android classifier in a live Aetron workout, platform permissions and actual handovers | Independently recorded indoor/outdoor scene labels and device/platform |
| GPS filtering and walking distance; MAE/MAPE | **Caramaschi** measured wheel and **TU Wien Walking** independent phase RTK | Any dataset without independently measured path length; hidden path uncertainty; native step count without real native stream | Calibrated measuring wheel; matched phone GPS/RTK where applicable |
| Walking step count / walking indoor distance | Historic Oxford WPD/Cambridge/PedEval as *unverified* component support; Caramaschi only for wheel distance; no claim of native accuracy from IMU | Native CMPedometer/Android TYPE_STEP_COUNTER correctness, missing channel substitution | Manual step count, wheel distance, platform native counters |
| Running motion/environment | **SHL** labeled windows for environment/motion context; OxIOD present but not promoted | Accurate GPS **running** distance without independent reference; native running steps or indoor running distance | Independently measured running course, counted steps |
| Cycling GPS distance | **TU Wien Cycling** observed phone fixes with independent RTK | Native pedometer extrapolation to cycling; score inflation from correlated tiers | RTK / independently measured cycling route |
| Indoor/outdoor source switching | Some datasets provide scene stress and missing-GNSS traces | **Actual GPS-to-native ownership changes**, exact physical boundary timestamps or switch latency without independent transition labels | Both directions with observer timestamp and source-state log |
| Stillness, restart, sensor interruption | Existing ShakeUnlock/Hervanta/STAGA and gap-stress artifacts as scoped historical diagnostics; do not promote unverified archives | Phone-native background gaps, physical stop-onset or stationary step accuracy | Verified stationary periods, interruptions and resumes |
| Background tracking, live metrics, local storage, cloud synchronization | None of the public source archives validates the complete application | Foreground/background permissions, live UI latency, persistence and sync consistency | Instrumented real devices plus local/cloud reconciliation |

Rows should be excluded from a particular metric when required sensor channels or independent reference are absent. Do not create position accuracy, native step streams, artificial timestamps or environment labels. Environment labels must remain **evaluator-only**, not part of the engine input. No GPS-vs-GPS self-validation.

## 3. Unified System Benchmark Protocol (preparation only)

1. **Freeze once.** Wait for the selected Aetron core engine, native API contracts and a single coherent versioned configuration to be finished and locked. Record commit SHA, platform, configuration hash, exact software revisions and all parameter provenance. No Benchmark 1A and no paper-by-paper recreation.
2. **Re-use the real adapters.** The existing `tooling/verification/integrated_benchmark/` pipeline provides label-free observed events and separate reference manifests. Use `dataset.py` for Caramaschi, `multisport.py` for TU Wien Cycling and existing SHL/IOD replay utilities as applicable. Normalize only actual documented channels, with original timestamp units, origin, sampling/gap metadata and provenance. Keep reference positions, distance/steps and class labels separate from engine input. Dataset-specific missingness must remain missing.
3. **Preserve split integrity.** Prior `ekf` exposures are **development / diagnostic** by default, including near-duplicate windows, phase/code reference views and copied blackout tests. Split by participant + device + physical ride/session + source archive identity before fitting. Calibration uses declared development groups only. Protected independent test groups need a disjoint, sealed manifest fixed before opening their inputs; currently **none are approved by this preparation**. Do not use scores to reselect parameters or expose holdouts iteratively.
4. **Replay complete systems.** On eligible observed channels run one frozen Aetron configuration across multiple datasets, with source-availability and coverage accounting. Compare to recorded baseline/GPS-only/native-only where physically supported, with identical replay masks; never synthesize missing native counters or classify with ground-truth feature leakage. No separate WP leaderboard. For a dataset lacking the complete application sensor set, report **component/scoped evaluation**, not a full-system result.
5. **Score using independent references.** Distance absolute error \(\lvert \widehat{d}-d_{ref}\rvert\), MAE as the mean of eligible absolute errors, MAPE as \(100\,\mathrm{mean}(\lvert\widehat{d}-d_{ref}\rvert /d_{ref})\) **only when \(d_{ref}>0\)**. Report measured distance bias and stationary false distance separately; avoid MAPE for zero-distance stationary controls. Step count absolute/relative error only when manually or independently annotated reference counts exist. Environment accuracy, macro-F1 and indoor/outdoor precision/recall use all eligible labeled epochs, class support, unknown/abstention policy and confusion matrices. Transition latency requires a synchronized independent timestamp for the physical boundary; otherwise **unavailable**. Coverage is valid input/output support divided by eligible observed support, with gap and abstention counts.
6. **Aggregate scientifically.** Report per-dataset, per-activity, per-device and per-reference-tier support, metrics and missingness. Macro-average only the **same metric** on compatible, disjoint groups under a common scoring protocol; keep pooled/weighted summaries separately and identify worst-performing datasets and uncertainty. Never sum correlated views as independent sessions. Do not impose >95% accuracy or <5% MAPE as a post-hoc gate; disclose negative findings.
7. **Validate independently in field.** After engine freeze, use calibrated measuring wheel, independently counted steps and observer timestamps on smartphone walking, running, cycling, indoor exercise, both environment crossing directions, weak-GPS outdoor and stillness; instrument background tracking, live metrics, local/cloud persistence. Record phone models, OS, permissions, placement and repeat trials. Field Evaluation is the authoritative whole-app evaluation.

### Reproducible preparation commands

Run on the Aetron checkout, with the existing `ekf` historical store explicitly supplied as an input (never duplicate 26 GB of archives):

```sh
python3 tooling/verification/audit_system_datasets.py \
  --historical-data-root /absolute/path/to/Aetron/tooling/data --update-registry
python3 -m unittest discover -s tooling/verification -p 'test_*system_dataset*.py' -v
python3 -m unittest discover -s tooling/verification -p 'test_provision_system_datasets.py' -v
python3 tooling/verification/provision_system_datasets.py \
  --update-registry \
  --dataset EXTRASENSORY IPIN2021_TRACK3 IDOL_CMU IPIN2023_TRACK3 IPIN2025_TRACK3 TAMPERE_NANTES_2024
```

The local audit receipt goes to `tooling/data/adaptive_tracking_candidates/local_inventory_receipt.json`; metadata/acquisition receipt goes to `provisioning_receipt.json`. Both are **ignored**. `--update-registry` records publisher checksums, observed archive hashes, rights/access status and file sizes in the tracked JSON registry without approving ground truth or independent status. Archive bytes stay under ignored `tooling/data/`. The acquisition CLI only downloads with `--download`; check exact source, terms, existing ignored files and free disk space before choosing a candidate. `--download` performs **acquisition and archive checks**, never dataset approval, independent membership or scoring. One CLI invocation overwrites its earlier receipt, so acquire and verify selected groups together or preserve the ignored run receipt elsewhere for internal custody.

No official System Benchmark, training/calibration, runtime change, or new thesis-grade independent results are claimed in this document. Open field gaps are deliberate; do not prolong public dataset collection once enough scoped background evidence exists.
