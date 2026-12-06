# Aetron research — authoritative entrypoint

**A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**

This index governs current research status on `research/adaptive-tracking`. Start with the [current overview](CURRENT_RESEARCH_OVERVIEW.md) and [thesis scope](THESIS_SCOPE.md). The sole manuscript is [main.tex](../thesis/main.tex) and [main.pdf](../thesis/main.pdf). Physical Field Evaluation is **NOT_TESTED**.

The consolidation starts at `19b1693e4a12f73963511178a01da72e9276848e`. Its selected runtime is `3cbc33331e02c2c84625c2c75f2353250857e62f`, fingerprint `13d420957df637a8f51167e560721b11d42b9a81174d942309f5a1023b98241b`. Documentation commits are not new runtime identities. No algorithm or parameter changes belong to this consolidation.

| Research area | Current reading | Preserved supporting evidence |
|---|---|---|
| 1. Research Scope and Requirements | [Scope](THESIS_SCOPE.md); [overview](CURRENT_RESEARCH_OVERVIEW.md) | [All 32 requirements, 24 software-verified](FUNCTIONAL_REQUIREMENT_AND_PERFORMANCE_COVERAGE.md) |
| 2. Research Methodology | [Overview: DSRM + FEDS](CURRENT_RESEARCH_OVERVIEW.md#methodology-and-development) | [Methodology and original decisions](AETRON_FINAL_RESEARCH_REPORT.md#2-research-methodology-dsrm-and-feds); manuscript Chapter 1 |
| 3. Literature Review and Scientific References | [Algorithm and code map](ALGORITHM_AND_CODE_MAP.md) | [Reference-performance comparability](SCIENTIFIC_REFERENCE_PERFORMANCE_MATRIX.md); [citation verification](SCIENTIFIC_CITATION_VERIFICATION_REPORT.md); [bibliography](../thesis/references.bib) |
| 4. System Design and Selected Algorithms | [Algorithm and code map](ALGORITHM_AND_CODE_MAP.md); [walkthrough](../defense/CODE_WALKTHROUGH.md) | [Frozen configuration](FINAL_CONFIGURATION_REGISTRY_20261206.json); [source freeze](FINAL_ENGINE_FREEZE.json); [architecture source](FINAL_TRACKING_ARCHITECTURE.md) |
| 5. Iterative Development and Formative Evaluation | [Overview](CURRENT_RESEARCH_OVERVIEW.md#methodology-and-development) | [D1/H1 accepted, H2 rejected](ITERATIVE_REFINEMENT_LOG_20261206.md); [scientific dispositions](consolidation/SCIENTIFIC_DISPOSITIONS.md) |
| 6. Quality-Aware System Benchmark | [Consolidated results](../defense/RESULTS_SUMMARY.md) | [Frozen report](FINAL_SYSTEM_BENCHMARK_QUALITY_AWARE_20261206.md); [full distributions](QUALITY_AWARE_FROZEN_ENDPOINT_TABLES_20261206.md); [protocol](QUALITY_AWARE_SYSTEM_BENCHMARK_PROTOCOL.md); [compatibility](DATASET_COMPATIBILITY_AND_QUALITY_REGISTRY.md) |
| 7. Physical Field Evaluation | [Remaining checklist](../defense/PHYSICAL_FIELD_EVALUATION_CHECKLIST.md) | [Active collection protocol](ADAPTIVE_FIELD_EVALUATION.md); [build receipt](QUALITY_AWARE_FIELD_BUILD_RECEIPT_20261206.json); [pending manuscript results](../thesis/THESIS_PENDING_RESULTS_REGISTER.md) |
| 8. Research Limitations | [Overview limitations](CURRENT_RESEARCH_OVERVIEW.md#limitations-and-remaining-work); [defense answers](../defense/DEFENSE_QA.md) | Endpoint-specific unsupported statuses and original negative findings remain in receipts |
| 9. Reproducibility and Evidence | [Preservation and archive manifest](consolidation/ARCHIVAL_MANIFEST.md); [verification report](consolidation/FINAL_VERIFICATION_REPORT.md) | [Artifact manifest](consolidation/ARTIFACT_MANIFEST.csv); [branch inventory](consolidation/REPOSITORY_INVENTORY.md); sealed archives in their original paths |

The [defense package](../defense/RESEARCH_SUMMARY.md) contains the summary, algorithm explanations, results, committee Q&A, code walkthrough and field checklist. It explains the same artifact and evidence as the manuscript; it is not another thesis manuscript.

## Authority and historical interpretation

Use this index and its current overview for present-tense status. Use immutable receipts for numbers and provenance. The frozen Development Baseline is `9c7800d2e77475b801787752f089a97a8a2af6f7`; it must not be presented as the current selected runtime. Earlier reports may use “current” relative to their own checkpoint. Their original bytes are retained because archives, citations or integrity checks bind them. The [historical index](consolidation/HISTORICAL_INDEX.md) identifies these documents rather than editing sealed evidence.

`docs/thesis_overleaf`, older scientific presentations, Bayesian/AEKF selection plans and Benchmark 1A/1B searches are historical. They cannot override current runtime selection or replace current evaluation results. Original negative results, unsuccessful experiments and decisions remain accessible through exact Git references and the manifest. No remote branch deletion, production merge or deployment is part of this checkpoint.
