# Field/main Supabase sync checkpoint — 2026-12-12

## Completed

- 2026-12-12 staging follow-up: found hosted `Aetron-staging` ref `qjspyuaykwiiofcnnnyn`, confirmed active project, migration `202612090004`, RLS enabled, and **zero** current `auth.users`, `workout_sessions`, `raw_gps_points`, and `raw_step_intervals` rows. Email signup is enabled; email confirmation required.
- Rebuilt and signed Field RC 1.0.1(12) from `c02f4092`, with `SUPABASE_URL=https://qjspyuaykwiiofcnnnyn.supabase.co` and this project’s anon key. Installed in place to physical iPhone, verified bundle `com.aetron.app.fieldrc`, version 12 and launch (PID 862).
- Before/after iPhone Documents backups each contain 34 files. All material file hashes match, including `default.isar` and all 11 archived client results; only ephemeral `.isar.lock` changed. Neither production app nor Supabase production was touched.
- Inspected actual Field RC11 configuration and separate application identity.
- Confirmed isolated Field Supabase schema, workout FK to `auth.users`, raw GPS/step uniqueness and RLS ownership.
- Built an authenticated, append-only transfer for three workout-related tables; destination auth owner is derived from authenticated Supabase JWT.
- Added optional local iPhone snapshot input because today's Field workouts are not present on Field Supabase.
- Re-read the immutable post-install iPhone copy and prepared a private snapshot of five finalized workouts, 741 GPS points and 242 step intervals, with source archive and Isar metrics checked.
- Verified synthetic destination first pass (5 + 741 + 242 to insert) and second pass (0 changes). No actual destination writes.
- Python unit suite: 11 PASS. Flutter native Isar exporter test: 1 PASS. Flutter analyzer: 0 issues.

## Blocked / not complete

- **Staging has no authenticated user**, so it cannot yet own any uploaded workout (FK `workout_sessions.user_id → auth.users.id` and RLS). Do not create an invented synthetic account for these real Field workouts. A verified staging signup/login and owner binding are required before the authenticated append-only transfer can run.
- **Staging online rows remain 0** after the RC12 launch. Switching the built-in endpoint is complete; transferring the five historical Field workouts is still pending. Old Isar workouts keep their original owner UUID and may be hidden after signing in with a new staging UUID until explicitly mapped/imported.
- The standard Aetron app still uses its separate primary Supabase project; a staging-backed Field build does not make production History display staging workouts. An unattended two-way bridge was not implemented.
- No verified primary Supabase project URL, primary anon/publishable key or owner-authenticated access JWT is available to this session. Accordingly the bridge cannot execute a real authenticated target preview or import.
- No production rows were inserted, deleted or modified. No production migration, backend service, unattended sync or production app rebuild was attempted.
- Bidirectional recurring synchronization and shared sign-in are **not implemented**. Reversing the source/target of the CLI runs a separate manual pass with independent authentication.
- Fields outside `workout_sessions`, `raw_gps_points`, `raw_step_intervals` remain independent. In particular `auth.users` and `user_profiles` are not copied.
- The older Field RC11 hard-coded a LAN origin `192.168.1.12:57321` that was unavailable. RC12 uses hosted staging, but the original local workouts still require explicit owner mapping after staging signup.

## Next verification gate

0. On Field RC12, create/confirm a legitimate staging account through the app; do not reuse a local/production token as a staging token. Verify this owner on staging using authenticated access. The previous app login is intentionally backend-scoped.
1. Use staging project URL `https://qjspyuaykwiiofcnnnyn.supabase.co`, its verified anon/publishable key, and a fresh **staging user** access token after verified signup. Do not read either app's Keychain or use service-role credentials for the bridge.
2. Run bridge preview with the private local snapshot and the staging authenticated user account. Inspect source/target account identity and destination collisions, retaining a redacted preview receipt.
3. Execute explicitly gated append-only import only after confirming owner identity and destination project. Confirm three tables in the real destination through user-scoped read-back and observe History/Details rendering.
4. Retain the original Field archive, record after-import proof and handle any partial transfer by idempotent retry; do not assume a green HTTP response means the client is synced.
