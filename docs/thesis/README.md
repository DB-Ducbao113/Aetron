# Official Aetron thesis

**A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**

The sole English manuscript is [main.tex](main.tex) on `report/thesis`; compiled output is [main.pdf](main.pdf). The institutional template, student, supervisor and logo are retained. Five chapters cover the problem/methodology, synthesized literature, system implementation, evaluation and conclusions.

The evaluated runtime is `3cbc33331e02c2c84625c2c75f2353250857e62f`. Its immutable [freeze](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/FINAL_ENGINE_FREEZE.json) and [final evidence report](https://github.com/DB-Ducbao113/Aetron/blob/6995939ec06e9c94e421622305ccdca07237733c/docs/research/FINAL_SYSTEM_BENCHMARK_QUALITY_AWARE_20261206.md) identify configuration, manifests, scorer and sealed execution. Documentation commits are not runtime commits. Later P01/P02/AEKF defaults at `8a22c0f7` and the post-freeze subscription-order fix are outside this evaluation. `9c7800d2` remains the Development Baseline; older comparison tables are historical appendix evidence.

From the repository root run `./docs/thesis/build.sh` (Python3.12+ and Tectonic). The document-only branch's checker materializes evidence commit6995939e from local Git objects, verifies all frozen source hashes, complete archive seals, original result identities and recomputed tables, then compiles and checks references/layout diagnostics. It fails if evidence objects are missing. A shallow/source-only download may need the pinned Git history fetched before evidence checking. No current application checkout is required and no check is disabled.

For Overleaf, upload main.tex, references.bib and the chapters, appendices, frontmatter, preamble, figures and tables directories; select main.tex and XeLaTeX. The checked tables are source files; the Git evidence audit is run locally before upload. Overleaf cloud execution is separate from a local compatibility build and must not be claimed without an actual run.

Physical Field Evaluation is NOT_TESTED. Chapter4 includes its protocol and ten tables in [physical_field_results.tex](tables/physical_field_results.tex), covering FR-25–FR-32. Trial membership and repetitions must be declared before collection. Use the [claim matrix](THESIS_CLAIM_TRACEABILITY_MATRIX.md), [pending register](THESIS_PENDING_RESULTS_REGISTER.md) and [validation report](THESIS_BUILD_VALIDATION_REPORT.md) when inserting future measured results. Never replace unsupported results with zero or use requirement coverage as accuracy.
