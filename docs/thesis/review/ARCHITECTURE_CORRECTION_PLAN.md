# Unified adaptive architecture manuscript correction

Current status: computational manuscript revision verified. Earlier initial/draft entries below are a historical work log; the final closure is recorded at the end. Physical Field Evaluation remains unperformed.

Owner directive: THESIS ARCHITECTURE CORRECTION (5 December 2026). Publication target: research/adaptive-tracking. Previous verified manuscript: 128b2e705642396cd75ff90085ec20eb2a75766a. Its PDF and numerical evidence remain preserved in Git history.

## Dependencies and checkpoints

1. Inspect the approved engine correction, actual source wiring, freeze and rerun receipts. A draft may be prepared while these are incomplete; the corrected manuscript is not finalized using the previous f89db54 scores.
2. Rewrite conceptual framing, approved title, Abstract, objectives/questions, selected-method table and Chapter 3. Distinguish Activity (Walking/Running/Cycling), Environment (Indoor/Outdoor/Uncertain) and Distance Source (GPS/Pedometer Fallback/Unavailable). GPS is primary; fallback is conditional on valid support and can occur outdoors. Cycling remains outdoor-only/GPS-only. Preserve DSRM/FEDS.
3. Redraw architecture/arbiter figures and update equations, parameter/code mapping and optional calibration description against the corrected source. No fictional implementation class, default coefficient or missing observation is added.
4. Replace active result tables with sealed corrected-runtime outputs, retaining all support/failure partitions. Reorganize endpoint discussion by activity, environment, switching, fallback and canonical consistency. Diagnose prior complete abstention/zero F1, FitRec rejection, Walking undercount and suspected Nantes duplication using actual trace evidence.
5. Reconcile every appendix, conclusion and companion report. Rebuild and check evidence, citations, source graph, figures, tables and PDF layout. Publish the verified revision and verify its remote ancestry.

## Acceptance gate

- Corrected engine source, its integration checks and frozen configuration are identifiable; supported System Benchmark has been rerun on that exact source with sealed outputs.
- No active selected-method table lists Indoor Walking/Indoor Running as engines. Valid environmental/experimental uses of Indoor/Outdoor remain. Optional personal calibration is not described as a universally mandatory subsystem.
- Every current numeric result is traceable to the corrected runtime; historical results are clearly historical. Unresolved failures, unsupported endpoints, exposure and absent physical Field Evaluation remain explicit.
- The approved title is A Mobile Fitness Tracking Application for Indoor and Outdoor Activities.
- main, ekf, production data and unrelated working changes remain preserved.

## Initial inspection

origin/research/adaptive-tracking is at the preceding manuscript checkpoint. Engine correction changes are present but uncommitted in a separate engine worktree. Therefore no corrected freeze/result is yet accepted for final numerical reporting. The original worktree remains untouched by this documentation task.

## Working draft progress

- Structural rewrite completed in the isolated thesis worktree: approved cover/metadata title, adaptive Abstract, revised RO/RQ, independent-state table, consolidated fallback selection, unified Chapter 3/arbiter/accounting equations and replacement diagrams.
- Endpoint organization and all five failure investigations drafted; optional personal refinement reconciled through theory, protocols and conclusions. DSRM/FEDS and datasets preserved.
- Imported classifier checkpoint 98f29e61. Its published development/default evidence is available; complete engine correction and System Benchmark are still a prerequisite.
- Draft-only Tectonic preview compiled with valid references/figures/tables. This is not a finalized corrected manuscript or accepted current numerical result. Previous main.pdf is retained until the full gate passes.
- Stale-source guard deliberately rejected the old evidence snapshot after classifier source changed. Final metadata/tables/PDF will be rebuilt only from the new verified freeze and sealed rerun.

## Latest owner title correction

The owner subsequently restored the title **A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**. This overrides the title in the earlier architecture-correction directive. The unified architecture, corrected-runtime benchmark gate and other requirements remain active.

## Execution on 6 December 2026 ICT

- Imported the verified correction, final profile builds and software receipts. Runtime9c7800d2 matches all 363 frozen source hashes; scorer1.2.0 identity is263aea9fb5081589f0ffb986c773c0f4f63588080a8bb6b40377f64358aac046.
- Observed the earlier candidate/checkpoint74 processes had exited before producing sealed output. Their partial245/180-unit logs are retained and not used as completed evidence.
- Completed the full candidate rerun from this thesis worktree: run-20261205T170834Z-2e356730a37e,914 source units/6398 module attempts,1328 evaluated/5070 unsupported, 0 failures/unavailable. Verified seals, archive round trip and frozen source identity. Published checkpoint83c1dea3f072ee0e7d1fc9c5b618b7364da373f4 and fetched/verified remote ancestry.
- The full checkpoint74 rerun is independently executing with the same current scorer; no partial difference is admitted as a completed paired result. Its log is /private/tmp/aetron-thesis-previous-full-benchmark.log.
- Replaced candidate distance/environment/confusion values in the working manuscript, retaining severe Caramaschi undercount, all-Uncertain CIOD/HAR-PMD, source rejection and unsupported physical endpoints. main.pdf still remains the previous verified artifact until the complete corrected manuscript passes its evidence gate.

## Verified manuscript closure

The accepted paired results and numerical review were published at 3e3e9d46; the current 19-section consolidated report is c41b8401. This manuscript now uses those exact identities. The final gated build passes: 74 pages, 53 cited keys, 60 labels, 21 table environments; no unresolved citations/references, TeX errors, overfull boxes or missing glyphs. Exact-roster seals for both runs and the comparison, six rounded tables, 68 inspected source files, all 363 frozen runtime files and all 40 internal evidence links are verified. PDF geometry has no empty/off-page text blocks. The previous manuscript and all historical results remain preserved. Physical Field Evaluation is still NOT_TESTED.
