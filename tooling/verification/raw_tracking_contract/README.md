# Extended raw GPS schema release gate

**Status: isolated candidate. Not approved for production.** This directory is deliberately outside Supabase migrations and deployment workflows.

## Evidence and scope

The hosted raw GPS API returned HTTP 400 repeatedly for requests declaring five metadata columns absent from the database and the audit view: received_at, heading_accuracy, speed_accuracy, altitude_accuracy and is_mocked. The deployed schema migration history ends at 202612020001. The existing unique GPS key is (workout_id, timestamp, latitude, longitude); the step key is (workout_id, interval_start, interval_end). Both tables have RLS enabled. A precise PostgREST response body was not recovered. No private workout identifiers or coordinates are stored here.

The remote research base is older than the field build and the local feature branches. Reconcile with the exact build serializer and local migration history before using the candidate. A nullable timestamptz for received_at, nullable float8 accuracy fields and nullable boolean for is_mocked are proposed, not established by inspecting the unavailable build. No changes to Flutter measurement, route rendering, eligibility, raw identity or processing jobs are made here.

## Run the read-only gate

From this directory, with Node 22+ and an authorized read-only database connection:

    node --test contract.test.mjs
    psql "$DATABASE_URL" -X -A -t -v ON_ERROR_STOP=1 -f schema.sql > /private/path/raw-schema.json
    node check.mjs /private/path/raw-schema.json

Optionally provide a JSON array containing only the actual serializer's emitted key names as the second argument to check.mjs. It rejects unknown emitted fields. Exit 1 means contract mismatch; exit 2 means invalid input. Do not export raw locations or credentials. Gate checks schema types, nullable legacy metadata, unique identity indexes, RLS flags and audit view fields; it does not prove authorization policy behavior or REST schema-cache freshness.

## Remediation order

1. Preserve the original device database and export the exact workout's raw rows privately, including Isar IDs, sync flags, original timestamps, received_at if present, and full payload. No deletion, reinstall or fabricated observations.
2. Compare the actual field build serializer and existing local migrations. If a compatible migration already exists, reuse it. Otherwise generate a new migration using the pinned Supabase CLI from the backend directory and adapt proposed_schema.sql after isolated testing. Do not apply the proposal to a linked production database.
3. On an isolated Supabase instance, run the gate after migration. Test authorized REST upsert of synthetic extended GPS observations, legacy payload, exact duplicate retries, same-time different coordinates, late arrival, ownership rejection and worker visibility of all metadata. Read back exact identities and payloads; a successful request or equal row count is not enough. Verify RLS, no unauthorized audit view access, no stale schema cache, no competing jobs or premature credit.
4. Integrate with the newer eligibility branch's job lifecycle. Do not copy/reimplement job triggers here. Review account changes, provider disposal, Isar durable writes, cache replacement, and exact-ID step acknowledgement on the actual current source. The older remote coordinator's timestamp-range step acknowledgement and asynchronous finalization merit separate fault-injection tests; they are not the established cause of the GPS schema mismatch.
5. After reviewed release approval, deploy compatible schema before the matching mobile build. Verify the REST contract using the supported authenticated client and the appropriate owner. Replay only original retained observations using the existing sync mechanism and verify canonical results. If missing locally, report the evidence loss without reconstructing raw GPS from the filtered route.

## Verification boundaries

Seven Node unit tests exercise the schema gate with synthetic schema fixtures. The read-only catalog query was executed against the hosted database; it confirmed the five missing fields in the table and audit view and the existing identity indexes. The proposed DDL has not been executed, nor have Flutter, PostgreSQL mutation, device recovery or end-to-end tests run in this environment. No production writes, migration, or deployment.
