# AETRON — UPDATED SCIENTIFIC RESEARCH AND IMPLEMENTATION REQUIREMENTS

## 1. Owner correction

The previous absolute prohibition on parameter adjustment is superseded.

Algorithm adaptation and parameter refinement are permitted when supported by scientific reasoning, controlled experiments and verifiable evidence.

Do not change parameters arbitrarily or optimize solely to achieve a predetermined MAPE target.

The objective is to select and integrate suitable scientific methods, improve them where evidence supports improvement, and document the complete scientific and implementation process.

## 2. Algorithm selection

For each required function, identify approximately two or three suitable candidate methods where available.

Do not conduct unnecessarily extensive candidate searches.

Prioritize original scientific publications that provide:

- Mathematical foundations.
- Complete algorithms or implementation procedures.
- Parameter definitions.
- Experimental validation.
- Comparisons against alternative methods or baselines.
- Clearly defined limitations and operating conditions.

A single suitable method is acceptable when other candidates are incompatible or unavailable. Standard mathematical definitions and platform APIs do not require artificial competitor comparisons.

Extract existing comparison results from the original publications before conducting new experiments.

Create a literature comparison table:

| WP | Algorithm | Original Publication | Dataset | Ground Truth | Compared Methods | Published Metrics | Published Results | Limitations | Applicability to Aetron |

Clearly distinguish published author results from Aetron experimental results.

Do not directly rank results from incompatible datasets or evaluation protocols.

## 3. Parameter refinement

Three approaches are permitted:

A. Original published parameters.

B. Parameters supported by another compatible scientific publication.

C. Evidence-driven Aetron-specific adaptation.

For approach C, require:

- A clearly diagnosed problem.
- A scientific or engineering justification.
- A documented parameter search range and its rationale.
- A predefined experimental protocol.
- An unchanged baseline.
- Controlled comparisons on matched inputs.
- Separate development-selection and development-validation subsets where feasible.
- Sensitivity analysis.
- Regression and dependency evaluation.
- Reproducible experimental receipts.

Keep Benchmark 1B completely sealed during selection and refinement.

Do not use final physical Benchmark 2 data for tuning while claiming that same data is independent evaluation.

If a published parameter is changed, explicitly label the implementation as an Aetron adaptation.

Do not claim that the adapted method is an exact reproduction of the original publication.

Maintain a parameter history table:

| WP | Algorithm | Parameter | Original Value | Proposed Value | Scientific Rationale | Selection Result | Validation Result | Decision |

Retain unsuccessful experiments and disclose adverse trade-offs.

Do not invent parameter values without a documented experimental rationale.

## 4. Source code traceability — mandatory for every WP

Create a complete mapping between the original scientific method and its Aetron implementation.

For every selected, interim and diagnostic method, record:

1. Original publication, DOI, section and equation.
2. Official author implementation URL, when available.
3. Exact original repository version or commit.
4. Original source file, function and line range.
5. Aetron repository commit.
6. Aetron implementation file, class, function and line range.
7. Runtime entry point.
8. Upstream callers and downstream consumers.
9. Input variables, units and sensor requirements.
10. Output variables and their measurement authority.
11. Original-to-Aetron mathematical mapping.
12. Implementation differences and adaptations.
13. Applicable Walking, Running and Cycling modes.
14. Test files and verification receipts.
15. Integrated benchmark evidence.
16. Runtime classification: canonical, advisory, diagnostic-only or unused.

Use commit-pinned GitHub permalinks for source references.

If author source code is unavailable, explicitly state that the implementation was independently derived from the paper's equations.

Never invent an author repository or imply code was ported from an unavailable implementation.

Verify every file, function and line range against the actual repository.

## 5. Implementation flow

For each WP, provide a readable call-chain diagram:

Sensor input → Caller → Algorithm implementation → Output → Downstream consumer → Final metric.

Explain where the algorithm starts, where it ends, and how the result is used by Aetron.

Separate algorithm implementation from application integration.

Identify whether the method actually executes in the default runtime or exists only as a diagnostic comparator.

## 6. Experimental evaluation

Distinguish:

- Original published benchmark.
- Original-method reproduction.
- Source-to-Dart equivalence testing.
- Component benchmark.
- Benchmark 1A integrated development evaluation.
- Benchmark 1B independent evaluation.
- Benchmark 2 physical application evaluation.

When improving a component, verify both its individual behavior and its effects on the integrated system.

Do not force improvement when no suitable candidate or evidence-supported adaptation exists.

Retain the current selected method with documented limitations in that case.

## 7. Deliverables

Create or update:

- ALGORITHM_SELECTION_COMPARISON.md
- ALGORITHM_PARAMETER_REFINEMENT_REGISTER.md
- ALGORITHM_CODE_TRACEABILITY_MATRIX.md
- CORE_ENGINE_IMPLEMENTATION_FLOW.md
- TARGETED_IMPROVEMENT_REGISTER.md
- ALGORITHM_PARAMETER_REGISTRY.md

Maintain all existing WP selection-history rows.

Apply the updated research requirements to Group D.

For completed Groups A, B and C, consolidate existing scientific evidence and implementation traceability without automatically reopening every selected component.

Reopen a component only when a justified improvement opportunity or verified defect exists.

Coordinate shared documentation ownership with the literature review agent.

Preserve previous commits, original selections, unsuccessful experiments and benchmark receipts.

Benchmark 1B remains SEALED.
Benchmark 2 remains NOT TESTED.

Do not declare a final freeze, merge main or deploy production without owner authorization.

---

## Execution interpretation and checkpoints

Owner instruction received 2026-12-05; this exact request supersedes earlier absolute parameter-change bans. Reproduction preserves source values; changed methods are explicitly Aetron adaptations. Existing A–C selections/history remain closed unless a specific opportunity or defect warrants reopening. Group D receives the updated eligibility/refinement assessment. No release or protected-data authorization is inferred.

1. Publish governing correction and exclusive documentation ownership.
2. Consolidate source comparisons and all-WP source/code/call-chain traceability; verify actual pinned anchors.
3. Apply approaches A/B/C to Group D; execute only a justified predefined experiment, or retain current settings with exact blockers.
4. Verify affected contracts, receipts, history and independent review; publish completed checkpoint(s) on ekf.
