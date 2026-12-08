# Gate 6 — integration verification (PARTIAL / NOT APPROVED)

Owner: `integration-engineer` + `backend-developer`.
No new server-side API, RPC, migration or Isar schema was introduced.

| Test surface | Result | Evidence |
| --- | --- | --- |
| Deno functions and contracts | 233/233 PASS | `build/architecture-audit/full-system-deno.log` |
| PostgreSQL integration | 8 scripts PASS | `build/architecture-audit/full-system-sql.log` |
| Authenticated REST/E2E | PASS | `build/architecture-audit/full-system-backend-http.log` |
| Full Flutter raw sync and custody | PASS for executed cases | `full-system-final-default.jsonl` |
| Real automatic QA dispatcher | **PASS** | `build/architecture-audit/full-system-dispatch.log` and `full-system-dispatch-receipt.json` |
| Phone outside local LAN | Not observed | Physical device gate BLOCKED |

Required negative paths include unauthenticated access, cross-account
read/write, mixed invalid GPS batch, duplicate retry, late raw evidence,
stale jobs and signed worker replay. Local backend tests cover
representative cases. No claim is made that every hypothetical 5xx,
permission prompt or on-device transport transition was observed.

Automatic QA proof includes authenticated synthetic upload, two
revision-guarded deterministic finalizations (original and late GPS),
signed cron/pg_net dispatch and route fallback without fabricated
matched distance. This does not validate actual iPhone sensor events.
Integration gate depends on upstream and independent QA evidence and
therefore cannot be marked PASS.
