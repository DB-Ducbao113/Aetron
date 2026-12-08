# Unified Workout Engine

Walking and Running share one adaptive architecture. Activity selects the primary
GPS processor, fallback step-length strategy and workout metrics. Indoor is an
environment state, not a separate engine.

```mermaid
flowchart TD
  G[Primary GPS Tracking] --> V[Acquisition and activity-specific validation]
  V --> W[Walking: Caramaschi Kalman 1D and Haversine]
  V --> R[Running: Biernacki Adaptive IIR speed and one distance integral]
  V --> C[Cycling: bicycle-specific GPS processing and Haversine]
  N[Native Pedometer Fallback] --> D[Valid iOS native metres; otherwise native steps times supported step length]
  Sensors[Actual fresh GPS quality and temporal magnetic observations; optional light] --> E[Rule-Based Environment Classification: Indoor Outdoor Uncertain]
  E --> A[Shared Adaptive Source Switching for Walking and Running]
  V --> A
  D --> A
  A --> L[Exclusive Distance Accounting on captured intervals]
  W --> L
  R --> L
  C --> L
  D --> L
  L --> U[Unified Workout Engine: canonical live and final result]
  U --> P[Isar and Supabase payload and deterministic worker]
  P --> UI[History Summary Details Statistics]
  V --> Map[Independent observed route geometry]
```

`AdaptiveSourceArbiter` is the sole pedestrian source policy used by Record.
Reliable fresh GPS is primary for Outdoor or Uncertain. Indoor evidence tightens
quality to the existing first-fix accuracy gate but permits strong valid fixes.
GPS outages/rejections use supported native fallback regardless of whether the
environment is Indoor, Outdoor or Uncertain. Neither supported source means
explicit unavailable distance. Two new valid captures are required to recover
GPS after losing support; label jitter cannot recycle old captures. A first
startup GPS fix may seed the initial source. Running requires actual nonnegative
GNSS speed for distance even when its coordinates remain useful for preview.

Native steps share capture validation, reset handling, lane boundaries,
pause/resume and persistence. iOS captured native metres take priority.
Walking can use Pratama height coefficients. Running can use the existing
bounded Aetron RBDS height/native-cadence development estimate; Android personal
calibration is optional and cannot transfer to iOS. Missing scale/cadence/height
remains unavailable. A source switch anchors the next interval and never
retroactively credits the activation batch. Only the exclusive ledger sums
metres. Activity-time evidence remains separate from distance availability.

Cycling starts GPS without pedometer or classifier and never acquires motion
distance. Its validation and Haversine remain unchanged. Historical custom step
and classifier experiments remain outside the selected runtime; workout IOD
telemetry invokes the same rule family, not historical neural/HMM prediction.

Real Record tests exercise actual acquisition epochs, default classifier,
repeated transitions and canonical payloads. The public benchmark reuses actual
Dart domain services and the shared arbiter/ledger; native fallback accuracy,
physical transitions, permissions, background behavior and synchronization on
devices still require the primary Physical Field Evaluation.

**Completed corrected evaluation — 2026-12-06:** [paired report](ADAPTIVE_CORRECTED_SYSTEM_BENCHMARK_20261206.md), [complete summary](adaptive_corrected_system_benchmark_20261206.json) and [seals/build identity](adaptive_corrected_paired_receipt_20261206.json) evaluate the unchanged frozen runtime9c7800d2. [Continuation software checks](adaptive_correction_closure_verification_20261206.json) include the actual default-classifier Record path. Unsupported fallback/native-device/physical-transition accuracy remains explicit; physical Field Evaluation is NOT_TESTED.


## Quality-aware refinement boundary — 6 December 2026

The architecture is preserved at frozen runtime3cbc3333. D1 validates streamed
and UI-supplied startup seeds before they can authorize GPS or contaminate
stateful preprocessing. H1 changes only the legacy Walking short-turn gate;
Running/Cycling selected processing and pedestrian fallback remain unchanged.
The public benchmark domain bridge still omits Record's streaming preprocessor;
production-flag actual Record tests independently verify the corrected startup
and precise-turn path. Do not equate bridge accuracy with whole-app accuracy.
Source classification remains advisory; ownership/integration contracts are
unchanged. New `observed_field` analysis scores actual saved application/video
emissions separately from host replay; all physical outcomes remain NOT_TESTED.
