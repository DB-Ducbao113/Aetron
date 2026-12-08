# Thesis build and evidence validation

## Historical build — 6 December 2026

The following 74- and 78-page receipts describe earlier manuscripts, not the current PDF. Current release results are recorded at the end.

The approved title is **A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**. The corrected manuscript follows one adaptive engine and DSRM/FEDS. Research authority: `c41b8401d58ae259e3bb3544ec83358e9e83e2e9`; frozen/scored runtime: `9c7800d2e77475b801787752f089a97a8a2af6f7`. Previous manuscript `128b2e70` remains in Git. Work used an isolated research worktree; `main`, `ekf`, production data, the older Overleaf source and unrelated local files were preserved.

## Executed checks

| Check | Actual outcome |
|---|---|
| `./docs/thesis/build.sh`, Tectonic 0.17.0 | Exit 0; complete **74-page A4 PDF** |
| Source/build validation | PASS: 5 chapters, 10 appendices, 3 editable figures, 21 table environments |
| Citations and references | 53 cited keys, 60 labels; zero undefined citations/references, duplicate bibliography keys/labels or missing inputs |
| TeX/BibTeX/layout | 0 errors, 0 overfull boxes, 0 missing glyphs |
| Evidence guard | PASS: 68 inspected source digests, 363 frozen runtime sources, frozen manifests/scorer and 40 Git-resolving evidence links |
| Concrete original seals | Both full runs require exactly15 hashed artifacts plus each seal; comparison exactly8 plus its seal. Every digest and archive identity verified |
| Numerical tables | Six exact rounded tables match the recomputed candidate, baseline and comparison summaries; status and unsupported partitions retained |
| Seal negative controls | Valid roster accepted; empty, omitted-run, altered-digest and extra-unsealed-artifact controls rejected |
| Local Markdown links / publication diff | 267 local targets resolve; staged diff check exits 0 |
| PDF metadata/geometry | Exact approved title; 0 empty pages and0 off-page text blocks |
| Visual review | Four complete contact sheets; detailed cover/Abstract, all three figures, error/confusion/comparison/support tables, parameter appendix and full-identity appendix checked |

PDF SHA-256: `337c371adb4ff22383f86cd366b543bf0f19aa9961b250fe82f7a8aad5e800c6`.

The final log retains **30 nonfatal underfull-box notices** (mostly bibliography URL wrapping) and **3 invalid-UTF8 notices in the inherited algorithm2e package**. There are no missing-glyph, undefined-reference or overflow errors in the accepted PDF. Draft overflow from a long source digest was corrected before this accepted build; earlier stale-evidence rejection is not represented as a passing corrected build.

Build log: `/private/tmp/aetron-thesis-correction-final-build.log`. Visual artifacts: `/private/tmp/aetron-thesis-correction-final-visual-20261206`. Machine receipts: document and evidence receipts (historical versions in Git; current receipts are linked below), [geometry](review/pdf_geometry_validation.json), [seal controls](review/seal_guard_validation.json), [source snapshot](review/source_snapshot.json), [benchmark snapshot](review/benchmark_snapshot.json) and [citation scope](review/citation_metadata_validation.json). The build command now saves fresh evidence/document receipts and stops before replacing main.pdf if a gate fails.

## Experiment and review identities

Candidate `run-20261205T170834Z-2e356730a37e` and baseline `run-20261205T172300Z-aebdc2220382` were fully executed from this thesis worktree using the unchanged selected engine and existing runner. Each covers 914 source views and 6398 module attempts: 1328 EVALUATED, 5070 NOT_SUPPORTED, 0 failures/unavailable. The committed comparison archive is `compare-20261205T172318Z-e39fb5dcb466`, recomputed independently from the same runs and exactly equal to the thesis comparison. Each pair has 414 commonly evaluated non-coverage outputs. Prior interrupted 245/180-unit logs are not used as completed results.

The [published numerical closure](https://github.com/DB-Ducbao113/Aetron/blob/c41b8401d58ae259e3bb3544ec83358e9e83e2e9/docs/research/adaptive_closure_review_20261206/06-code-review-numerical-closure.md) independently reconciles the original seals, runtime/manifests, eligibility and arithmetic. That review does not approve this entire manuscript or physical efficacy. The final document guard applies exhaustive seals itself without modifying the frozen scorer. The inherited general reader's permissive seal behavior and null non-distance diagnostic semantics remain disclosed.

Software outcomes retain their actual source-specific receipts: standard Flutter 1122 pass/6 existing skips; Record 29; Deno 187; adaptive Python 33; benchmark Python 106; analyzer 0 issues; identifiable Android and unsigned iOS profile builds. The wider historical external-data attempt retains 27 missing-fixture failures and is not claimed passing. Overlapping suites and host tests are not added into an invented empirical sample count.

## Completion boundary

The unified architecture, equations/provenance/code mapping, source diagrams, six result tables, appendices, comparison and conclusions agree with the corrected freeze. The nineteen report requirements are mapped in [claim traceability](THESIS_CLAIM_TRACEABILITY_MATRIX.md). No standalone Indoor engine or universally mandatory personal calibration is described.

The public corpus is EXPOSED_DEVELOPMENT. Walking MAPE worsens by 2.0017 percentage points; CIOD/HAR-PMD retain complete abstention, pooled Uncertain is 99.8566%, false environmental predictions remain, and 684 source units have unknown credit custody. These limitations and unsupported Running/fallback/transition endpoints are retained. Primary Android/iOS Field Evaluation and optional physical refinements remain NOT_TESTED. No physical result, independent whole-application claim or production deployment was fabricated. See [remaining work](THESIS_PENDING_RESULTS_REGISTER.md).


## Quality-aware continuation build — 6 December 2026

- Runtime3cbc3333; final report checkpoint6995939e. Exact thesis title preserved.
- `docs/thesis/build.sh`: PASS;78pages, 414191bytes.
- PDF SHA-256: `72202a852ef7689fab1be41da781abd81d6d1813d88c6dcc157025c829ecd45f`.
- Six historical tables/source pins plus the current quality table, both quality
  reports and all363frozen source files independently reconciled.
- 196bibliography keys/57cited keys/62labels; no undefined citations/references,
  missing inputs, overfull boxes, missing glyphs, BibTeX or TeX errors.
- Added table and nearby scientific interpretation visually checked on PDFpage50
  (printed49). Existing package-comment UTF-8/underfull warnings remain logged.
- Independent reference_review: APPROVE scoped documentation integrity. Both
  checker gaps were fixed: historical-freeze byte binding and baseline quality
  recomputation from the verified preserved run.
- [Machine build receipt](review/quality_aware_build_validation.json). Physical
  assessment stays NOT_TESTED; iOS signing/provisioning remains externally blocked.

## Current manuscript cleanup — 8 December 2026

The dedicated thesis branch is report/thesis. The pre-condensation manuscript at c5f2526394dadcfa0ed1936b8f18e8493a1cdf7f remains the immutable comparison baseline. The latest cleanup corrects historical configuration wording and parameter attribution in six appendices and two main-chapter paragraphs; it does not alter benchmark tables or the evidence resolver.

The release build exited 0. [Document receipt](review/document_validation.json) and [evidence receipt](review/evidence_validation.json) report 5 chapters, 10 appendices, 23 table environments, 3 editable figures, 49 cited keys and 55 labels; no undefined citations/references, missing inputs, TeX/BibTeX errors, overfull boxes or missing glyphs. The evidence checker verifies 68 historical sources, 363 frozen-runtime sources, six historical numerical tables, the quality-aware table, 45 internal evidence links and 914 quality-aware source units. No historical experiment was rerun.

PDF: 84 pages, SHA-256 5116fbffee226c30a1973cf61c38171554d3773fa18b7b1a648a23480db9b709. All 15 pages whose extracted text changed were inspected at 1.4x; no clipping or blank page was observed. Sparse continuation pages in Appendices B and C remain for later editorial review. All-page visual acceptance remains pending. The full manuscript has not undergone condensation.

Historical benchmark revisions are reachable from advertised GitHub refs. The later Chapter 3 implementation reference b30d0fa2 is presently reachable locally but not from the advertised remote refs inspected; application publication is outside the thesis cleanup. Physical Field Evaluation remains NOT_TESTED.

## Global condensation release — 8 December 2026

Baseline e4ab308a: 84 pages. Final: 56 pages, SHA-256 `bfa18df28e69e4bcb3025f86cb61375876324d3ac67ffd08f97bf8faa4514946`. Release command exited 0. Document receipt: 5 chapters, 4 appendices, 17 table environments, 2 editable figures, 197 bibliography keys, 53 cited keys and 45 labels. No undefined citations/references, duplicate labels/keys, missing inputs, overfull boxes, missing glyphs, TeX or BibTeX errors. Historical evidence receipt: 68 sources, 363 frozen runtime files, 6 historical tables plus 1 quality-aware table, 45 evidence links and 914 quality-aware source units. Seven original numerical table bodies and full captions compare byte-identically after stripping only new optional list-of-tables captions. Evidence resolver, snapshot manifests, bibliography and build script are unchanged.

All 56 final pages covered by individual inspection or exact render identity to an inspected page; see the final section of [visual review](review/ARPS_PDF_VISUAL_REVIEW.md). Full scientific and physical acceptance is not claimed. No application changes or benchmark reruns.

## Field-oriented manuscript checkpoint
Release build exit 0. PDF 59 pages; six editable diagrams, four appendices, 16 table environments, 50 cited keys. Document and historical evidence receipts pass. All seven table files and the evidence checker match a5b80dbe byte-for-byte. All RO/RQ lists match the baseline. Analytical reference script passes (prediction, diagonal and correlated innovation, Walking/Running estimates, sample magnetic variance). Actual Dart and physical outcomes pending. PDF SHA-256: 0eb69d603a5952b7c7166b3006949267fcd3411438c63a8dc5ccbcf232954da8.

## Equation-to-code checkpoint
Release build PASS; PDF 66 pages, 5 chapters, 4 appendices, 6 figures, 16 tables, 50 cited keys and 69 labels. The document validator now recognizes listings-package option labels, retaining duplicate and unresolved reference checks. Original historical checker and seven table files unchanged. PDF SHA-256 ba87f1df4d94cb88dd3fa6b3d0d84961d9a7b27eb3a60cea0ba95d9b48de3203. Eleven host Dart tests pass; final Record and physical evaluation pending.

## ERD and citation correction
Release PASS; 66 pages, 8 editable figures, 38 cited keys, 71 labels. All seven historical numerical table files unchanged; 45 original internal evidence links verified. No unresolved citations, references, overfull boxes, missing glyphs or project URLs in academic bibliography. PDF SHA-256 ef70a2b61e001b155c9db40815e50e40ea73eca63170da43e916524aa6621532. Scoped visual review of ERDs and bibliography; independent academic/physical review remains pending.

## One-page database checkpoint
Release PASS; 65 pages, six diagrams, four appendices, 38 external cited keys. Database artifact generator checks pass (19 public tables, 174 columns, 18 FKs, eight views and 88 view columns). The Database Design subsection and caption are confined to PDF page 39. No blank pages or overfull boxes. PDF SHA-256: 24f04e08635f4549166a26a4429fe95a6a4bf18ec068ae922ad80180de8cf40b. No new application or field tests.

## Full-attribute ERD checkpoint
Release PASS, 65 pages. One landscape Database Design page (PDF 39); no blank pages. Generator validates 174 public attributes, auth identity, 18 FK endpoints and clear connector routes. Extracted PDF attribute token counts cover all catalog rows. Historical evidence and document checks pass. PDF SHA-256: 415a6ce8a91ad9bbcd3fde9b180d79296bc5cf69b82a3a90afc7365e2ec0eb5e.
