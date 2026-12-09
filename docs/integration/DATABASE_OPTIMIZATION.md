# Database optimization and remediation — 2026-12-08

Prepared on `integration/final-system-rc`. The historical optimization migration 001 is unchanged. The corrective migrations 002 and 003 extend the migration chain to 43 files. Local validation is not evidence of hosted deployment or production approval.

## Current contract

- Migration `202612080001_database_optimization.sql` introduced the cache key, compact history computed fields and guarded redundant-index removal. Its historical earliest-row canonicalization is superseded by 002; it is not a trust policy.
- Migration `202612080002_insight_cache_trust.sql` restricts insight creation to the service role and requires a matching workout owner. Existing unverified insights retain their original content and identifiers but have no active cache key. An existing server marker is not sufficient evidence of trust on a partially migrated schema. The Edge reader returns only trusted server cache entries; concurrent insert-or-ignore requests read the same persisted winner without replacing its content. See [ADR-0001](../adr/ADR-0001-workout-insight-cache-authority.md).
- Migration `202612080003_schema_drift_remediation.sql` reconciles only the named, verified equivalent indexes, policies and triggers and adds the five baseline nonnegative metric checks. Unexpected definitions or invalid existing values cause an atomic rejection rather than silent repair or deletion.
- History reads retain canonical routes, laps, metrics, coverage, eligibility and optional legacy GPS analysis. The computed field omits only the client archive geometry and splits already discarded by the decoder. Explicit JSON null, absent keys and malformed values retain their meanings. The mobile history reader can fall back to the original full query when computed fields are unavailable.
- The existing compatibility tables, profile fields and Isar schema remain. External legacy consumers have not been cleared for removal. No retention period, incremental-sync policy or metric-authority change is introduced.

## Local verification

The original optimization evidence is retained under `tasks/2026-12-08-database-optimization/`. The remediation evidence is under `tasks/2026-12-08-database-remediation/`. These are local task artifacts.

A separate fresh disposable stack replayed all 43 migrations, with matching source and ledger identities. Developer validation passed 12 SQL suites, 26 real local Auth/PostgREST smoke checks, 20 Deno tests and 65 targeted Flutter tests. The local Edge HTTP fixture used simulated providers and real local Auth/REST, not a live AI provider. The historical optimization fixture exercised eight concurrent cache helper requests, nine JSON parity variants and a reduction from 264,661 to 132,580 bytes. These fixture measurements do not establish production latency, capacity or scientific validity.

For historical reproduction, prepare a dedicated disposable localhost stack using exactly the 40 migrations preceding 001. Do not use a linked or hosted project. The actual Docker service port bindings must be loopback-only; disable the local dispatcher and verify no destinations or pending HTTP requests before the harness runs. Run the separate stages in order:

```sh
cd backend
python3 tests/database_optimization_qa.py .aetron-e2e-db-opt-review --prepare
python3 tests/database_optimization_qa.py .aetron-e2e-db-opt-review --apply
python3 tests/database_optimization_qa.py .aetron-e2e-db-opt-review --verify
python3 tests/database_optimization_qa.py .aetron-e2e-db-opt-review --apply-final
python3 tests/database_optimization_qa.py .aetron-e2e-db-opt-review --verify-final
```

A fresh stack initialized from the current 43-file chain is already migrated. Use the permanent SQL suites there, not the historical preparation/application stages. Local fixtures use synthetic accounts; no external AI calls are required.

## Conditional hosted rollout

1. Verify the explicitly authorized target, current migration ledger, exact candidate, ownership of all release actions, and current read-only preflight. Obtain independently verified recovery evidence for the complete managed target, not just public-schema reconstruction. The recorded test-project physical-backup inventory was empty and PITR was disabled; complete managed recovery remains unproven.
2. Disable and verify containment of dispatchers, external destinations and outstanding requests. Before applying the trust migration, deploy a reader that fails closed on missing trust schema or contain the affected endpoint until the safe reader and schema are both verified. An old reader that accepts payload-hash-only entries must not serve unverified content.
3. Apply pending migrations in ledger order, only after the required independent gates and release authorization are recorded. Preserve bounded lock/statement timeouts; do not bypass drift rejection.
4. Verify the PostgREST schema reload, computed history fields, cache ownership/provenance/ACLs, metric constraints, trusted cache readback and owner isolation in the authorized environment. Do not resume dispatchers or open the endpoint merely because SQL succeeded.

No hosted mutation or production rollout is authorized by this document. Local recovery of the public schema and historical ledger does not prove recovery of managed Auth, Storage, Vault or cron state.

## Recovery and rollback

Prefer a reviewed forward repair while maintaining the service-only creation boundary and fail-closed reader. If an endpoint cannot meet the current trust contract, keep it contained. Do not restore an old payload-hash-only reader, reinstate ordinary-client insight inserts, remove the trust marker or key constraint, or reclassify historical content as trusted.

A full restore requires a separately authorized, verified recoverable backup and revalidation of the restored security boundary before serving traffic. A historical 001-only rollback is not a safe rollback for the 002 trust contract. Preserve the applied migration files and use the authorized migration-ledger recovery procedure; do not edit historical migrations or delete user data to make a migration pass.

Sources: [PostgreSQL unique indexes](https://www.postgresql.org/docs/17/indexes-unique.html), [INSERT ON CONFLICT](https://www.postgresql.org/docs/17/sql-insert.html), [PostgREST computed fields](https://docs.postgrest.org/en/v13/references/api/computed_fields.html).
