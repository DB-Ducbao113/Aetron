# Raw tracking custody and synchronization — 2026-12-07

## Field incident and scope

Read-only hosted PostgreSQL inspection verified that the affected workout exists,
with zero raw GPS rows, zero raw step intervals and zero processing jobs. The
latest applied migration was `202612020001` (35 migration records). The five
columns `received_at`, `heading_accuracy`, `speed_accuracy`,
`altitude_accuracy` and `is_mocked` were absent. The client sends all five
keys in every raw GPS insert, even when their values are null. The required
additive migration, `202612070001_raw_gps_device_metadata.sql`, was present
locally but had not been applied. This schema mismatch prevents the batch from
being admitted. Retrying the same incompatible request cannot fix it.

The historical per-request PostgREST exception was not retained in the 16
workout processing logs (GPS stream stalled: 6, recovery started: 5, recovery
succeeded: 5). The isolated PostgreSQL regression reproduces an undefined-column
rejection before migration and successful insertion afterward. Flutter transport
tests separately inject PGRST204; that injected code is not a historical log.

## Private recovery

An authorized read-only copy of the physical iPhone's Isar file was preserved
outside Git, then audited using the application's Isar schema. A private
full-payload JSONL export and SHA-256 manifest were produced; no coordinates,
account identifiers or private files are committed here.

| Evidence | Result |
|---|---:|
| Original local observations | 1,682 |
| Exact distinct local Isar row IDs | 1,682 |
| Unique server conflict identities | 1,675 |
| Additional duplicate observations | 7 |
| Local pending / acknowledged rows | 1,682 / 0 |
| Remote raw GPS identities | 0 |
| Local / remote raw step intervals | 0 / 0 |
| Local / remote workout owner | Exact match |

The unique key is workout UUID, captured UTC timestamp in microseconds, and
unrounded binary64 latitude/longitude. Six duplicate groups differ only in
receipt time; all original observations, including their receipt times, remain
in the private export. The existing server contract deliberately stores one row
per conflict identity; it cannot represent seven extra duplicate receipt
events independently. Do not reconstruct raw points from filtered geometry.
All original rows have receipt timestamps, and none precedes capture. This is
local evidence recovery, not a completed production reconciliation.

## Architecture and lifecycle

1. Sensor observations are bound to one workout UUID and account lifecycle.
   Local persistence begins immediately; an upload batch waits for durable
   Isar writes. Failed local writes remain eligible for in-process retry.
2. Remote requests use bounded batches and the existing unique indexes.
   GPS acknowledgement uses the read-only, SECURITY INVOKER
   `verify_raw_gps_identities` RPC (migration `202612070004`): the database
   compares submitted exact identities under caller RLS and returns input
   ordinals, including duplicate inputs. This avoids coordinate round-trip
   errors in PostgREST JSON. Step identities use both interval endpoints,
   returning keys or RLS-scoped SELECT readback. Any missing identity,
   timeout, auth change or database error leaves the local batch pending.
3. Local acknowledgement is by the exact persisted Isar IDs scoped to the
   workout. Do not sweep by timestamp or assume all rows in memory were
   persisted. Raw GPS and step acknowledgements are independent.
4. Finalized mobile sessions are synchronized from durable local storage by
   the repository, independently of the recording screen. The per-client sync
   barrier serializes repository passes across provider recreation. Existing
   startup/reconnect retry and app-resume retry recover pending rows.
5. Before processing enqueue and marking the workout synchronized, confirm
   the raw backlog is empty. For a local summary with a declared GPS fix
   count, a deficit of unique local identities fails closed. A missing
   processing-job acknowledgement is an error. Progress logs include batch
   counts and errors; they do not contain coordinates.
6. The existing deterministic worker is responsible for canonical metrics.
   It must verify declared raw evidence completeness; eligibility lifecycle
   integration must use its existing job queue and prevent stale decisions
   when new evidence arrives.

## Validation

The isolated PostgreSQL 17 metadata test reproduces the missing-column failure,
then verifies additive migration, legacy nulls, raw metadata preservation,
idempotency, cross-account RLS and existing future-admission flags.
The focused Flutter suite covers transport failure injection, identity mismatch,
duplicate retry, account switch, delayed local writes, concurrent forced flush,
Isar custody, backlog recovery, provider-independent repository serialization
and declared GPS deficit. The final focused run reported 57 passing tests.
Full Flutter analysis reported no issues.
The complete suite before the final RPC correction reported 1,371 passes,
25 skips, and 31 failures. Running the 12 failing test files independently on
the committed baseline reproduced exactly the same 31 failing test names
(zero candidate-only failures). Missing external fixtures and baseline
causal replay failures remain outside this change.

The real HTTP test uses only a disposable PostgreSQL database, temporary
loopback PostgREST v16.4, and synthetic JWTs. It uploaded 1,682 synthetic
observations in reverse batch order, verified all 1,675 unique keys, retried
all batches without duplicate inserts, and checked metadata, wrong keys and
owner RLS. Direct SQL binary checks found zero coordinate/time mismatches.
However, 1,002 identity keys differed after JSON float serialization. The RPC
verification passed for every submitted ordinal. The test script is
`backend/tests/raw_tracking_http_custody_test.py`.

## Release and recovery gates

Do not deploy this branch or upload the private export until reviewed. The
schema (metadata and exact-identity RPC migrations) must be deployed before
the compatible app payload, and the PostgREST
schema cache must be refreshed/verified. The existing field workout must
retain its exact UUID and owner. Reconcile all 1,675 distinct conflict
identities against persisted server identities, retain all 1,682 original local
observations, and mark only acknowledged local IDs. Confirm a processing job
and canonical outcome under the established completeness contract. Verify the
eligibility integration in a separate branch before combining deployments.

The production database was not mutated. The installed physical app and its
database were not replaced. Physical-device application termination,
background/resume and post-upgrade runtime verification remain release gates;
host unit/integration tests do not establish those device guarantees. A hard
kill before an outstanding disk transaction commits, or persistent local
storage failure, cannot be guaranteed lossless by an application-level retry.
