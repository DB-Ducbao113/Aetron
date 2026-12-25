# Field ↔ Supabase transfer (staging or production)

This is a **manual, authenticated and append-only** bridge for the user's
`workout_sessions`, `raw_gps_points` and `raw_step_intervals` across two
independent Supabase projects. One run goes from source to destination. Swap
the endpoints and user sessions to transfer the other direction. No database
jobs or app-side automatic synchronization are installed.

It intentionally never copies `auth.users`, passwords, sessions, user profiles,
achievement credits, server-generated processing jobs, or application-wide
settings. All rows are scoped by the signed-in source and target accounts.
When moving between projects, the destination `auth.users.id` is used as the
new workout owner while the original workout UUID and recorded evidence are
preserved. Authenticated accounts must have the same verified email for an
online-to-online transfer.

## Current Field RC physical source

Field RC 1.0.1(12) now uses the hosted `Aetron-staging` project
(`qjspyuaykwiiofcnnnyn`) at
`https://qjspyuaykwiiofcnnnyn.supabase.co`. It was installed in place
on 2026-12-12; Isar data and 11 workout archives are verified byte-identical
across the update. The preceding Field RC11 used a local LAN endpoint.
Five finalized workouts from 2026-12-12 remain in the private iPhone backup,
whose inspected snapshot is under `build/field-rc11/private`. The hosted
staging project had 0 auth users and 0 workouts on inspection; it cannot
accept the old workouts without a verified account/owner binding.

A single extraction of these sessions has already passed from the copied
Isar DB using Flutter test mode:

```sh
AETRON_FIELD_SNAPSHOT_DOCUMENTS="$PWD/build/field-rc11/postinstall-data/Documents" \
AETRON_FIELD_SNAPSHOT_OUTPUT="$PWD/build/field-rc11/private/field-sync-source.json" \
flutter test --no-pub tooling/field_sync/export_device_snapshot_test.dart
```

This reads a **disposable copy** of Isar, requires a completed Field journal,
and verifies the original client result against stored metrics. It cannot
export deleted workouts. The current device snapshot contains five workouts,
741 GPS observations and 242 raw step intervals. The source JSON is private,
location-bearing material; never commit, publish or upload it to a chat.

Inspect the local source without a server connection:

```sh
python3 tooling/field_sync/bridge.py \
  --source-snapshot build/field-rc11/private/field-sync-source.json \
  --inspect-snapshot
```

## Connecting the destination

For actual transfer, the owner must have an authenticated session with the
destination Supabase project. For the staging target, the user must first
register and confirm an account inside Field RC12; a normal/production app
session is not valid for this separate project. Place these values in the **local terminal
environment**, not in committed files or chat messages:

```sh
export AETRON_SYNC_TARGET_URL='https://qjspyuaykwiiofcnnnyn.supabase.co'
export AETRON_SYNC_TARGET_ANON_KEY='<project publishable/anon key>'
export AETRON_SYNC_TARGET_ACCESS_TOKEN='<user session access JWT>'
```

Never use a service-role key, raw database password or an unrelated account.
Do not extract production tokens from the other app's Keychain. The primary
app remains signed in separately.

Run an authenticated read-only preview first:

```sh
python3 tooling/field_sync/bridge.py \
  --source-snapshot build/field-rc11/private/field-sync-source.json
```

Only after reviewing that target and source belong to the same person, the
explicitly gated append-only transfer is:

```sh
python3 tooling/field_sync/bridge.py \
  --source-snapshot build/field-rc11/private/field-sync-source.json \
  --apply --confirm-target-host qjspyuaykwiiofcnnnyn.supabase.co \
  --confirm-source-owner '<UUID from the private snapshot>'
```

For an authenticated **online Supabase → online Supabase** transfer, omit
`--source-snapshot` and additionally set `AETRON_SYNC_SOURCE_URL`,
`AETRON_SYNC_SOURCE_ANON_KEY`, and `AETRON_SYNC_SOURCE_ACCESS_TOKEN`. It requires
distinct endpoints and independently verified user accounts at both origins.

The bridge previews by default, checks destination UUID collisions and raw
identities before any write, inserts missing sessions then raw samples, and
rechecks persisted contents. Failed or interrupted writes can be retried: an
existing workout with the same original client claim is left untouched; a
conflicting workout or raw identity aborts. It never processes deletions or
rewrites an existing workout.

## Verification and limits

```sh
python3 -m unittest tooling.field_sync.test_bridge -v
flutter analyze --no-pub tooling/field_sync/export_device_snapshot.dart tooling/field_sync/export_device_snapshot_test.dart
```

The bridge has been exercised with synthetic destination accounts only. **No
primary production endpoint or account access token was supplied; no real
Supabase primary rows have been written.** Production schema, RLS, auth and
processing workers must be verified against the actual primary project before
declaring a real transfer complete.

Both mobile apps retain their distinct storage and login. Running a transfer
does not update an app's local cache immediately, change authentication, or
create an unattended two-way synchronization service.
