# Thesis build validation report

Validated on 2026-12-05. The complete reconstructed project is `docs/thesis/` and the supplied artifact is `main.pdf`.

## Document and source identity

| Item | Verified result |
|---|---|
| Report source snapshot | `99f66da380998b7fcf08346125702a367534a8b2` |
| Later governance inspected | `8a4725c8c53cb6b51dd8f01622d9f625aee0adf7`, documentation only, same accepted runtime |
| Runtime described | `5ce3e8404de5d2a4ab85b13097134c138ec90552` |
| Literature publication | `b79b88b4f87b6710094b6bdcd7cf5bd31b7d2092` |
| Initial configuration | `02d353c983696beb4e8750a4ba61508e99232b4a`, runtime `fa735368f82cff585f20645918f6b305e7409467` |
| Full Round1 publication | `d95f3ab424077107ed31ca928ca8996491c81e1c` |
| Compiled PDF | 106 A4 pages, PDF SHA-256 `52e9768330ff34b406ef91df914eb98e36fc69225e1abe24a54fccc79ddcfe00` |
| Manuscript structure | Five chapters, ten appendices, sixteen editable TikZ figures and 37 table environments |
| Citations | 93 cited identities from 164 unique BibTeX entries, IEEE automatic numbering |
| Original report | 54 pages, retained at its existing private source location, SHA-256 `1279396a2a3eb40d5b9d3fe8d09c0d50083cfb1b614724c8baf9616671c89a36` |

Concurrent checkpoint `250ed2f` was inspected after writing. It records further Group B diagnostics and retains the same runtime and open nuisance finding. Its new diagnostic numbers are outside the declared manuscript snapshot.

`review/source_snapshot.json` records checksums for 26 research inputs at the source snapshot. The old Overleaf source and PDF remain historical. The original editable Pre-Thesis source was absent from the inspected original report folder. The maintained institutional LaTeX template supplies the editable formatting baseline.

## Build and static checks

The delivered `build.sh` was executed successfully from the repository. It invokes Tectonic 0.17.0 and the document validator, then copies the complete PDF to `main.pdf`. The bibliography pass used IEEEtran.bst 1.14 with BibTeX 0.99d. The final build exits 0. A second build from a clean Git archive of `0ebce0f` also exited 0 with all 106 pages and all validator checks passing. This verifies that the published source package contains the build entry point and every required input. The validator reports 35 TeX files, 104 unique labels, zero missing input files, zero undefined citations/references, zero duplicate labels/keys, zero TeX or BibTeX errors, zero overfull boxes and zero missing glyphs.

The command for future builds is `./docs/thesis/build.sh`. Build intermediates are locally ignored. `python3 docs/thesis/tools/validate_document.py --build docs/thesis/build` repeats the static and log checks without a measurement experiment. Its actual receipt is `review/document_validation.json`.

The log contains 27 underfull box notices in paragraph wrapping, primarily long bibliography URLs and one appendix heading. These produce whitespace within the line and were visually checked. The installed algorithm2e package also generated 0 invalid-UTF-8 package-source warnings. There were no missing glyphs in the rendered thesis. The warnings are disclosed as retained nonfatal build notices.

## Citation and scientific-source validation

The merged bibliography retains the supplied verified source entries and distinct article/data-deposit identities. A duplicate Haversine entry was consolidated. The original and newer source bibliographies were inspected for unique keys, DOI duplication, title continuity and cited identity. DOI metadata for 49 cited entries was checked online. Crossref resolved 41, DataCite resolved six dataset records, and two Crossref rate-limited items were checked against the primary publisher/author pages. The latter were Gilgen-Ammann et al. (JMIR, DOI10.2196/17118) and Casiez et al. (author page linked to CHI2012). Metadata outcome is recorded in `review/citation_metadata_validation.json`.

The review corrected Robust SmartStep's attribution and verified the INTERLIVE authors against the DOI registry. Platform and engineering citations use official documents or commit-pinned repository records. This combines reused source verification, registry metadata and targeted primary-source checks. It does not claim that every uncited historical bibliography entry or every original study was independently reproduced during writing.

## Page and content inspection

Every final PDF page, 1–106, was rendered and visually inspected using nine numbered contact sheets, with full-page checks on the long heading and architecture/evaluation proof pages. The chapter authors also inspected all their separately rendered chapter pages. PDF text-block geometry was checked on every page and found zero off-page blocks and zero empty pages. Figures, equations, long-table continuations, captions, contents and bibliography were checked for clipping and broken cross-references. The printed institutional format, logo, student, supervisor and degree wording were checked against the original report and existing template.

The scientific review was conducted by an independent agent who did not author the manuscript. Its report is `review/independent_scientific_review.md`. Four findings were corrected and independently rechecked. They concern historical Verisense decisions, Compendium age applicability, Running nuisance-control interpretation and the WP15 foundation taxonomy. The final verdict is APPROVE for the evidence-bounded documentation, with no outstanding manuscript finding. It explicitly preserves the application research limitations.

## Research status and completion boundary

The report retains DEVELOPMENT CANDIDATE — NOT FROZEN. G08 nuisance failure, interim assumptions, missing Running distance truth, native device efficacy and wider energy/context applicability remain open. Benchmark1B is SEALED / NOT EXECUTED and Benchmark2 is NOT TESTED. Formal committee entries and title approval remain pending. The four required companion reports and all manuscript sections are present. No result was invented to populate a missing experiment.

This task executed document builds and source/metadata checks only. It did not execute Benchmark1A, access protected payloads, change application code, change selection locks/parameter registries, deploy, or merge main. Workspace application edits belong to separate work and are excluded from the thesis commit.
