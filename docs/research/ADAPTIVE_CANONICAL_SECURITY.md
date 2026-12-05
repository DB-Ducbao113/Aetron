# Canonical archive security — bounded integration review

Scope: additive `audit.adaptive_tracking` on the existing authenticated workout storage and signed dispatcher worker. Target level is ASVS L2 because workout health/location data is personal. This is not a certification or production deployment audit.

Data flow: native sensor → local Record → Isar → authenticated workout API/RLS → dispatcher job → service-role worker → stored canonical metrics. Client JSON crosses the untrusted boundary at the worker. No endpoint, identity policy, secret, route export or schema is added. The ledger contains interval times and metres; private coordinates stay in existing storage.

| Actor | Own workout write/read | Other owner data | Worker dispatch | Enforcement |
|---|---|---|---|---|
| Unauthenticated | Deny | Deny | Deny | Existing bearer API/RLS, dispatcher authentication |
| Signed-in owner | Existing conditional access | Deny | Deny | Existing server owner checks/RLS |
| Signed dispatcher/service worker | Queued job only | No client-selected reassignment | Signed job/nonce only | authorizedWorkoutDispatcher, fetchQueuedJob, workout ID lookup |

The JSON snapshot cannot authorize access or change user/session ownership. Existing security tests remain mandatory; the current change does not assert live RLS or device-storage acceptance.

| STRIDE / component | Scenario | Requirement and verification |
|---|---|---|
| Spoofing, client archive | Foreign session/activity | SEC-01: bind archive and nested snapshot to fetched workout; reject identity/version mismatch |
| Tampering, client/worker | Duplicate metres, pause crossing, arithmetic mismatch | SEC-02: finite bounded values; ordered contiguous epochs; whole intervals inside one active owner; nonoverlap; exact sums/rates within numeric tolerance |
| Repudiation, result storage | Later profile/route replaces completion | SEC-03: preserve original snapshot and explicit unverified provenance; malformed adaptive payload never falls back silently |
| Information disclosure, logs | Private traces appear in errors | SEC-04: stable error code only, no raw payload/coordinates in new logs |
| Denial of service, parser | Oversized arrays/unsafe integers | SEC-05: cap epochs/intervals at 100,000 each; safe integer clocks and linear pass; use existing seven-day active-time / metric limits |
| Elevation of privilege, API/DB | JSON injects new owner/privilege | SEC-06: no new auth/data mutation fields, preserve existing dispatch/RLS checks |

SEC-01/02/04/05 follow [OWASP Input Validation](https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html); SEC-03 addresses OWASP A08 data integrity and A10 exceptional conditions. SEC-06 follows the existing [Supabase RLS boundary](https://supabase.com/docs/guides/database/postgres/row-level-security). Snapshot validation checks internal integrity, not the truth of device measurements. Hostile authenticated clients can invent internally consistent sensor histories; retain `unverified` physical provenance.

Mandatory tests before acceptance: real Dart archive survives worker unchanged; foreign ID/activity and malformed version rejected; nonfinite/negative/overflow values rejected; cross-epoch/cycling-motion/pause/overlap/future intervals rejected; scalar totals/rates/time/steps/calorie mismatches rejected; no fallback to another result; legacy fixtures retain their behavior. Verify Isar/remote serialization with synthetic sessions. No production credentials or personal traces in fixtures.

Status: scoped integrated verification complete. Worker/shared 174 tests pass, including malformed-identity, overlap, pause, clock, scalar and availability rejection. Actual Dart archive/Isar tests and native Record replay pass. Independent review reproduced and then closed availability and zero-native defects; bounded verdict APPROVE. Existing hosted authentication, RLS, device encryption and TLS are outside this local checkpoint; do not infer their acceptance from unit tests.
