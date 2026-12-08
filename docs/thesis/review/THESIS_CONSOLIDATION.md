# Local thesis branch consolidation — 2026-12-08

## Authoritative manuscript and history

- Full manuscript: c5f2526394dadcfa0ed1936b8f18e8493a1cdf7f, 84 pages, original PDF SHA-256 4ec8660cc57b6e41c5ba0adcf5d3ad25d057fbfad6b6afb8441ccb75d198fb0d.
- Retention tag: archive/20261208/thesis-pre-condensation.
- Previous report/thesis tip: c6ab91432a7cf87a700b4b8790e3b1df5d1fcb52, a direct ancestor (seven commits behind the authoritative manuscript). The intended consolidation is a fast-forward, preserving both committed histories.
- Active tracked scope: root README and docs/thesis only. Historical defense and presentation materials remain in the original commit tree; no application source is added.
- Implementation and experimental identities are unchanged. All 19 distinct revision references checked from the internal bibliography and core implementation/benchmark identities are reachable from existing Git refs. The evidence checker and its manifests remain byte-identical.

## Preservation of prior owner work

The previous thesis worktree at /Users/baobungbu/Aetron-thesis contained 37 modified tracked files and 16 untracked nonignored files (no staged changes). A local snapshot commit 12c955a298aba5948c7baf9139b762f44d8b18b8, parent c6ab91432a7cf87a700b4b8790e3b1df5d1fcb52, is retained by archive/20261208/thesis-owner-worktree. All 53 changed/new file contents were verified byte-for-byte against the snapshot. The snapshot used an isolated Git index; the original worktree and index were not changed during backup. Ignored files remain in the original worktree.

A read-only three-way text merge trial detected conflicts in all 15 overlapping modified files:
- docs/thesis/README.md
- docs/thesis/THESIS_CLAIM_TRACEABILITY_MATRIX.md
- docs/thesis/THESIS_PENDING_RESULTS_REGISTER.md
- docs/thesis/appendices/appA_traceability.tex
- docs/thesis/chapters/ch1_introduction.tex
- docs/thesis/chapters/ch2_literature_review.tex
- docs/thesis/chapters/ch3_system_design.tex
- docs/thesis/chapters/ch4_evaluation.tex
- docs/thesis/chapters/ch5_conclusion.tex
- docs/thesis/figures/tikz/fig01_system_architecture.tex
- docs/thesis/frontmatter/abstract.tex
- docs/thesis/references.bib
- docs/thesis/review/document_validation.json
- docs/thesis/review/evidence_validation.json
- docs/thesis/tools/check_evidence.py

No untracked path collides with a tracked path in the authoritative baseline. The older uncommitted draft is preserved separately in its entirety rather than automatically merging conflicting content, unverified receipts or alternate evidence-checker changes into the authoritative 84-page manuscript. It remains available for subsequent explicit editorial review. The original worktree is retained at its previous base, detached when the target branch moves; no owner file is reset, stashed or discarded.

The application worktrees contain unrelated owner changes and remain untouched. In particular, integration/final-system-rc has a divergent history and dirty worktree; retiring it is outside this thesis consolidation and requires a separate application reconciliation. No push, force-push, application merge or deployment is performed.

## Release verification

The release build after removal of non-manuscript directories exited 0. Historical evidence verification: 68 source files, 363 frozen runtime files, six historical numerical tables, one quality-aware table, 45 internal evidence links, 914 quality-aware source units. Document validation passed with no undefined references/citations, duplicate labels, missing inputs, overfull boxes, missing glyphs or bibliography errors.

The rebuilt PDF contains 84 pages, SHA-256 9761a05b14164f05d1877596b37165eaf6db5a2400333e0766f2d8831a1750aa. All 84 pages matched the original PDF in extracted text, page dimensions and raster pixels at 1x using PyMuPDF. The rebuilt file remains in the ignored build directory; the tracked main.pdf retains the original authoritative bytes and SHA-256, rather than introducing a binary-only change. This is regression comparison, not a new full-document visual acceptance review. No LaTeX, bibliography, table, figure or evidence-checker source has changed in this consolidation.
