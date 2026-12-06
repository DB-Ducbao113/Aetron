# Consolidation scope and acceptance record

Owner authorization: the ten-part Research Consolidation, Repository Cleanup and Thesis Defense Preparation request, 6 December 2026. That request supplies the scope, frozen checkpoint, branch destination and acceptance criteria; no product requirement or algorithm decision needs invention. The later “tiếp đi” continues this authorized work.

| Owner section | Deliverable and acceptance check |
|---|---|
| 1. Freeze | Verify remote checkpoint, 363 runtime hashes, configuration and benchmark seals; preserve DSRM/FEDS, unified architecture, selected families and conditional reselection |
| 2. Branches | Inventory all local/remote refs, tags, worktrees, merge bases, unique commits and observable dependencies; verify archival tags; delete nothing |
| 3. Documentation | Classify original artifacts with SHA-256 and immutable Git identity; use an index instead of moving hash-bound content |
| 4. Single source | One entrypoint and current overview; `docs/thesis/main.tex` and `main.pdf` remain the only authoritative manuscript |
| 5. Scope | Practical application contribution, unchanged activities and all 32 requirements; explicit exclusions and supporting-feature distinction |
| 6. Algorithms | One current method table with formulas, sources, rationale, parameters, runtime locations, evidence and limitations |
| 7. Evaluation | Six groups, fixed Q1–Q4, exact metrics/distributions/coverage, 24/32 denominator, adverse findings, NOT_SUPPORTED and NOT_TESTED |
| 8. Defense | Five requested defense documents plus remaining field checklist, consistent with source and evidence |
| 9. Audit | Independently cross-check claims/source, rebuild thesis, run applicable evidence/document/citation and unchanged-runtime regression checks |
| 10. Publish | Incremental documentation-only commits to `research/adaptive-tracking`; verify remote ancestry; record results and remaining external blockers |

Order: preservation/inventory → current overview/scope and defense materials → thesis rebuild/consistency audit → verified publication. The independent review role checks scientific attribution and the final documentation. Runtime development, redesign, API/data migration and production release roles are skipped because their work is outside authorization. Archival tags preserve history without rewriting it. No deletion request is pending: owner approval will be required only if a future deletion is proposed after dependency clearance.

Implementation choice: keep all existing evidence in place and add an authority overlay. Historical expressions of “current” are interpreted at their immutable checkpoint. The manifest captures original bytes before the explicitly authorized PDF rebuild. Existing local dirty files are fingerprinted privately and checked at handoff.
