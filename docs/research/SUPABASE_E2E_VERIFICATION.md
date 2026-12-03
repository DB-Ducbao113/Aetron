# Supabase end-to-end verification

**2026-12-03 · local transport PASS · hosted authentication and upload PASS · hosted canonical distance parity FAIL.** Application baseline `43f769a`, evidence checkout `87ebd83`. The hosted checks used the app's configured public client and the project owner's authorized test account. The archived Caramaschi payloads were exercised inside the disposable local fixture.

## Hosted application and authenticated readback

| Check | Actual result |
| --- | --- |
| Username and password | **SIMULATOR PASS / HOST INTEGRATION PASS.** The real app showed the signed-in shell. The Supabase Auth token endpoint separately returned HTTP 200 and a session. |
| Workout upload and foreign-key consistency | **HOST INTEGRATION PASS.** One newly recorded synthetic Cycling session used the same Isar and server UUID. The account-scoped REST request returned exactly one workout with HTTP 200 and 16 GPS observations, matching Isar. Local upload acknowledgment cleared the 16 queued GPS rows. |
| Persistence after relaunch | **SIMULATOR PASS.** A subsequent History refresh and stopped-process snapshot showed 0.075 km and 16 raw GPS rows under the same UUID. The initial snapshot showed 0.090562254879 km. The hosted archive retained that original value. |
| Canonical value and worker compatibility | **FAIL.** Hosted returned `client_finalized`, metrics version 2, validity `verified`, reason `unsupported_client_contract`, and 0.075 km. The archived client envelope and audit were version 1, with matching session, activity, and mode and 16 expected GPS points. Re-running the current local worker computation on the isolated, hosted-readback GPS rows and reconstructed pre-finalization fields produced 0.090562254879 km with `client_recording_distance_preserved`. This is consistent with deployed runtime or input-contract drift. The exact deployed worker revision and pre-finalization worker envelope were unavailable. |
| Hosted six-case custody, two-account RLS and reconnect | **BLOCKED.** Authorized test-account sign-in and one isolated workout were available. A confirmed isolated hosted environment for the six retained real-track payloads, a second authorized hosted account and the deployed worker configuration were unavailable. |

The private aggregate at `logs/hosted-diagnostic.jsonl` and local computation receipt are evidence for the fixed case. No test used existing workouts on the test account as a write target. The local computation recombines the archived metrics and audits with the hosted-readback GPS observations. Its input is an explicitly reconstructed control. [Simulator workflow](SIMULATOR_FUNCTIONAL_TEST_REPORT.md) · [Isar readback](ISAR_PERSISTENCE_VERIFICATION.md)

## Simulator-to-disposable offline-to-online

**SIMULATOR PASS / HOST INTEGRATION PASS.** The updated application (`853640c` candidate source, `7a9b83a` equivalent on `ekf`) used a loopback forwarding gateway to real disposable GoTrue and PostgREST. A new synthetic account completed the app's mandatory password upgrade and a second sign-in. The profile save returned 201. The gateway then returned HTTP 503 before Start and through Finish. Summary and History displayed the locally saved Cycling workout.

On restoring the gateway and relaunching, the app itself uploaded the workout and 16 raw GPS rows with HTTP 201. Snapshot comparison confirmed the same UUID, 16 pending rows before restoration and zero after. Account-scoped remote readback returned one workout, 16 GPS rows and one deterministic job. The fixture dispatched that job over the actual Deno HTTP handler. It completed at metrics version 2 and returned noop on repeated dispatch. The canonical and client distances both equaled 0.09060371631384216 km, with `client_recording_distance_preserved`. A post-worker History refresh and third Isar snapshot matched this canonical distance and GPS count.

The disposable case tested complete application retry with real local transport and database. The forced outage was at the service gateway. Radio disconnection and hosted conformance retain their own status. [Offline Summary](system_verification_evidence/sync06-offline-summary.jpg) · [Post-worker History](system_verification_evidence/sync09-post-canonical-history.jpg) · [Aggregate receipt](system_verification_evidence/disposable-sync-result.json)

## Disposable PostgreSQL, PostgREST, GoTrue and Deno

The local fixture used Supabase PostgreSQL 17.11, PostgREST 16.4, GoTrue 2.197.0 and Deno 2.9.7. Images were run on a disposable loopback-only network namespace. Two fresh disposable GoTrue accounts both obtained password sessions and read their own identity. PostgREST using those actual sessions showed one synthetic row to its owner and zero to the second account. The first fixture configuration emitted an empty role and returned HTTP 401 for the REST insertion. Setting the fixture's default JWT role to `authenticated` corrected the handshake.

- **35/35 migrations and 6/6 SQL suites passed**. Suites covered RLS, interruption, recovery, route pending lifecycle, scientific results and server authority. **153/153 Deno tests passed** in the separately executed cached worker suite.
- **6/6 archived cases passed on stock float output** and **6/6 on round-trip**. Exact GPS pairs collapsed, coordinate conflicts and provenance stayed present, and raw retries produced stable rows. Each original distance kept its PostgreSQL IEEE-754 bits. The JSONB archive stayed exactly equal and both serializer modes produced identical current-worker outputs. The separately checked two synthetic conflict orders preserved both coordinate keys and the expected account scope.
- **6/6 actual Deno HTTP handler trials passed on stock float output**. Each deferred on incomplete GPS, completed on the next attempt after raw upload, preserved metrics version 2 and exact stored distance, then reported no job on a repeated signed dispatch. The existing round-trip HTTP control for `0_9` passed separately. An unsigned request returned 401 through the handler. Canonical validity remained `unverified` across the six archived custody cases.
- The original stock verifier expected the historical mismatch and failed on `0_9` after the worker fix. The revised assertion still requires different stock REST decimals and exact DB stored bits, but requires the worker output to equal the single-field precision control. The HTTP fixture now checks stored bits directly and accepts a registered case selector. This leaves application and backend runtime code unchanged.

```sh
# From backend/
deno test --cached-only --allow-env --allow-read=../test/helpers/benchmark supabase/functions
# From repository root
python3 tooling/verification/post_implementation/raw_gps_transport_replay.py \
  <retained-archive> --float8-output=image-default
python3 tooling/verification/post_implementation/raw_gps_transport_replay.py \
  <retained-archive> --float8-output=round-trip
python3 tooling/verification/post_implementation/finalize_handler_replay.py \
  <retained-archive> --track <registered-case>
```

The exact fixture setup, SQL stream and receipt logs are in `/private/tmp/aetron-system-verification/backend-fixture.log` and `backend-evidence/`. The historical stock result and the old harness's initial failure are retained. The release gate remains open for deployed compatibility. [Archived case contract](AUTOMATED_BACKEND_CUSTODY_20261203.md) · [Release validation](PRODUCTION_RELEASE_VALIDATION.md)
