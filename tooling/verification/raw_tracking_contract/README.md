# Extended raw GPS schema release gate

**Status: reviewed remediation candidate, not approved for production.** The SQL
proposal is historical evidence; use the existing tracked migration
`backend/supabase/migrations/202612070001_raw_gps_device_metadata.sql` and
the exact identity acknowledgement migration `202612070004`. Do not execute
`proposed_schema.sql` as another migration.

## Evidence and scope

The hosted raw GPS API returned HTTP 400 repeatedly for requests declaring five metadata columns absent from the database and the audit view: received_at, heading_accuracy, speed_accuracy, altitude_accuracy and is_mocked. The deployed schema migration history ends at 202612020001. The existing unique GPS key is (workout_id, timestamp, latitude, longitude); the step key is (workout_id, interval_start, interval_end). Both tables have RLS enabled. A precise PostgREST response body was not recovered. No private workout identifiers or coordinates are stored here.
The investigation at `ef145ac1e4d887f419158383e4dfb9a3a3f9ef21` identified
1,706 HTTP 400 requests from 15:47:11 to 16:19:14 ICT, December 7, 2026.

The current checked-in serializer and Isar schema agree with the existing
metadata migration: nullable timestamptz for received_at, nullable float8
accuracy fields and nullable boolean for is_mocked. The field build's exact
binary fingerprint was not independently extracted. No measurement algorithm
or route-rendering policy is changed by the gate.

## Run the read-only gate

From this directory, with Node 22+ and an authorized read-only database connection:

    node --test contract.test.mjs
    psql "$DATABASE_URL" -X -A -t -v ON_ERROR_STOP=1 -f schema.sql > /private/path/raw-schema.json
    node check.mjs /private/path/raw-schema.json

The second argument can be a generated serializer manifest with `gps` and
`steps` arrays. The gate rejects unknown emitted fields. Exit 1 means contract
mismatch; exit 2 means invalid input. Do not export raw locations or credentials.
The catalog checks also require the audit view to be security-invoker and
service-only, and the GPS verification RPC to be stable, security-invoker and
executable by authenticated callers only. Behavioral RLS and REST schema-cache
checks are separate.

## Supported production packaging path

The tracked packaging command runs a fail-closed preflight **before** Flutter
build. Set the following in the local environment (never commit tokens):

- `SUPABASE_PROJECT_REF`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`: the same target
  the build will use.
- `AETRON_RELEASE_AUTH_JWT`: a short-lived authenticated QA account access token;
  not a service-role token.
- `GOOGLE_WEB_CLIENT_ID`, `GOOGLE_IOS_CLIENT_ID`: the build configuration.
- Authenticated Supabase CLI, Node 20+, Python 3 and Flutter on PATH; native
  production signing configuration for the requested platform.

    bash tooling/verification/release/mobile_schema_preflight.sh
    bash tooling/verification/release/package_mobile_release.sh android

The script exports serializer keys from a real Flutter test, queries only
database catalog metadata for that project, and probes Auth and PostgREST using
an authenticated QA token. REST requests retrieve zero rows or verify a
synthetic empty identity. No production writes or uploads are performed.
The supported packaging path passes exactly the verified API URL and key to
Flutter. An incompatible schema, unknown RPC, failed auth, stale schema cache
or missing configuration prevents packaging. The ignored historical
`package.sh`, arbitrary direct Flutter commands and external manual publishing
are not controlled by this gate; distribution must use the approved path.
CI validates the migration schema; backend deployment validates it after
migrations and before Edge Function deployment.

## Remediation order

1. Preserve the original device database and export the exact workout's raw rows privately, including Isar IDs, sync flags, original timestamps, received_at if present, and full payload. No deletion, reinstall or fabricated observations.
2. Reuse the existing metadata migration after checking serializer and Isar
   compatibility. Apply the exact identity acknowledgement migration before
   deploying the corresponding app. Do not apply the historical proposal.
3. On an isolated Supabase instance, run the gate after migration. Test authorized REST upsert of synthetic extended GPS observations, legacy payload, exact duplicate retries, same-time different coordinates, late arrival, ownership rejection and worker visibility of all metadata. Read back exact identities and payloads; a successful request or equal row count is not enough. Verify RLS, no unauthorized audit view access, no stale schema cache, no competing jobs or premature credit.
4. Integrate with the newer eligibility branch's job lifecycle. Do not copy/reimplement job triggers here. Review account changes, provider disposal, Isar durable writes, cache replacement, and exact-ID step acknowledgement on the actual current source. The older remote coordinator's timestamp-range step acknowledgement and asynchronous finalization merit separate fault-injection tests; they are not the established cause of the GPS schema mismatch.
5. After reviewed release approval, deploy compatible schema before the matching mobile build. Verify the REST contract using the supported authenticated client and the appropriate owner. Replay only original retained observations using the existing sync mechanism and verify canonical results. If missing locally, report the evidence loss without reconstructing raw GPS from the filtered route.

## Verification boundaries

Ten Node unit tests exercise the schema gate with synthetic schema fixtures.
The local metadata migration and exact GPS acknowledgement were independently
tested in PostgreSQL and PostgREST. See the remediation report for the full
verification matrix. Production remains unmodified.
