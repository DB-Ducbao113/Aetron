# Gate 2 — current-state architectural verification (BLOCKED upstream)

Owner: `solution-architect`, with `backend-system-design` and
`scientific-method-reviewer`. The user forbids a redesign.

## Current-state survey and module map

Actual source and dependency graphs are in
`docs/integration/FULL_SYSTEM_SOURCE_INVENTORY.json` and
`docs/integration/ARCHITECTURE_SOURCE_MAP.md`.

| Module map | Path(s) | Decision |
| --- | --- | --- |
| Modified | `lib/core/providers/connectivity_providers.dart` | Narrow Field-only backend health semantics |
| New | `test/field_backend_reachability_test.dart` | Backend reachability positive/negative coverage |
| Do Not Touch | `workout_tracking_engine.dart`, `adaptive_distance_ledger.dart`, `workout_eligibility.dart` | Scientific invariance preserved |
| Do Not Touch | `backend/supabase/migrations`, worker source, Isar schemas | No new contract/migration |
| Do Not Touch | Production bundle, `main`, archived research/thesis | Scope containment |

## Contract and failure flow

Field QA uses a private validated origin. A direct GET of
`/auth/v1/health` returns HTTP 200 only when that service is
reachable. Non-200, DNS/connect error or timeout returns false.
The app emits the state transition and later reconnect triggers its
existing pending sync path. Generic Internet status continues for
ordinary builds. This makes no changes to authenticated API payloads,
session versioning, RLS or credential handling.

Previously documented exception: one pinned presentation navigation
cycle; AST checker 14/14 pass and zero violations against its current
rule set. There is no evidence to justify changing core AEKF or
measurement ledger equations.

## Gate limitation

A complete new API endpoint-by-endpoint contract approval and
multi-agent architectural signature were not performed. This artifact
is a bounded current-state survey and cannot unlock Gate 5.
