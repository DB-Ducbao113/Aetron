# Thesis build and evidence validation — 5 December 2026

The user selected `docs/thesis` for the final architecture / DSRM-FEDS rewrite. The institutional template was imported from tracked `origin/ekf` into an isolated worktree. The research base is `74b190edf61bbd0d5612387dfbf68cede61d1efa`; the scored runtime is `f89db54fa75b651a094cb88951e5a23ed83c3d37`. Application source, production data, `main`, `ekf`, the older Overleaf source and unrelated working changes were not edited by this task.

## Executed document checks

| Check | Actual outcome |
|---|---|
| `./docs/thesis/build.sh`, Tectonic 0.17.0 | Exit 0; complete 57-page A4 PDF |
| Document source/build validator | PASS: 5 chapters, 10 appendices, 3 editable figures, 18 table environments |
| Bibliography and cross-references | 47 cited identities, 49 labels; zero undefined citations/references, duplicate labels/keys or missing inputs |
| TeX/BibTeX and layout logs | Zero errors, overfull boxes or missing glyphs |
| `python3 docs/thesis/tools/check_evidence.py` | PASS: 30 source-file digests, original final/PRE seals and 5 exact evidence-derived tables |
| Published machine summary versus thesis | Final summary, PRE summary and matched comparison all exactly equal |
| PDF text-block geometry | Zero off-page blocks; zero empty pages |
| `git diff --check` | Exit 0 before staging; staged check repeated before publication |

Final PDF SHA-256: `9f0a899d5a9c0a50e3088a54e350743bdfd309968b2b8da0b8f47ccec2b4936d`.

The final log retains 25 nonfatal underfull-box notices, primarily bibliography URL wrapping. Initial authoring builds exposed a generated table/input alignment error and line/table overflow. Those issues were corrected before the accepted final build. A later long execution SHA also exposed an overfull line and was reformatted. No failed build is represented as the final result.

Actual final build log: `/private/tmp/aetron-thesis-rewrite-build.log`. Machine receipts are [document validation](review/document_validation.json), [evidence validation](review/evidence_validation.json), [PDF geometry](review/pdf_geometry_validation.json), [source snapshot](review/source_snapshot.json) and [benchmark snapshot](review/benchmark_snapshot.json).

## Content and visual verification

The rewrite covers the final directive's nineteen content requirements through five chapters and ten appendices; the [claim matrix](THESIS_CLAIM_TRACEABILITY_MATRIX.md) records the mapping. All pages were inspected on seven contact sheets, with full-size checks of numeric tables, source-ownership diagram, code-map continuation and appendix pagination. The final pagination changes were rechecked on the affected pages. Local inspection artifacts remain at `/private/tmp/aetron-thesis-visual-final-20261205`.

New methodological/selected-method citations were checked against primary publisher pages and Crossref metadata. The [citation receipt](review/citation_metadata_validation.json) states the exact scope. Retained uncited historical bibliography entries are not claimed newly revalidated. This is an author documentation check, not an independent scientific-review approval.

## Experimental scope and remaining work

This task inspected and recomputed descriptive tables from sealed outputs; it did not rerun sensor inference or collect physical results. Original software counts and build outcomes in the thesis are attributed to their actual author receipts and revisions, with skips and earlier failures retained. Execution scoring and the later comparison-presentation correction keep their separate hashes.

The final public corpus remains EXPOSED_DEVELOPMENT. The classifier's complete abstention, Walking undercounts, stationary regression and unsupported Running/indoor/physical endpoints remain disclosed. Primary Android/iOS Field Evaluation and required physical calibration are NOT_TESTED. No production merge or deployment is performed. See the [pending register](THESIS_PENDING_RESULTS_REGISTER.md).
