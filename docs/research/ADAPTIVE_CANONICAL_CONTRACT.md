# Adaptive measurement contract v1 — implementation boundary

Owner requirements: one distance authority per interval; no retroactive handover
credit, gap chords or paused distance; one consistent live/completed/local/cloud
result. Existing Flutter/Riverpod, Isar JSON metadata and Supabase client-result
archive remain the integration points. No new endpoint or database schema.

```mermaid
flowchart LR
  G[Validated GPS / causal filter] --> F[Source FSM]
  M[Native pedestrian observations] --> F
  E[Rule environment label] --> F
  F --> L[Exclusive interval ledger]
  L --> C[Canonical workout snapshot]
  C --> U[Record UI and Isar]
  U --> S[Supabase client-result archive]
  S --> W[Worker validates and preserves canonical snapshot]
```

New: typed source FSM, compact measured-interval ledger, canonical JSON contract
and worker validator. Modify only Record adapters/finalizer and deterministic
worker integration. Do not modify authentication, schema, historical workouts,
design tokens or unrelated UI. Native acquisition/Haversine checkpoints stand.

## Source and interval semantics

Sources: `gps`, `motion`, `unavailable`. Environment is separately
`indoor`, `outdoor`, `uncertain`; an uncertain label does not imply missing
distance, and GPS loss does not imply Indoor. Prefer eligible GPS, otherwise a
suitable native/calibrated pedestrian distance source, otherwise unavailable.
Cycling can never use pedestrian motion distance. A weak observational classifier
does not acquire power to disable valid measurements merely by outputting Indoor.

Each authority change or pause/resume opens a new epoch. Interval endpoints are
integer microseconds relative to the workout UTC start. Only strictly positive
intervals wholly inside the current active source epoch may credit finite,
nonnegative metres. Endpoints cannot be future captures; earlier/overlapping,
duplicate, old-epoch and pause-crossing intervals are rejected as indivisible.
No proportional allocation of an unlocated native batch. New source/gap/resume
starts by anchoring, not by connecting an older GPS or cumulative-motion sample.

Contiguous intervals may coalesce only within the same source epoch. The exact
sum of this compact ledger is the canonical distance, including genuine measured
zero. Missing support remains unknown. Active elapsed time is supplied by the
existing monotonic stopwatch, not reconstructed from sensor arrival spacing.

## Additive archive contract

`audit.adaptive_tracking` contains version 1, session/activity identity, elapsed
active milliseconds, measured support milliseconds, compact intervals, source
epochs, manual paused milliseconds, receipt times, and the frozen distance/steps/calories/rate scalars. Coordinates remain
in existing private route/raw-GPS storage, not this ledger. Supported distance
availability is `available`, `partial_estimate` or `unavailable`.

The worker validates identity, numeric units, source/epoch ownership, overlap,
pause exclusion, coverage bounds and scalar arithmetic against the archived
snapshot and persisted workout. Malformed adaptive claims fail with stable
`ADAPTIVE_CANONICAL_INVALID`; they cannot silently fall back to recomputing a
different completed workout. Validated custody is not proof of physical accuracy.
Legacy records without the additive key retain their existing handler.

Calories are the existing Compendium estimate captured with its profile snapshot,
not recalculated from a later profile. Average speed and pace use the same
distance and elapsed-active time. Cycling steps are not applicable. Unsupported
native distance or Android mode-specific step length stays unavailable.

Verification: deterministic source-switch, pause/resume, late/reset/reversed
capture, unavailable and Cycling controls; actual Dart JSON → TypeScript worker
parity; Record live/final and Isar serialization round-trips. These are code and
integration tests, not independent/field accuracy. Runtime activation and final
parameter freeze remain separate from merely implementing this contract.

## Implementation receipt

Record uses this ledger as its distance accumulator for Walking/Running/Cycling. A native metre update carries its actual cumulative baseline capture; an unknown span cannot authorize distance. Measured zero supplies distance support without claiming movement or resetting the stationary watchdog. The existing motion-coverage ledger remains separate: native cumulative metres do not prove aligned moving time or MET energy. Finalizer preserves the existing Compendium result and profile snapshot, never an invented calorie estimate.

The worker validates the declared interval history and its availability against archived coverage before preserving all scalar metrics. It marks physical validity `unverified`; internal consistency cannot prove authentic physical sensor readings. Historical records without the additive key retain their earlier path. No production worker was deployed.

Verification logs: `/private/tmp/aetron-canonical-final-targeted.log`, `/private/tmp/aetron-canonical-native-zero.log`, `/private/tmp/aetron-canonical-worker-suite.log`. The actual Dart fixture is `test/fixtures/adaptive_canonical_dart.json`; the worker reads that file directly. The isolated Isar test writes/reads the real host database library. Independent review closed two defects (availability consistency and zero-native support) and approved this bounded checkpoint in `/private/tmp/aetron-canonical-review/05-code-review.md`.
