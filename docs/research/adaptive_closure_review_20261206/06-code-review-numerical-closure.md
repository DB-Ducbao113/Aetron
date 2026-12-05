# Independent paired numerical closure review — APPROVE

Reviewed 2026-12-05T17:26:46.499879+00:00. Independent reviewer: separate agent from the runtime, scorer, root summary and documentation authors. Reviewer made no primary source edits, commits, pushes, downloads, process termination or benchmark reruns.

## Scope and verdict

**APPROVE** the completed scoped exposed-development host evaluation, sealed comparison, derived numerical reporting and reviewed documentation checkpoint. **No blocker remains in this scope.** This does not approve physical accuracy, an independent holdout claim, scientific superiority, default reselection, production acceptance, iOS installation, backend deployment or a merge to main/ekf.

Reviewed the diff based on `635785cc6e697d87a9f5515d248506cdbb69b005`, four new report/JSON artifacts, two new archives and the previously published candidate archive. Exact eighteen reviewed file hashes are in `reviewed_source_sha256_numerical_closure.json`. The new numerical report, master/status/handoff, method/architecture/parameter links, field-current-build wording and evidence README were read against the actual artifacts. The upcoming link to this review is intentionally resolved by root copying this file before publication.

- Candidate: `run-20261205T170834Z-2e356730a37e`, runtime `9c7800d2e77475b801787752f089a97a8a2af6f7`.
- Baseline: `run-20261205T172300Z-aebdc2220382`, runtime `74b190edf61bbd0d5612387dfbf68cede61d1efa`.
- Comparison: `compare-20261205T172318Z-e39fb5dcb466`.

## Stage 1 — spec and evidence compliance: PASS

**Design and source identity.** The existing benchmark is reused without algorithm/parameter/admission/scorer changes. All 363 frozen runtime file hashes were independently verified in both executing/review checkouts before reuse and rechecked after execution. Fingerprint `6ea955c114024ef9bb8ad93e0b70bad212eea645ffd4a0fb37e44442ff1e76a6`, scorer `263aea9fb5081589f0ffb986c773c0f4f63588080a8bb6b40377f64358aac046`, methodology `82ca242119defba87da15f2aac807379771c64fd5b0045274dd70dc7c453818b` and dataset manifest `d5493c8122b70cd45cd8667885cee51a1548c2c158a8550ece9caaba8ee3d3b8` match. Candidate configuration is `9a3e56be844ace19469139aa276823d1b6be395dbf952ea8ce0521c9526fce65`; baseline configuration is `d9499a984b124f7639635c1c384d695d7412196cfa6a1ae5dc32767e8335486c`. Independently regenerated the historical bridge from the exact checkpoint74 materializer/template; the archive matches after its single provenance comment. Its lack of historical Record ledger is stated.

**Complete sealed executions.** Independently required nonempty exhaustive checksum rosters, including run.json: each run has fifteen hashed artifacts plus its seal; comparison has eight hashed artifacts plus its seal. Every digest matches. Each engine has exactly twelve datasets, 914 source units and 6,398 unique session-module attempts, with one attempt in each of seven modules per source and no invocation limit. Both partitions are exactly 1,328 EVALUATED + 5,070 NOT_SUPPORTED, with zero ENGINE_FAILURE, UNAVAILABLE or NOT_TESTED rows. The 6,398 keys, source/group/reference metadata, row statuses/reasons and dataset audit receipts agree between engines. These are completed separate compatible executions; interrupted logs were not relabeled.

**Eligibility.** Each run evaluates 914 operational coverage rows, 222 outdoor rows, 183 environment rows, six Oxford component-step views and three stationary rows. Five Caramaschi no-GPS and fifty SHL no-eligible-label exclusions remain present. Running outdoor/native-step accuracy, indoor fallback distance, physical crossings and mixed-route distance accuracy remain unsupported. FitRec/Nantes/ULISS contribute coverage diagnostics only. The report does not treat 1,328 evaluated rows as independent accuracy trials or public co-logged hardware counts as live platform-API validity.

**Arithmetic.** Independently recalculated 462 scalar MAE/RMSE/bias/error-array metrics, 366 environment confusion/per-class summaries, 88 dataset/tier scalar tables and the twelve exported metric rows per engine. Independently recomputed all common-support comparison values and matched 414 scored endpoint pairs. No mismatch was found in the sealed results, machine summary, descriptive audit or comparison. Independently checked grouped versus pooled weighting, uncertainty denominators, custody counters and summary-tool source hash.

| Supported common endpoint | Baseline | Candidate | Candidate minus baseline |
|---|---:|---:|---:|
| Outdoor Walking MAPE (%) | 9.529405114808322 | 11.531127277248274 | +2.001722162439952 |
| Outdoor Cycling MAPE (%) | 12.498258776838856 | 12.498258776838854 | -1.7763568394002505e-15 |
| Oxford component-step error (%) | 0.9701609745923566 | 0.9701609745923566 | 0 |
| Group/dataset Macro F1 | 0 | 0.33692978925082623 | +0.33692978925082623 |
| Mean stationary false distance (m) | 2.6758303321196086 | 2.464495050383304 | -0.21133528173630456 |

Walking regression is retained. Cycling's tiny floating-point difference is correctly displayed as 0.0000 in the new human report while exact machine values remain unchanged. Candidate group/dataset accuracy is 28.9305181562%, Uncertain is 70.2678850356%; across 1,508,560 pooled reference epochs, accuracy is 0.1335710877% and Uncertain is 99.8565519436%. ADVIO's fifty outdoor-to-Indoor errors and SHL's eighty-six outdoor-to-Indoor/thirteen indoor-to-Outdoor errors remain exposed. CIOD/HAR-PMD stay fully Uncertain. Per-class undefined precision stays null/NOT_SUPPORTED.

**Custody and archive/build evidence.** Candidate has 58,390 checked credit spans and zero unexplained positive gains. Numeric duplicate custody exists in 230/914 sources with zero known duplicate metres; 684 retain unknown custody. The baseline has no numeric duplicate-custody support. Source-label changes are diagnostics, not physical source correctness. Nantes' two current co-timed gains total 2.1329555475202255 m; historical checkpoint74 retains 2.1321646358673547 m. Neither co-timing alone proves duplicate credit. No backward timestamps or cumulative-distance decreases were recorded.

All archive file rosters and bytes match local sealed artifacts: candidate sixteen files, SHA-256 `850cb7593497f4a7f60bd602a6ce8f6f99c6275737369712bc5fb11e13d5531c`; baseline sixteen files, `ede6798d936171949a1bc596fc08a80b555d9ee76895ba3475f2e5203642e838`; comparison nine files, `61891bcd6528a94eb46eadca3ff49cbfdc2070df9b93c423736e3784620a482b`. Independently rehashed the APK and all 183 iOS bundle files; hashes match the current build receipt. Presence/hashes do not establish physical installation or performance.

## Stage 2 — quality: PASS within reviewed scope

Reviewed complexity, tests, naming, comments and style after compliance. The checkpoint adds documentation and derived evidence, with no new runtime abstraction, dependency, endpoint, permission or data contract. Archive members are safe relative paths; run documents contain no raw coordinate/event arrays or credential keys. The report labels exposed data, development overlap, unsupported endpoints, historical PRE proxy limitations and nonphysical scope. `git diff --check` passed. Historical 27 external-data failures, iOS signing/provisioning and physical NOT_TESTED states remain visible.

Personally reran 41 bounded protocol/summary tests and eleven fresh Record-to-worker canonical tests, all passing. The earlier protocol invocation had six summary passes and one missing-helper import error; corrected PYTHONPATH passed without source changes, and both logs are retained. Root's broader software claims were reconciled to all nine raw log hashes/totals; they were not independently rerun wholesale. Fresh Record exports differ from the frozen eleven-case Record fixtures only in generated UUIDs and measured preprocessing latency. Direct worker tests use empty raw arrays and establish canonical archived-claim preservation, not live queue/HTTP/database integration.

## Pre-existing findings retained and mitigated

- **[SHOULD FIX]** `tooling/verification/integrated_benchmark/system_benchmark/reporting.py:76`: generic read_run accepts missing/empty/incomplete seal manifests and validates only listed artifacts. An unchecked reader result alone can overstate evidence integrity. Future enforcement should require an exhaustive nonempty artifact roster including run.json. For this pair the independent exhaustive checks and byte-identical archive checks provide the required evidence; no frozen source was changed.
- **[SHOULD FIX]** `tooling/verification/integrated_benchmark/system_benchmark/evaluation.py:216`: explicit null distance on non-distance observations increments invalid_distance_n. The candidate has 14,734,073 such diagnostics; this is not evidence of corrupt/negative canonical distance. Future naming/semantics should distinguish absent nonmetric values from malformed numeric distance. The new report explicitly records this limitation; it does not affect the evaluated endpoint arithmetic or justify changing the frozen scorer.

Neither is a remaining blocker for these concrete artifacts under the independently applied mitigations. Do not infer a blanket seal guarantee for other runs or universal no-double-count/physical-ownership accuracy.

## Evidence and handoff

Selected derived evidence: `baseline_seal_grid_audit.json`, `candidate_seal_grid_audit.json`, `paired_independent_arithmetic_audit.json`, `paired_metadata_and_comparison_seal_audit.json`, `published_archive_reconciliation.json`, `final_identity_recheck.json`, `final_receipt_build_hash_reconciliation.json`, `protocol_expected_roster.json`, `initial_identity_observation.json`, and `reviewed_source_sha256_numerical_closure.json`. Prior software/candidate review documents retain their own narrower scopes. Discarded wrong-fixture exploratory comparison is not needed for publication; its correction is recorded in the software review.

Unverified: physical phones/native acquisition accuracy, independently measured wheel/footfall/crossing references, background/lifecycle/sync on devices, real deployed queue/database path, signing/installation, independent whole-application validation and production readiness. No new full benchmark was launched by the reviewer; review used identity-verified sealed existing executions. This closes the requested independent numerical review of supported frozen host evidence only. Physical Field Evaluation remains **NOT_TESTED**.

Root owns copying the review, final JSON/link/freeze checks, commit/push to research/adaptive-tracking and remote ancestry verification. The reviewed base is `635785cc6e697d87a9f5515d248506cdbb69b005`; the final publication SHA must be recorded by root after it exists. Reviewer claims no new publication.
