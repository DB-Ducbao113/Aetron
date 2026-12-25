# ADR-0001: Server authority for workout insight cache
- Status: Accepted · Date: 2026-12-08
- Scope: existing workout insight endpoint and derived cache; task db-remediation-20261208, REQ-01..03. No production release authorization.

## Context
The original policy in `202608120001_workout_ai_insights.sql` allows an authenticated owner to insert cache content. The Edge handler verifies the session owner but persists using the user client; the existing cache lookup also accepts historical hashes without proof of generation. Separate user and workout foreign keys do not establish the pair. Local baseline reproduction (`tasks/2026-12-08-database-remediation/evidence/auth-insert-baseline-20261208.json`) observed a mismatched-owner insert succeeding. The actual test-hosted function version 3 also reads `payload_hash` alone and writes via the request client. This makes authorization and trusted provenance a material decision even with unchanged Supabase architecture.

## Decision
Keep the existing user-authenticated Edge request, workout ownership check, public response contract and local-first workout authority. Only a separate backend service-role client may persist generated cache; the database independently verifies the effective writer role and workout-owner association, stamps server provenance and derives the canonical key. Ordinary clients retain owner-scoped reads, including associated legacy history, but cannot mutate cache; the trusted endpoint and conflict readback require server provenance, owner, workout and key. All pre-transition records retain original fields and receive `legacy_unverified` and a null canonical key, without deletion or reassigning ownership. A legacy row cannot be promoted; a fresh generated result inserts a new row. First successful concurrent trusted insert wins.

## Alternatives considered
- Revoke user INSERT only: stops direct writes but breaks the existing Edge persistence path and leaves historical read trust unresolved.
- Treat existing source, hash or earliest row as trusted: none proves server authorship; legacy forged data could remain canonical.
- Delete history or introduce a second primary cache table: loses preservation or adds unnecessary storage and migration complexity.
- Accept client-supplied provenance: does not establish a trustworthy authority boundary.

## Consequences
Former cache hits may become cold; concurrent requests can generate multiple responses but only one trusted row per identity is retained. Marker means server-generated cache, not medical or scientific accuracy. Missing schema must yield a safe miss or fresh uncached result. Rollout coordinates reader replacement or endpoint containment with schema transition; rollback must never restore ordinary writes or old unfiltered readers. Preserve legacy records, raw GPS, audit, metrics and user/account ownership. Scoped local public-schema/ledger restore evidence exists, but full managed-service recovery and hosted dispatcher containment remain separate execution checks. Revisit if a new trusted producer, workout ownership transfer, cache expiry policy or change to the existing API is authorized. Verify actual SQL/Auth/PostgREST, concurrent writes, legacy and error paths before test deployment.
