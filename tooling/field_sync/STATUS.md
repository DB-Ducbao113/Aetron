# Field/main Supabase sync checkpoint — 2026-12-12

## Completed

- Inspected actual Field RC11 configuration and separate application identity.
- Confirmed isolated Field Supabase schema, workout FK to `auth.users`, raw GPS/step uniqueness and RLS ownership.
- Built an authenticated, append-only transfer for three workout-related tables; destination auth owner is derived from authenticated Supabase JWT.
- Added optional local iPhone snapshot input because today's Field workouts are not present on Field Supabase.
- Re-read the immutable post-install iPhone copy and prepared a private snapshot of five finalized workouts, 741 GPS points and 242 step intervals, with source archive and Isar metrics checked.
- Verified synthetic destination first pass (5 + 741 + 242 to insert) and second pass (0 changes). No actual destination writes.
- Python unit suite: 11 PASS. Flutter native Isar exporter test: 1 PASS. Flutter analyzer: 0 issues.

## Blocked / not complete

- No verified primary Supabase project URL, primary anon/publishable key or owner-authenticated access JWT is available to this session. Accordingly the bridge cannot execute a real authenticated target preview or import.
- No production rows were inserted, deleted or modified. No production migration, backend service, unattended sync or app rebuild was attempted.
- Bidirectional recurring synchronization and shared sign-in are **not implemented**. Reversing the source/target of the CLI runs a separate manual pass with independent authentication.
- Fields outside `workout_sessions`, `raw_gps_points`, `raw_step_intervals` remain independent. In particular `auth.users` and `user_profiles` are not copied.
- The Field app's hard-coded LAN origin `192.168.1.12:57321` does not match the Mac's current LAN; online Field-to-primary sync cannot cover the 2026-12-12 local workouts without the device-export path or Field connectivity repair.

## Next verification gate

1. Obtain the legitimate primary project URL, publishable key, and a fresh **user** access token through a verified primary login. Do not read the normal app's Keychain and do not use service-role credentials.
2. Run bridge preview with the private local snapshot and the primary authenticated user account. Inspect source/target account identity and destination collisions, retaining a redacted preview receipt.
3. Execute explicitly gated append-only import only after confirming owner identity and destination project. Confirm three tables in the real destination through user-scoped read-back and observe History/Details rendering.
4. Retain the original Field archive, record after-import proof and handle any partial transfer by idempotent retry; do not assume a green HTTP response means the client is synced.
