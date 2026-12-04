# AETRON Benchmark Atlas audit

Audit date 2 December 2026. The offline atlas contains **3,452 records across 1,153 groups**. Its registry references **94 pinned Git artifact identities**. **152** values are explicitly unavailable. The four Atlas files sit alongside the existing scientific report on the dedicated `research/scientific-benchmark-atlas` branch.

## Source scope

The synthesis covers P0–P7, the WP01–WP16 results and targeted receipts, the scientific citation application matrix, the original 257-entry presentation registry, application-level validation, V2 Locomotion Recognition, and independent verification. The atlas reads committed results alongside 6 separately identified local-only application evidence records. The evidence hashes for the two underlying local sources are recorded below.

| Snapshot | Pin |
|---|---|
| Presentation | [`99111ea556252299bcbfb56d269d7ff82333cb72`](https://github.com/DB-Ducbao113/Aetron/commit/99111ea556252299bcbfb56d269d7ff82333cb72) |
| V2 closure | [`45ebdbe9aff1e3f9e7444590cd478f6b4b8d8d73`](https://github.com/DB-Ducbao113/Aetron/commit/45ebdbe9aff1e3f9e7444590cd478f6b4b8d8d73) |
| V2 final decision | [`59305e69887c4fe40c1d9ebf39cabcfac0e6b60a`](https://github.com/DB-Ducbao113/Aetron/commit/59305e69887c4fe40c1d9ebf39cabcfac0e6b60a) |
| Application validation | [`386ec79f3247fd1668f37c95d7a8ff8d40896b8b`](https://github.com/DB-Ducbao113/Aetron/commit/386ec79f3247fd1668f37c95d7a8ff8d40896b8b) |
| Independent verification | [`5cfbbacbc699a59643e5cb94f261e9e337f2b613`](https://github.com/DB-Ducbao113/Aetron/commit/5cfbbacbc699a59643e5cb94f261e9e337f2b613) |
| P7 consolidation | [`7cacb47d26b995acc325deb6ff593d3a51334a59`](https://github.com/DB-Ducbao113/Aetron/commit/7cacb47d26b995acc325deb6ff593d3a51334a59) |
| Accepted governance | [`ca18f524b72b4911fe390758a5cc2c425835e168`](https://github.com/DB-Ducbao113/Aetron/commit/ca18f524b72b4911fe390758a5cc2c425835e168) |
| Frozen runtime | [`6579d87ca5a98b16307905926d09b44c44c75d19`](https://github.com/DB-Ducbao113/Aetron/commit/6579d87ca5a98b16307905926d09b44c44c75d19) |

## Inventory

Counts represent evidence rows. A row may describe a distinct outcome, platform, method, cohort, subgroup, configuration, or status. Each group's numerical table and evidence details use the same records as its figure. CSV exports retain source precision and the underlying implementation-parity counts.

| Area | Groups | Numeric | Status text | Unavailable |
|---|---:|---:|---:|---:|
| A · GNSS & Trajectories | 193 | 678 | 1 | 8 |
| B · Walking Step Counting | 25 | 60 | 0 | 2 |
| C · False Motion Rejection | 79 | 274 | 0 | 4 |
| D · Running Step Counting | 63 | 187 | 1 | 0 |
| E · Cadence Estimation | 53 | 155 | 0 | 4 |
| F · Step Length Estimation | 50 | 141 | 0 | 0 |
| G · Indoor–Outdoor Detection | 389 | 1244 | 0 | 83 |
| H · Auto-Pause & Motion State | 51 | 111 | 1 | 1 |
| I · GNSS Outage & Sensor Fusion | 70 | 159 | 2 | 19 |
| J · Calories & Workout Metrics | 81 | 168 | 0 | 3 |
| K · Persistence & Synchronization | 42 | 55 | 0 | 3 |
| L · Application-Level Validation | 57 | 59 | 4 | 25 |

The registry's `original_registry_crosswalk` resolves all 257 original identifiers. 75 map to equivalent source-level benchmark rows. Remaining indexed records retain legacy results or context with their pinned source, including reported parameter settings, acceptance and release statuses, and endpoints whose source-arm equivalence remains unresolved. Exact repetitions within a protocol are collapsed. Original versus adapted conditions, distinct sensor masks and cohorts, and support-specific results retain separate identities.

## Review by evidence family

### GNSS, Auto-Pause and outage coverage

The trajectory review contributed 779 cohort or configuration records in 200 compatible metric groups, including 19 unavailable values. All 24 distinct commit-and-artifact references resolved through Git. Each group had one metric, unit and direction.

| Section | Rows | Groups | Included evidence |
|---|---:|---:|---|
| A · GNSS and trajectory | 538 | 131 | P01–P03 field and geometry fixtures, TU Wien full and common masks, PedROAM, SnapperGPS, Hervanta, Seattle, WP02/03 single omissions, WP04 Cartesian and shared-admission factorials, WP05 route ownership and synthetic following-leg tests, WP06 masked spline comparisons, Mohamed–Schwarz original study |
| H · Auto-Pause | 94 | 32 | Published Spang Table 1, pre- and post-merge author replay, historical offline and causal STAGA comparators, fixed STOP/TRIP assessment and the C01 Record host timing counterexample |
| I · GNSS outages | 147 | 37 | Position hold, constant velocity, scalar steps, inherited and gyro-assisted heading, historical and fixed ULISS initializers, 28 offered versus 27 common gaps, adverse sessions, two participant groups, H3/H4 paired-gap arithmetic and the corrected TU Wien speed proxy |

**Primary and reconciled evidence.** WP02/03/04/05/06/12/14 machine outputs supply the current replay precision and scopes. P7 independent arithmetic at `5cfbbacbc699a59643e5cb94f261e9e337f2b613` supplies paired-gap signs and participant strata. Historical reports retain their displayed precision when the primary raw manifest is unavailable. Fixed ablation repeats of the same anchor arm, WP04/WP05 duplicate position results, and historical STAGA causal rows identical to the later fixed run are counted once. Historical wrapper, raw-component, corrected and interpolated outputs use their own protocols. Each linked result blob retains its full individual routes, trial rows, timestamp traces or per-gap records when present.

**Source reconciliation.** SnapperGPS is dedicated receiver data. Its documented CEP50 and CEP68 masks differ. Independent P7 verification found a local manifest checksum mismatch with the historical source. Supplemental PCHIP RMSEs are explicitly attributed to that alternate manifest. In the original Spang PDF, Table 1 reports F1 of .948, .933, .971 and .975 on 122,808 offered samples with 78,900 diary STOP samples. Published and replay results use distinct cards. [Spang Table 1](https://isprs-archives.copernicus.org/articles/XLVIII-4-W1-2022/435/2022/isprs-archives-XLVIII-4-W1-2022-435-2022.pdf)

**Gaps and exclusions.** An isolated Fixed-Alpha Pure measurement could not be located in committed records. Fixed-Alpha Full includes confidence bands, turn boost and wrapper behavior. Independent Running GNSS ground truth, protected position evidence, physical pause latency, original Yang flight and Rehman shared-posterior reproduction, independently timed exercise stops and per-method measure-versus-prediction coverage remain unavailable. Three Cycling interpolation route tests failed for empty support. A leaked historical TU Wien PDR proxy is identified as invalidated. Field capture path lengths lack a surveyed distance criterion. Synthetic stadium geometry is separate from Running efficacy. Physical phone and hosted worker behavior remain outside all local replay claims.

**Independent cross-checks.** A separate reviewer resolved 359 A/H/I numeric paths to committed source values. The trajectory reviewer independently resolved 78 V2 Walking numeric fields at closure `45ebdbe9aff1e3f9e7444590cd478f6b4b8d8d73`, checking declared ratio, rate, time and distance unit conversions. No discrepancies were found. This included both shake postures, genuine Walking MAE and the 833 / 720 / 614 / 612 step totals on 52 qualified bouts across seven recordings. All seven committed worker receipts were inspected. Each of the five positive local distances became zero under the no-raw-interval condition.

### Walking, Running, false motion, cadence and length

The locomotion extraction contains 789 endpoint records in 231 single-metric chart groups. The audit checked each unique Git object with `git cat-file -e <commit>:<path>`. Every group had a single unit, metric, direction and report section. Each algorithm/cohort pair occurred once within its group.

| Record family | Included support and reconciliation |
|---|---|
| WP-07 | Recomputed count MAE, signed error and exact author/Dart agreement from 509 committed per-record outputs for Oxford WPD, Cambridge, local PedEval and standing ShakeUnlock. The adapter and core have distinct evidence boundaries. The published visual comparison comprised 167 comparisons in 107 people. |
| WP-08/09 | Table 5 and workbook labels on 25 free-hand, 25 constrained, five flat-running and five slow-walking trials. Includes shipping/offline Xu, historical mixed dispatch, Oxford, fixed grid, four isolated factors, streaming fixed cap and noise contrast. Joined the later contrast result from `76c3c2ff22f06498e0ab6ab12fb94dfaad216d4e`. Includes the 107-false-step stock control, 290 sitting and 290 standing shake trials, historical StepMotionGate variants and 19 HAPT traces from nine people. |
| WP-10 | ULISS 1,502 matched strides across six tracks, individual track results, direct Oxford windows and service-based interval comparators, historical 3/6/10-second PedEval and OxWalk annotation replays, stop decay, variability and coverage. Preserved 5.93 s decay for PedEval SemiRegular where the historical summary range missed that cell. Pedometer scalar conversion is synthetic. |
| WP-11 | SLEDataset2 114 sessions/10 people and RBDS 84 trials/28 people. Separate LOSO, subgroup (including normal Walking and 3.5 m/s Running regressions), missing cadence, fixed population length and full-cohort training fits. ULISS measured adverse transfer. Renaudin Table 2 reports route distance under its original study protocol. |
| V2 component | Separate Casado Table 3 and restricted 57-user adaptation. Stage B covers SVM/RF-40/RF-400/Kang on 1,131 offered windows and the 1,037 pure windows. For Kang the committed all-window confusion uses 1,118 classified windows plus 13 unknowns. Activity-level MotionSense counts use candidate-specific windows; no inferred step truth. |
| V2 closure | Used `45ebdbe9aff1e3f9e7444590cd478f6b4b8d8d73` machine outputs plus `59305e69887c4fe40c1d9ebf39cabcfac0e6b60a` decision. Included all-posture and prediction-eligible ShakeUnlock comparisons, fallback, UNKNOWN, 0.70 m accumulated fixture-stride distances, matched genuine development/validation bouts and transition spillover. Included adverse deterministic smoke scenarios, retained as synthetic fixtures. |

Excluded from quantitative bars were unavailable native cadence criterion MAE, physical sensor-to-display latency, real shake-to-Walk recovery, individual step-event recall, protected Z3, original-model P18/DePedo scoring, complete original author reproduction and Running step retention inferred from activity-only labels. V2 smoke outputs indicate only the behavior of a constructed scaffold. The historic six-second-window self-referential PedEval comparison cannot rank windows against an independent cadence criterion. Where retained archival G04 guards or metadata restate a plotted number, the existing registry may supply historical provenance; a guard verdict, parameter, or coverage schedule is not an additional empirical score. Subject/trial event arrays, Monte Carlo intervals and per-row feature hashes remain in the cited source rather than being treated as competing algorithms.

Primary sources inspected include the [Forest Oak visually assessed validation](https://cancer.jmir.org/2023/1/e47646), [Casado Table 3](https://doi.org/10.3390/s20041189), [Xu Table 5](https://doi.org/10.3390/rs14122926), [Kang Tables 4–5](https://doi.org/10.3390/s18010297) and [Renaudin Table 2](https://doi.org/10.3390/s120708507).

### Indoor–outdoor detection

The WP13 machine receipt supplies full-precision platform, sensor-mask, day-flag, activity and class-conditional results. All 64 confusion matrices were reconstructed from 384 cells. Every row sum matched the reported actual-class support. Its matrix columns retain indoor, outdoor and abstained/transition predictions for each actual class. The denominators are labelled epochs, individual truth classes, or predicted classes as appropriate. Macro-F1 has no single numerator. The selected HAR-PMD cohort has 31,250 epochs from 13 people. The older 120-person and 12-person HAR-PMD studies and the 10,400-window and 201,731-epoch CIOD protocols have separate panels. WP13 day/CIOD reappears in the earlier P0 summary. One copy is retained. The ADVIO candidate with identical predictions on full and masked app reports appears once on matched inputs. The app’s full-input result retains its own panel. The targeted GPS-cache receipt records 0/3 baseline versus 3/3 patched conflict fixtures and a broader suite with 14 passed and one optional skip.

Retained methods include the rule baseline, neural A/B/C, C-Mobile, hard and probability-weighted voting, experimental Bayesian fusion, Yoo, the iOS MagIO-inspired MLP/HMM, CAP-ALSTM and its sensor ablations. The CIOD independent report supplies uncapped session failures, including C-Mobile’s 27.6% and 30.4% accuracy on sessions 78 and 82. Original DeepIOD Tables 5–7, MagIO Figure 20 and Bakirtzis Table I are author-protocol references with separate supports. Primary papers were inspected. The original Bakirtzis six overlapping subsets differ from the application’s session split. Source-reported percentages retain their published precision. Exact test-window counts omitted by a source are labelled unknown. DeepIOD did not release weights that establish an exact original replication.

Nantes full-cohort and legacy 6,178-epoch evaluations remain exploratory with the earlier scenario labelling. Later verification restricts source-confirmed scoring to 3,180 outdoor epochs from S1/S4. Synthetic Yoo latency uses 30 scripted epochs. Doorway-level clinical or field accuracy, independent native iOS validation and automatic distance-routing authority remain unavailable. Temporal model execution on retrospective mobile data provides advisory classification evidence only.

### Workout quantities and persistence

WP15 lookup parity spans 35 distinct Compendium codes, 38 rows and 9,000 cross-runtime checks. Host ownership fixtures preserve original and corrected calculations, supported and unknown moving time, moving/elapsed basis, pace and speed readback and missing or partial energy availability. The EC02 receipt identifies corrected runtime `112fcb2d2bdafb3e2bf93f26b1d526d88eae2782`, absent from fetched Git history. The evidence commit resolves, and the claimed runtime is retained separately from the null verified runtime field. In V2 the returned zero-calorie scalar coexists with zero eligible trials. There is no criterion calorimetry comparison. Fixture assertions, computed kcal and physiological validation have separate records.

WP16 retains desktop Isar P95 latency for 100, 1,000 and 3,000 route points, local recovery, acknowledgement and retry checks, source-row preservation and the 23-case canonical path. S1–S6 ran against a temporary real database and mocked transport. EC-P6-03 failed one of seven prospective checks. First-write raw identity makes the reconstructed audit depend on arrival order, 6.67 m versus two 2.22 m legs. An inactive prototype does not authorize a deployment. Six local full-stack SQL suites remained blocked. Actual hosted uploads and physical recovery lack comparable verification.

The V2 worker receipt at `45ebdbe9aff1e3f9e7444590cd478f6b4b8d8d73` contains seven selected local/worker pairs. Five local distances are positive and all five canonical values are zero with an empty GPS/raw interval payload. The later supervisor decision at `59305e69887c4fe40c1d9ebf39cabcfac0e6b60a` confirms seven successful Isar save/close/reopen checks. The counts address two different operations.

### Application-level evidence

The committed AV01–AV07 review, B01 readiness and P8 simulator evidence are retained separately from algorithm scores. SIM-W01 supports observed synthetic Walking behavior, including the permission-dialog blocker, mock-503 conditions, one history row before and after restart, moving/elapsed timing, distance, pace and unavailable calories. The 14 physical F01–F14 scenarios remain NOT TESTED. AV-07 awaits supervisor approval. Running RTK, complete indoor-route distance, physical doorway latency and physiological calorie error lack an eligible criterion. The B03 desktop measurements supply no device profile, CPU, memory, battery or frame statistics.

The source tree contained local application documents absent from every branch. The B02 pilot note (SHA-256 `9b79029a8373a7a7bef86c61691f0d727da07853307db5ac4d9636599400a0ed`) documents an Android debug walkthrough on a Pixel 7 emulator, offline save, reopen, map gestures, inert Calendar navigation and conflicting Analytics counters. Eleven screenshot files existed and the APK SHA-256 matched the note. The runtime is `6579d87ca5a98b16307905926d09b44c44c75d19`; the local note has no evidence commit. Zero independent human forms were received and the pilot supplied no numerical MARS score. The earlier scorecard’s deferred B02 entry describes the human evaluation. Local Windows host-suite results come from `execution_manifest_20261202.json` (SHA-256 `b5920dc0a737ee9d6659a9dae4f4976d259c7033a96327018fb8db57cf3b7457`), including the failed Europe/Vienna timezone-data case. Source hashes let local owners identify these documents even when the public repository cannot serve them.

No participant-level raw tracks, model checkpoints, logs, APKs, screenshots or mirrored primary papers were copied into the atlas. Inputs, test constants, hashes and P0 registry duplicate day outputs are not new benchmark observations. A qualitative test without a count or compatible reference remains a scoped finding. The local aggregate scorecard includes repeated summaries, unsupported thresholds and an unexecuted global score; no aggregate was invented.

### Independent cross-review

A second reader resolved 359 numeric GNSS, Auto-Pause and outage records to the pinned source blobs independently of their builder (169 A, 78 H and 112 I in the initial extraction). Every value agreed after applying the declared fraction-to-percent or count/support conversion. This covered the 27 matched versus 28 offered ULISS gaps, undefined position metrics on the distance-only arm, STAGA transition supports and the four-route cycling phase-only subset. The missing Running trajectory benchmark was flagged; the trajectory extractor added an explicit unavailable record. Final HTML, graph-export and presentation checks are documented separately.


## Cross-cutting limitations and exclusions

- Research disposition follows the approved scope of each experiment. Protected Z3 has empty scored membership. G06 and release remain blocked, G08 remains failed, and P9 remains gated. Device scenarios are **NOT TESTED**. Frozen V1 and V2 candidate decisions follow the signed research snapshots.
- Published and AETRON benchmarks appear in separately identified study protocols. The atlas avoids pooling unrelated cohorts and metrics into an overall score. Missing comparisons use null. Known supported zeros are retained.
- For the false-distance panels, estimated distances accumulate over the 290 replay trials in each posture using the fixture stride. Per-bout step recall and real shake-to-walk recovery have no measured value. Position and error comparisons state matched support separately from offered coverage.
- Configuration manifests, membership digests, raw samples, images of artifacts, and rerun scripts serve as provenance. The atlas transcribes aggregate and subgroup results. Its source links allow inspection of per-observation artifacts and non-flattened intermediate diagnostics. It ran no empirical trials.
- EC02 host ownership receipts name a runtime ref unavailable in reachable Git objects. The 14 affected records keep the claimed ref and pin the evidence itself. Original-paper results unavailable from author code, weights, data or constraints stay scoped to publication or unavailable research evidence.
- The app-validation checkout includes dated B02 and Windows host evidence outside tracked Git history. Their fingerprinted observations are labelled local. No AI or human MARS score, physical-device accuracy, or hosted end-to-end evidence was inferred.

## Verification

- Independent evidence review checked 359 numeric A/H/I source paths, 78 V2 numerical paths, and 416 systems paths against pinned artifacts. Reviewers independently checked the 7 selected persistence cases and 5 positive local distances and verified 64 WP13 confusion matrices against their true-class denominators. The work-package inventory cross-check traced all 23 `WPxx` result or evidence JSON files identified in the V2 tree.
- Registry verification checks each immutable Git object path and runtime commit, legacy crosswalk completeness, homogeneous metric/unit/direction within chart groups, mandatory chart values and denominators, and exact equality of the embedded JSON and external JSON. Static CSV is checked field by field against the JSON.
- Offline Chrome verification exercises all twelve categories, paper search, dataset, activity and role filtering, publication filtering, light and dark themes, expandable sources, full and filtered CSV downloads, standalone SVG export, and A4 print. Checked widths are 1440, 1024, 768, 390 and 320 pixels with no horizontal page overflow. The browser recorded zero HTTP requests and zero JavaScript errors during these checks.
- Visual review used desktop, tablet and phone screenshots and inspected light and dark chart treatments. An independent browser pass checked 16 SVG exports across both themes and the 360 px and 1280 px viewports. The report uses the existing AETRON serif heading, system sans body and navy/teal light and dark palettes. The visual inspector found zero failures and two advisory observations about first-screen density and title size.
