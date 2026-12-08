# Deep Work Plan — Aetron field collection readiness

Owner: `orchestrator-intake`. Quality threshold: every required gate
is evidence-backed PASS before whole-product certification; if an item
is blocked, preserve it and make no implied PASS.

| Stage | Replayable operation | Checkpoint | Required checker |
| --- | --- | --- | --- |
| A | Clone/pin Agent Company OS, validate registry and draft spec | `00-spec-and-routing.md`, `FINAL_ROLE_COVERAGE.json` | `validate-skill-registry.py`, `verify-spec.py` |
| B | Generate complete static inventory and requirements mapping | `FULL_SYSTEM_SOURCE_INVENTORY.json`, `FULL_SYSTEM_COVERAGE_MATRIX.json` | SHA-256, paths existence, source AST negative controls |
| C | Reproduce field backend availability defect; fix with tests | Connectivity diff and RED/GREEN logs | Separate code reviewer, Flutter analyzer and full suite |
| D | Run Flutter, Deno, isolated SQL, HTTP and source gates | Private ignored raw logs; `07-test-report.md` | `verify-gate.py` (fail closed if evidence missing) |
| E | Source-pinned signed profile Field RC, preserving device data | Private IPA/build receipt and final handoff | Signature/provisioning checksum, backup hashes, independent physical smoke |
| F | Owner-controlled field trials, independent reference and E2E custody | Private trial archives and public-safe diagnostic summary | Scientific model validator and owner-reference check |

Iteration rubric: source identity matches committed HEAD; no new
architectural violations; 0 confirmed data-loss regressions in executed
negative tests; no weakening of original-data cases; genuine independent
review; in-place app update preserving Isar; measured physical cases
and accurate GO/NO-GO statements. Each criterion requires its own evidence
before PASS. No arbitrary combined quality score.

**Checkpoint policy:** When independent workers, original Isar files,
manual UI or physical reference measurements are missing, save outputs,
record the owning blocker and next stage in STATUS.md. No synthetic
replacement, threshold lowering or silent passing of the gate.
