# Development baseline — owner direction, 2026-12-07

**Status: function-first development and code stabilization; not release-ready. Full Application QA paused.**

Start from the existing locked architecture, not a redesign: [Unified Workout Engine](docs/research/FINAL_TRACKING_ARCHITECTURE.md), [selected algorithms](docs/research/FINAL_SELECTED_ALGORITHMS.md) and [parameter registry](docs/research/ALGORITHM_PARAMETER_REGISTRY.md). Existing runtime comes from checkpoint eccd43e6; full pre-reorganization snapshot: d1c7ea1ba14f7e50581bbd2b97fac6d5ea7e2d6b. Maintain a single runtime and canonical distance ownership.

Prioritize reliable indoor/outdoor tracking, switching/fallback, anti-shake, lifecycle, persistence, sync, backend and complete user-facing features. Preserve published methods and documented platform implementations; application-specific extensions must be traceable and justified. Do not optimize merely to win public dataset benchmarks. Dataset checks are supplementary; primary real-world distance evaluation will use a measuring wheel, with appropriate independent references for other metrics.

Prior QA ledger: 251/277 executed (247 PASS, 4 FAIL, 1 BLOCKED, 25 NOT_TESTED); 16 physical pairs NOT_TESTED. These are historical receipts, not fresh results. QA-001 and native limitations remain open. See [QA archive](https://github.com/DB-Ducbao113/Aetron/tree/archive/qa-progress). Do not resume full QA, physical trials or deployment automatically. Focused verification of subsequent implementation changes is permitted; report actual results.

Keep main unchanged until owner-approved merge. Work only on dev for code, write the thesis on report/thesis, preserve original evidence in designated archival branches. No force pushes or destructive cleanup of uncommitted work.
