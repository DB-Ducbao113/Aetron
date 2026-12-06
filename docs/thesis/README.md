# Aetron thesis — active LaTeX manuscript

Open [main.tex](main.tex) or the compiled [main.pdf](main.pdf). This is the English institutional manuscript selected by the owner. The older `docs/thesis_overleaf` source remains historical.

The research authority is the [current research index](../research/README.md) and [overview](../research/CURRENT_RESEARCH_OVERVIEW.md). The manuscript uses DSRM/FEDS, one Unified Workout Engine and selected frozen runtime `3cbc33331e02c2c84625c2c75f2353250857e62f`. The preserved `9c7800d2` Development Baseline and older same-scorer comparison tables retain their historical scope. Physical Android/iOS Field Evaluation remains NOT_TESTED. [AETRON_FINAL_RESEARCH_REPORT.md](../research/AETRON_FINAL_RESEARCH_REPORT.md) remains supporting cumulative evidence.

From the repository root, run `./docs/thesis/build.sh` with Python 3.12+ and Tectonic 0.17.0. The script checks sealed evidence and numerical tables, compiles, validates citations/references/layout diagnostics and updates `main.pdf`. Its evidence check uses the tracked research artifacts and existing benchmark modules; keep the repository context when using this command.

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
