# Aetron thesis — active LaTeX manuscript

Open [main.tex](main.tex) or the compiled [main.pdf](main.pdf). The approved title is **A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**. The active condensed manuscript retains the institutional template and five chapters, with four consolidated appendices (65 PDF pages). The immediate editorial comparison baseline is `e4ab308a` (84 pages).

The implementation reference for Chapter 3 is `b30d0fa25dca7acccea006f5f3394b327b102c78`. Historical corrected and quality-aware computational experiments retain their distinct runtime identities (`9c7800d2` and `3cbc3333`). The November component report remains reported-only. Physical Android/iOS Field Evaluation is NOT_TESTED. See the [evidence ledger](review/ARPS_EVIDENCE_VERSION_LEDGER.md) and [quality gates](review/ARPS_QUALITY_GATES.md).

From this directory, run:

- `./build.sh document`: standalone Tectonic compilation and document validation.
- `./build.sh evidence`: historical evidence and numerical table verification from revision-pinned Git objects.
- `./build.sh release`: both checks, required for a release checkpoint (default).

The evidence resolver materializes the historical research snapshots into temporary isolated directories. It verifies the recorded digests, frozen runtime files, archive seals and numerical results without requiring an application checkout. Use a repository with the necessary historical Git objects; a shallow clone or LaTeX-only export cannot independently verify historical evidence.

For Overleaf, upload `main.tex`, `references.bib`, `chapters/`, `appendices/`, `frontmatter/`, `preamble/`, `figures/` and `tables/`, select XeLaTeX and set `main.tex` as the main document. This document-only build does not replace evidence verification.

The immutable pre-condensation comparison checkpoint is `c5f2526394dadcfa0ed1936b8f18e8493a1cdf7f` (local tag `archive/20261208/thesis-pre-condensation`). Consult [consolidation record](review/THESIS_CONSOLIDATION.md), [claim traceability](THESIS_CLAIM_TRACEABILITY_MATRIX.md), [pending results](THESIS_PENDING_RESULTS_REGISTER.md), [revision history](THESIS_REVISION_CHANGELOG.md) and [build validation](THESIS_BUILD_VALIDATION_REPORT.md) for subsequent work. Do not treat unsupported results as measured zeros or exposed public replay as independent validation.

The active evaluation prioritizes equation-to-code verification and independently referenced field trials; the seven historical benchmark tables remain in Appendix B. See [field recording handoff](FIELD_RECORD_HANDOFF.md).

The implementation verification includes 17 exact source excerpts and 11 passing deterministic Dart component tests at b30d0fa2. The final recording build and physical field validation remain pending.

The active 65-page manuscript presents Database Design and its complete key-level ERD on one landscape page. See review/EDITORIAL_CORRECTIVE_ACTIONS.md and review/SUPABASE_ERD_TRACEABILITY.md (under docs/thesis/). External References and project evidence are separate; the latter remains verifiable.

The one-page ERD is generated from the catalog by `python3 tools/generate_database_design.py`. The release build checks generated files for drift. The [full data dictionary](review/SUPABASE_DATA_DICTIONARY.csv), [catalog](review/SUPABASE_SCHEMA_CATALOG.json) and [view dependencies](review/SUPABASE_VIEW_DEPENDENCIES.md) are companion metadata, not additional printed ERD pages.
