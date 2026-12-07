# Phase 01 — Functional and Architecture Audit

**Official thesis:** *A Mobile Fitness Tracking Application for Indoor and Outdoor Activities*.

**Audit baseline:** `dev@acd0e2431900ed7a94525ef293946c8971bda105` (7 December 2026). The local `dev` worktree was clean and matched `origin/dev` before documentation changes. The `ekf` worktree contains unrelated uncommitted changes and was left untouched. The locked application checkpoint is `eccd43e6`; no archive branch was merged into `dev`.

## Scope and results

This phase inspects application and native source, locked architecture, scientific provenance, the fixed 32-function research FR set, historical QA and remaining risks. No runtime code, algorithm, parameter, benchmark, full QA test or real-device field experiment was changed or executed.

- **Architecture:** Selected Unified Workout Engine is present through activity-specific GPS services, shared pedestrian arbiter, exclusive distance ledger, local persistence and canonical worker. Indoor/Outdoor/Uncertain are scene/evidence states, and Cycling remains GPS-only. No evidence supports a wholesale rewrite.
- **Scientific provenance:** Caramaschi Walking is an adapted 1D position/velocity Kalman method; Biernacki Running uses adapted two-stage speed IIR coefficients; Cycling uses a causal Lißner/Huber quality subset; native counts use platform sensors; Walking stride uses Pratama; Running stride uses Aetron-fitted RBDS. Environment joint rules are IODetector/SUNS inspired. These are **not** all direct reproductions of the original papers.
- **Requirements:** all original FR-01–FR-32 are mapped in `FUNCTIONAL_TRACEABILITY_MATRIX.md`. The old research coverage report documented 24 software-verified contracts and 8 physical `NOT_TESTED` requirements. They are historical; this static audit does not freshly promote their verification state.
- **Functional features:** recording, lifecycle, authentication, profile, dashboard, History/Details/Analytics, goals, achievements, settings, Isar, Supabase, retry and backend workers have source entrypoints. Calendar date-grid/picker, target choice and durable Program Master completion were not established in source; History may misreport unavailable distance as zero. Their mere presence is not a PASS for real OS/device behavior.
- **QA:** the frozen checkpoint remains **277 lab cases: 251 executed, 247 PASS, 4 FAIL, 1 BLOCKED, 25 NOT_TESTED (90.61% coverage)**, plus **16 physical-device cases NOT_TESTED**. The archive includes later isolated source/native investigations; no new PASS is counted here. QA-001 remains an unsolved native anti-shake truth problem; QA-018 permission return, QA-019 analytics truth and QA-020 owner refresh require discrepancy reconciliation and appropriate native retests. The QA-018 isolated Android6120722 result is provisional. QA-020 archival full-suite run had 2 timing failures despite focused serial rerun passing; it is not a clean system pass. Details in issues register.
- **Additional source-semantic risk:** current Record mode may be set to `indoor` when a native fallback owns metres during an actually Outdoor-labeled GPS outage, so the saved mode field needs contract clarification.
- **New static risk:** cached GPS startup may accept a good-accuracy but stale/future last-known location as initial anchor; timestamp/freshness admission requires targeted reproduction before claiming a confirmed runtime defect.
- **Lifecycle detail:** in-app touch lock does not establish OS lock resilience; current auto-pause behavior is an indicator/speed suppression while session remains active. Five-second crash checkpoints can omit most recent unsaved observations. Real-device permissions/background/recovery remain unverified.
- **Maintainability:** large Record state/controller modules concentrate native streams, timing, metric and remote sync responsibilities. The immediate risk is correctness of async owner, persistence and lifecycle transactions, not cosmetic file-size reduction.

## Evidence and limitations

| Source | Immutable baseline | What it proves / does not prove |
|---|---|---|
| [Current selected dev tree](https://github.com/DB-Ducbao113/Aetron/tree/acd0e2431900ed7a94525ef293946c8971bda105) | `acd0e243` | Source/code presence and frozen interfaces, not physical accuracy |
| [Archived QA defects](https://github.com/DB-Ducbao113/Aetron/blob/b44ff33a40d7ccad9a3f2ab19c8d613b07b1c9f6/docs/qa/pre_field_20261206/DEFECT_DETAILS.md) | `b44ff33a` | Historical reproduced failures, repairs, provisional native receipts; not this audit's fresh QA |
| [Research archive](https://github.com/DB-Ducbao113/Aetron/tree/1aff6754b6fc5ad688a7936dc26b1d4a5d4507bc) | `1aff6754` | Public dataset methodology and results, not real user phone accuracy |
| [Thesis branch](https://github.com/DB-Ducbao113/Aetron/tree/6c44258e5e5cc73a93a5b1b161b2a3d536e1654b) | `6c44258e` | Separate manuscript work; not rewritten during Phase 01 |

The uploaded older pre-thesis PDF has different tracking formulations and numerical defaults. In particular, its confidence-weighted smoothing and fixed height stride coefficients should not be mistaken for current `dev` selections. Source reconciliation is a documentation issue for the designated thesis branch, after functional stabilization.


## Audit procedure and coverage caveats

The lead independently read the dev architecture/algorithm/parameter registries, 32-FR research matrix, Record notifier, raw recording coordinator, repository sync path, Isar-backed cache paths and historical QA defect records pinned to `b44ff33a`. The review is static and source-led. Focused documentation integrity checks checked seven filenames, exact FR count/order, required matrix columns/status labels, relative links and Git whitespace; those checks do **not** execute app behavior.

Three parallel audit workers for provenance, backend and archived QA failed to start owing to worker-session startup timeout; the lead covered those areas directly. The tracking, app/lifecycle and independent reviewer channels were launched separately. Treat any unreturned worker findings as unavailable, not as independent confirmation. Independent reviewer F returned `REQUEST_CHANGES` on the first pass. The lead reconciled its findings: FR-24 importer/tooling scope, requirement-specific source mappings (FR-03–05, FR-19–24, FR-30), missing durable Program Master evidence, QA-018/020 latest provisional receipts, and removal of optional P3 refactoring from the field readiness gate. A subsequent verification of those corrections was requested; do not infer runtime acceptance from document-review status.

## Deliverables

1. [Functional Inventory](FUNCTIONAL_INVENTORY.md)
2. [Functional Traceability Matrix](FUNCTIONAL_TRACEABILITY_MATRIX.md)
3. [Locked Architecture Audit](LOCKED_ARCHITECTURE_AUDIT.md)
4. [Algorithm Provenance Audit](ALGORITHM_PROVENANCE_AUDIT.md)
5. [Outstanding Issues Register](OUTSTANDING_ISSUES_REGISTER.md)
6. [Functional Completion Roadmap](FUNCTIONAL_COMPLETION_ROADMAP.md)
7. This Phase 01 Audit Report

**Phase 02 first task:** QA-020: verify authenticated owner/request generation and deletion/cache refresh serialization on current `dev`, including real Isar/cloud evidence; preserve the existing fix when correct. After that resolve QA-018 start/permission timing and local/offline durability before revisiting measurement accuracy. No automated Phase 02 implementation is authorized by this report.
