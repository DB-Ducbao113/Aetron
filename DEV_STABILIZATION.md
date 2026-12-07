# Development stabilization — owner decision, 2026-12-07

**Status: functional QA paused; code stabilization only; not release-ready.**

The sole active integration branch for subsequent work is `dev`, based on the reviewed research checkpoint `eccd43e6cee7fc8ec0d92564aa9c8eb4c770f88b`. Local worktree: `/Users/baobungbu/Aetron-dev`. `main` stays production and must not be merged into or deployed without owner approval. Older research branches and dirty worktrees are preserved as evidence. Do not continue parallel development on them. The earlier QA_CONTINUE.md execution mandates are historical and superseded by this owner-requested pause.

## Preserve the baseline

- Preserve all 32 thesis requirements, selected algorithms, System Benchmark receipts and scientific parameter provenance. Do not redesign tracking or add features.
- Last official lab ledger: 251/277 executed (247 PASS, 4 FAIL, 1 BLOCKED, 25 NOT_TESTED); 30 pairs require action. Physical device pairs: 16 NOT_TESTED.
- Latest reported standard Flutter baseline: 1233 PASS, 6 SKIP, 0 FAIL; analyzer 0; Deno 100 PASS; System Benchmark contracts 122 PASS. These are prior receipts, not a fresh validation of a refactored build.
- QA-001 remains open; experimental Anti-Shake candidates are not accepted. Preserve them outside the active runtime. QA-018/019/020 native limitations remain in the defect records.
- Preserve unrelated uncommitted edits; do not automatically cherry-pick candidate patches, discard worktrees or rewrite Git history.

## Clean-code work

1. Inventory active entrypoints and actual runtime dependencies in Flutter, native iOS/Android and backend. Identify selected methods versus historical prototypes. Use imports, symbol references, platform registration, generated code and benchmark consumers, not filename-based assumptions.
2. Re-run the formatter inspection after dependency resolution; the initial read-only inspection flagged 22 of 53 changed Dart files and emitted package-resolution warnings before pub get. Standardize touched source with the repository SDK. Keep generated code and lockfiles consistent.
3. Review large providers and services for single responsibility, duplicated logic, unused imports/dead paths, error handling, lifecycle, data ownership and cancellation. Refactor narrowly with explicit before/after contracts. No speculative abstraction, wholesale rewrite, threshold tuning or new dependency upgrades.
4. Keep historical algorithms required by reproducible experiments in an explicitly designated research/test boundary. Only remove or relocate implementations after dependency verification. Do not remove negative evidence.
5. Keep the working tree clean; commit coherent changes in dev only. Use temporary isolated worktrees if necessary, then remove them only after verifying that their unique work is safely preserved. Branch deletion, tag replacement and destructive cleanup require a separately reviewed plan.
6. Use static inspection, formatting, analyzer and diff checks during the pause. Do not resume manual QA, full regression suites, scientific re-benchmarking, simulator runs, physical testing or deployment until the owner resumes testing.

## Handoff and release gate

Report exact commits and changed files, any behavior-affecting risks, remaining legacy dependencies, static check results and the final clean-tree status. Carry forward the existing QA ledger without marking new passes. After owner approval to resume QA, validate the actual dev commit, rerun affected benchmark endpoints when measurement behavior changes, complete outstanding functional/native/physical evaluation, and obtain approval before opening or merging a production PR. No force pushes, production writes or personal device installation.

