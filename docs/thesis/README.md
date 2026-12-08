# Aetron thesis — active LaTeX manuscript

Open [main.tex](main.tex) or the compiled [main.pdf](main.pdf). This is the English institutional manuscript selected by the owner. The older `docs/thesis_overleaf` source remains historical.

The research authority is the [current research index](../research/README.md) and [overview](../research/CURRENT_RESEARCH_OVERVIEW.md). The manuscript uses DSRM/FEDS, one Unified Workout Engine and selected frozen runtime `3cbc33331e02c2c84625c2c75f2353250857e62f`. The preserved `9c7800d2` Development Baseline and older same-scorer comparison tables retain their historical scope. Physical Android/iOS Field Evaluation remains NOT_TESTED. [AETRON_FINAL_RESEARCH_REPORT.md](../research/AETRON_FINAL_RESEARCH_REPORT.md) remains supporting cumulative evidence.

From `docs/thesis`, run `./build.sh document` for an independent Tectonic build and document consistency checks, `./build.sh evidence` for the pinned evidence verification, or `./build.sh release` for both (the default). Evidence verification is intentionally mandatory for release; it is currently blocked in the isolated report worktree because a historical research artifact is absent. The missing dependency is recorded in `review/ARPS_QUALITY_GATES.md` and must be recovered from a verified Aetron revision without merging application source into this branch.

The current isolated ARPS rewrite is based on historical thesis commit `c6ab9143` and retains its established five-chapter narrative, figures, bibliography and institutional format. The new section in Chapter 4 distinguishes the historical frozen benchmark, later product integration and December P02 bearing-ledger candidate. See `review/ARPS_EVIDENCE_VERSION_LEDGER.md` for the verified source/evidence boundary and `review/ARPS_QUALITY_GATES.md` for limitations; document compilation alone does not imply submission readiness.

For Overleaf, upload `main.tex`, `references.bib`, `chapters/`, `appendices/`, `frontmatter/`, `preamble/`, `figures/` and `tables/`, then select XeLaTeX and `main.tex`. The checked-in tables are already generated; Overleaf does not need the Python evidence checker.

Use [claim traceability](THESIS_CLAIM_TRACEABILITY_MATRIX.md), [pending results](THESIS_PENDING_RESULTS_REGISTER.md), [revision history](THESIS_REVISION_CHANGELOG.md) and [build validation](THESIS_BUILD_VALIDATION_REPORT.md) when continuing the thesis. Do not replace unsupported results with zero or describe exposed public replay as independent validation.


## Quality-aware continuation — 6 December 2026

Current selected runtime3cbc3333 and its final914-view replay extend the
preserved9c7800d2 Development Baseline. Chapter4 adds endpoint-specific B01–B06,
fixed Q1–Q4 strata and the bounded D1/H1/H2 results; chapter1/5 retain the practical
application contribution and conditional§21 selection policy. Exact title:
**A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**.
Original six historical tables/source snapshots are checked against immutable
Git/archive evidence. The new quality snapshot independently binds current
source, configuration, registry, final sealed run and the added table. Physical
measurement, iOS provisioning and production acceptance are not implied.
