# B7 — GPS transport and measurement integrity

**2026-12-05 · DEVELOPMENT CANDIDATE — NOT FROZEN.** The six Caramaschi mismatches retained in T4b are reproduced as host transport mismatches. A production-worker defect is not demonstrated by these cases. [Receipt](wp16_b7_measurement_integrity_20261205.json)

## Verified correction

The Isar archive contains two identical observations for one GPS key in each case. The claim counts distinct `(timestamp, latitude, longitude)` keys. PostgreSQL additionally scopes the key to the workout. Its timestamp resolution is one microsecond. The direct host-to-worker bridge previously passed both copies, so worker custody validation rejected the claim. The separate historical custody diagnostic already exposed this distinction; the standard application replay now applies it too. [Timestamp specification](https://www.postgresql.org/docs/17/datatype-datetime.html) · [Conflict handling](https://www.postgresql.org/docs/17/sql-insert.html) · [Schema](../../backend/supabase/migrations/202607040002_raw_tracking_idempotency.sql)

The adapter preserves the raw archive and client claim. It retains separate microsecond/coordinate keys and refuses conflicting accuracy, source or future/recovery flags. Those cases require the actual database/trigger path. This adapter intentionally supports ordinary timezone-qualified archived ISO timestamps rather than every SQL timestamp syntax. The legacy component/factorial replay module is unchanged.

| Case | Isar observations | PostgreSQL keys / claimed count | Fresh POST client meters | Projected worker delta |
|---|---:|---:|---:|---:|
| `walking/0_9` | 98 | 97 | 511.779038 | 0 m |
| `walking/2_0` | 92 | 91 | 450.777734 | 0 m |
| `walking/2_2` | 78 | 77 | 295.339568 | 0 m |
| `walking/2_7` | 97 | 96 | 537.840915 | 0 m |
| `walking/2_8` | 121 | 120 | 654.943870 | 0 m |
| `walking/17_4` | 94 | 93 | 503.729255 | 0 m |

## Scope and checks

- A fresh six-case Record → Finalizer → Isar → worker replay at `9f6a36e` passed all six comparisons at 1 mm. Input rows are exact subsets of the registered development input, SHA-256 `a54e3668b2ccc08591a2025292ab676b2cabbe685be832b333b126352aa33aac`.
- A separate paired worker replay on all 1,752 **historical `1188b35` Isar archives** changed only these six workers (117 → 111 mismatches), left the other 1,746 workers unchanged, and changed no client fields. It is not a fresh 1,752-session POST run.
- Local PostgreSQL 17.11 verified timezone/microsecond unique-key behavior using a temporary table and rollback. No hosted database, user workout or production policy was changed.
- Tests: three Deno transport checks, one actual Python → Deno worker contract, five existing Python scorer tests and 55 focused backend regressions passed. Formatting, lint and independent review passed after timestamp boundary corrections.

## Remaining scientific limits and integration handoff

The approximately 120 s/km Cycling fixture still produces `suspicious_fast_for_cycling` and zero raw canonical distance. Current pace, speed, gap and accuracy rules retain 16.04/.05 EVIDENCE_GAP. A source-specific cap does not validate universal audit bands. Source-backed assessment needs labeled legitimate/error cases, aligned sensor support and a versioned compatibility decision. Geometric truth alone does not provide audit false accept/reject labels.

The six-case correction establishes custody consistency, not physical accuracy. G08, stillness/IOD validity, independent evaluation and physical gates remain open. Agent A's joint benchmark must run both `9f6a36e` and the combined candidate with the same updated replay transport. Preserve the historical T4b/T8 receipts and distinguish a harness correction from runtime improvement. [Coordination](EXECUTION_COORDINATION_BOARD.md) · [Historical T4b](BENCHMARK_1A_REPORT.md)
