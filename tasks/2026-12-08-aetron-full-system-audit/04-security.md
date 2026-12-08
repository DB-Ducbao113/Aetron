# Gate 4 — defensive security contribution (BLOCKED)

Owner: `security-engineer`. Evidence and STRIDE classification are
recorded in `docs/integration/FINAL_FULL_SYSTEM_AUDIT.md` §6.

## Trust boundaries and data classification

- OS sensor → Flutter → Isar: personal route/steps/raw custody.
- Secure token store → JWT → Supabase Auth/PostgREST: user identity and
  account-scoped data; cross-owner access must fail server-side.
- PostgreSQL queue → pg_net → signed Edge worker: revision-fenced
  authority for canonical metrics/eligibility/credit.
- Private Git objects → public remote: **publication boundary HOLD**.

## Permission matrix

| Actor | Read own workouts | Write own raw | Read other owner | Credit authority |
| --- | --- | --- | --- | --- |
| Signed-in QA user | RLS + client owner checks | Scoped API and replay checks | DENY by RLS | No direct server bypass |
| Unauthenticated caller | DENY for user data | DENY | DENY | DENY |
| Different authenticated user | Own only | Own only | DENY | No cross-owner credit |
| Signed backend worker | Revision/nonce checked | Restricted processing scope | Service role constrained by dispatch policy | Yes, verified raw and server rules only |
| Device local cache | Local owner-specific data | Pending unsynced custody | Account switch hides unrelated owner | No server credit authority |

## Mandatory security tests and limitations

Authentication, malformed/duplicate GPS, account isolation, replayed
worker authorization, RLS and signed finalization were exercised in
the local backend HTTP/SQL/Deno tests. The STRIDE set covers spoofing,
tampering, repudiation, disclosure, denial of service and elevation.

The last known reachable-history scan flagged 48 objects for further
private inspection, potentially including sensitive assignments and
geolocation patterns. Do not infer any flagged object is a credential
without manual review, and do not publish the objects. Full independent
security assessment, live AI provider disclosure and physical stolen
device controls remain BLOCKED.

Publication: NO-GO. Production security gate: NOT APPROVED.
