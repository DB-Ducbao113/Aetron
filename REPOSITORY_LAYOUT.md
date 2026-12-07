# Aetron repository layout

- [main](https://github.com/DB-Ducbao113/Aetron/tree/main): production; untouched.
- [dev](https://github.com/DB-Ducbao113/Aetron/tree/dev): sole application development branch, function-first; starts from locked architecture and runtime checkpoint `eccd43e6`.
- [research/adaptive-tracking](https://github.com/DB-Ducbao113/Aetron/tree/research/adaptive-tracking): archived adaptive tracking research, dataset manifests, benchmark results and original reports.
- [ekf](https://github.com/DB-Ducbao113/Aetron/tree/ekf) and [research/scientific-provenance-remediation](https://github.com/DB-Ducbao113/Aetron/tree/research/scientific-provenance-remediation): historical research evidence.
- [archive/qa-progress](https://github.com/DB-Ducbao113/Aetron/tree/archive/qa-progress): paused QA progress, case ledger, defect records, raw receipts.
- [archive/development-docs](https://github.com/DB-Ducbao113/Aetron/tree/archive/development-docs): superseded development and research narrative documents, including Phase 01; historical only.
- [report/thesis](https://github.com/DB-Ducbao113/Aetron/tree/report/thesis): editable LaTeX thesis, PDF and defense material.
- [hotfix/backend-production](https://github.com/DB-Ducbao113/Aetron/tree/hotfix/backend-production), [release/production-rc](https://github.com/DB-Ducbao113/Aetron/tree/release/production-rc), [redesign/v4-final](https://github.com/DB-Ducbao113/Aetron/tree/redesign/v4-final): historical documentation only.

Full pre-reorganization trees are preserved at tags under `archive/20261207/pre-reorganization`. The dev snapshot is `d1c7ea1ba14f7e50581bbd2b97fac6d5ea7e2d6b`. Legacy source links and full benchmark/thesis evidence-check tooling may require a disposable checkout of that pinned snapshot. Current source, assets, native code, backend, tests and tooling are unchanged by this split; machine-readable fixtures and manifests remain on dev; previous narrative documents are archived in archive/development-docs. Historical replay tooling is not a development priority and can be pruned later after dependency review.

Do not merge documentation-only branches into dev or main. Update the appropriate branch independently; refer to actual dev commit hashes in evidence and reports. No force push or production deployment.
