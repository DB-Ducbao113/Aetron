# Thesis build and evidence validation — 6 December 2026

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

Build log: `/private/tmp/aetron-thesis-correction-final-build.log`. Visual artifacts: `/private/tmp/aetron-thesis-correction-final-visual-20261206`. Machine receipts: [document](review/document_validation.json), [evidence](review/evidence_validation.json), [geometry](review/pdf_geometry_validation.json), [seal controls](review/seal_guard_validation.json), [source snapshot](review/source_snapshot.json), [benchmark snapshot](review/benchmark_snapshot.json) and [citation scope](review/citation_metadata_validation.json). The build command now saves fresh evidence/document receipts and stops before replacing main.pdf if a gate fails.

## Experiment and review identities

Candidate `run-20261205T170834Z-2e356730a37e` and baseline `run-20261205T172300Z-aebdc2220382` were fully executed from this thesis worktree using the unchanged selected engine and existing runner. Each covers 914 source views and 6398 module attempts: 1328 EVALUATED, 5070 NOT_SUPPORTED, 0 failures/unavailable. The committed comparison archive is `compare-20261205T172318Z-e39fb5dcb466`, recomputed independently from the same runs and exactly equal to the thesis comparison. Each pair has 414 commonly evaluated non-coverage outputs. Prior interrupted 245/180-unit logs are not used as completed results.

The [published numerical closure](../research/adaptive_closure_review_20261206/06-code-review-numerical-closure.md) independently reconciles the original seals, runtime/manifests, eligibility and arithmetic. That review does not approve this entire manuscript or physical efficacy. The final document guard applies exhaustive seals itself without modifying the frozen scorer. The inherited general reader's permissive seal behavior and null non-distance diagnostic semantics remain disclosed.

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
