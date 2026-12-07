# Raw GPS remediation deployment and recovery — review candidate

No production migration, Edge Function deployment, device installation or field
evidence upload has been authorized. This is a release sequence, not execution.

## Evidence and compatibility

The remote investigation commit ef145ac1e4d887f419158383e4dfb9a3a3f9ef21 records
1,706 HTTP 400 requests on December 7, 2026, 15:47:11–16:19:14 ICT. The existing
production schema at migration 202612020001 lacks five raw GPS metadata fields
and their audit-view projections. Exact historical response bodies are missing.
Use the existing additive 202612070001 migration (from 70115a3f); the five
metadata fields are nullable and never backfilled from server receipt time.
The 202612070004 RPC checks GPS identity in PostgreSQL under the caller's RLS
and returns input ordinals, avoiding JSON float round-trip errors.

The private Isar backup and exact JSONL export were independently reconciled:
1,682 local row IDs and 15,138 binary64 values match exactly; 1,675 unique
server keys, seven additional receipt events; all local rows were unsynced.
Prior production read-only checks found no raw GPS or step rows or jobs for
this workout and confirmed owner equality. The original backup and JSONL are
outside Git and are not deployment artifacts. No evidence has been uploaded.

## Release sequence (approval required)

1. Verify exact source commit, migration versions, complete test evidence,
   independent review and target project. Resolve remaining eligibility
   review blockers; the raw-sync-only branch and combined eligibility branch
   are separate release candidates.
   The original integration candidate remains blocked by the outdoor
   eligibility credit defect. The separate credit-integrity fix candidate
   addresses the defect with aligned accepted-edge evidence and a bound
   contribution contract; see docs/eligibility/CREDIT_INTEGRITY_VERIFICATION.md.
   Its release hold remains active. The tracked hold stops mobile preflight
   and backend deployment before contacting production. Removing it requires
   review of the final candidate, remaining validation gaps, worker
   compatibility and release authorization. The raw-only candidate is not
   subject to this policy hold.
2. Securely snapshot the database and record migration ledger, worker versions
   and dispatcher state. Preserve all field-device databases and local
   originals. Ensure the rollback worker/version pair is compatible.
3. For a raw-sync-only release, apply 202612070001 and 202612070004 without
   applying eligibility migrations. If combining eligibility, use ordered
   migrations 001 metadata, 002 eligibility, 003 lifecycle, 004 identity RPC,
   then 005 credit contract from the credit-integrity fix candidate.
   The original integration branch does not contain 005. Do not apply the proposal SQL or mix
   the original conflicting eligibility migration versions.
4. For the combined release, pause dispatcher and drain active worker claims
   and signed HTTP requests before the lifecycle migration. Keep the dispatcher
   paused until compatible worker code and the signed canaries pass. Backfill
   job behavior may queue the affected field workout before its raw upload;
   incomplete evidence must defer or become Unverified, never grant credit.
5. Verify catalog contract, view admission flags and grants, RPC signature,
   schema cache and authenticated REST with dedicated QA credentials. Test
   legacy and current payload compatibility in isolated infrastructure before
   approving the production release. On production use read-only preflight
   and separately authorized canaries; do not fabricate workout evidence.
6. Deploy matching worker code if needed. Restore dispatcher only after
   verifying the matching worker/RPC contract. Package mobile using the
   tracked fail-closed schema gate; verify project URL and signing.
   The existing signed nonexistent-job canary only checks request authentication;
   it cannot prove which worker version is deployed. Require source/version
   attestation and the exercised nonce/revision RPC contract before resuming
   the combined dispatcher. An already-applied earlier preview version of
   migration 003 must not be silently rewritten: use a fresh disposable
   database for tests, or a separately reviewed additive upgrade migration.
7. Before replacing a field-device build, verify its exact backup hash and
   Isar upgrade behavior. Install as an in-place update only after owner
   approval. Never clear data or reinstall to fix a sync problem.
8. Recover via the normal authenticated durable sync path with the original
   UUID and owner. Compare the complete set of 1,675 unique remote conflict
   identities to original local binary64 keys and microsecond timestamps,
   and compare all serialized payload fields at stored database precision.
   For duplicate identities, verify the retained row equals an original
   payload, explicitly identify its receipt time, and keep all seven extra
   receipt events in the private archive. Existing identity indexes cannot
   represent distinct receipt events as separate raw rows; do not invent a
   new identity or overwrite evidence to make counts match.
9. Confirm acknowledged local row IDs, raw completeness, active/terminal job
   counts, canonical worker outcome and audits, and eligibility state under the
   established policy. Do not report production recovery unless identity,
   payload and processing reconciliation have all been verified.

## Rollback and stop conditions

Do not drop the additive metadata columns or the verification RPC while any
client uses them. Old payloads omit the new columns and remain insert-compatible;
the existing Isar schema can represent absent metadata. Prefer forward fixes or
mobile binary rollback with the additive database contract retained. Do not
assume old app versions can safely open a newer Isar database; test upgrades
and rollback on copies, not the physical field device.

For eligibility, rolling back to the pre-eligibility worker while lifecycle SQL
is active can leave new workouts indefinitely pending. Do not resume the
dispatcher with that mixed pair. Pause and drain, retain the new schema and
preserve pending jobs; restore a compatible worker or use an independently
reviewed forward correction. Never mark Pending/Unverified as Valid manually.
After migration 005, the former worker's Valid decisions without the bound
contract are rejected. Do not resume dispatch with that worker or roll back
the constraint to permit unsupported credit. Old Valid rows without a
compatible contract become Unverified without changes to their measurements.
Older mobile binaries may not enforce per-metric permission; they are not
an approved rollback target for combined eligibility credit.
If a missing server eligibility contract is detected, the new app must fail
closed rather than infer grandfathered credit for new remote records.

Any failed catalog or REST check, mismatched owner, payload mismatch, missing
identity, stale worker claim, duplicate active job, failed canonical result,
or review blocker halts release/recovery. Preserve evidence and document the
failure before retrying. Neither this plan nor passing isolated tests approves
production deployment.
