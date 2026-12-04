# Thesis presentation outline

| Slide | Keywords | Visual or comparison | Takeaway |
|---|---|---|---|
| 1. Research problem and artifact | Smartphone GNSS, IMU, pedometer, asynchronous support | Three activity columns with dominant sensor/reference differences | Aetron contributes integration and measured behavior of existing methods. |
| 2. Source-to-code discipline | A author, B reimplementation, C source-supported, D integration, E unsupported | Five-row provenance scale with one concrete example per category | Formula fidelity and parameter justification are distinct. |
| 3. Observation and state | P01, acceptance, NIS, heading EKF, Cartesian CV, Joseph | Diagram below and compare observed versus latent variables | Cycling observes position, with inferred state velocity. |
| 4. Route and distance | S2, Hermite, monotone limiter, accepted edges, scalar fallback | Two paths. Show normalized slopes α, β and the radius-three region for the limiter | Reconstructed points draw the path. Accepted edges and eligible scalar fallback own distance. |
| 5. Gait and context | Forest Oak, Core Motion, Xu observer, cadence, HMM advice | W/R/C comparison matrix, then source/state handoff | Native-first Running count authority; Xu is observational. |
| 6. Parameter case studies | Piché thresholds, Renaudin refits, HMM and MET | Original/implemented/difference table. Use Eq. 8 with coefficient provenance | A published model form or reference value does not establish a new operating point. |
| 7. Comparative selection | Registered roster, guards, same input, interaction contrasts, fewer substitutions | 648 / 270 / 1,440 configurations. Include the matched selected IDs and replays | All retained configurations match their archived controls. |
| 8. Evidence ladder | Paper, replay, arithmetic, factorial, system, independent component, field | Table of a metric, reference, denominator and allowed conclusion for each layer | Runtime parity and physical accuracy answer separate questions. |
| 9. Comparative outcomes and limits | Timed Walk, SHL, matched raw RTK, nuisance | Compare exact matched support. Include negative findings and blanks for unsupported endpoints | Archive Walking and raw Cycling position can outperform Aetron. Indoor Running labels and nuisance cases are unresolved. |
| 10. Field and thesis conclusion | Calibrated wheel, supplementary map, owned/synced result, planned | Blank three-activity procedure and outcomes table | Independent integrated and physical validation remain future work. |

## Observation, state and distance

```mermaid
flowchart LR
  S["GNSS fixes · IMU · native pedometer"] --> A["Capture time and observation screening"]
  A --> B["Accepted GNSS edges and stationary evidence"]
  A --> C["Display estimator by activity"]
  B --> D["Recorded distance and owned time"]
  C --> E["Eligible S2 or Hermite display reconstruction"]
  S --> F["Authorized pedestrian step source"]
  F --> D
  S --> G["Advisory indoor/outdoor context"]
  S --> H["Xu Running observations"]
  D --> I["Isar and worker custody"]
  E --> I
```

## Mathematics to show

| Method | Display equation | Assumption or boundary |
|---|---|---|
| NIS | ν = z − Hx⁻; NIS = νᵀS⁻¹ν | Under a consistent linear-Gaussian model its reference law is χ². Aetron's selected Running gates are separate. |
| Kalman observation | K = P⁻HᵀS⁻¹; x⁺ = x⁻ + Kν | Cycling H selects two position states. Unobserved velocity is estimated through covariance. |
| Joseph covariance | P⁺ = (I−KH)P⁻(I−KH)ᵀ + KRKᵀ | Numerical covariance behavior can be verified independently. |
| Fritsch–Carlson slope limiter | (α,β) ← (α,β)·3/√(α²+β²) when α²+β²>9 after sign handling | A monotone interval does not determine geographic route truth. |
| Step length | s = h(af+b)+c | Renaudin Eq. 8 form. Aetron coefficients and missing-input means follow a different procedure. |
| Gross energy | kcal ≈ MET × mass kg × supported hours | One standard MET convention. Exact bands and unsupported individual physiology are separate. |

## Benchmark graphic notes

- Use **44.717 m** complete-input Walking MAE on 146 tracks separately from the **36.942 vs 47.199 m** same-wheel Timed Walk comparison on 131 tracks.
- Show Running stationary **17.20% F1**, indoor **0.00% F1** and **99.38%** terminal-moving F1 with class mix and unavailable route/step accuracy.
- Illustrate Cycling corrected RTK clock and withheld fixes. Keep raw and final displayed position comparisons on common native support, and distance and reconstructed-coordinate scores in separate rows.
- Put **1,752/1,752 persisted-field parity** beside **298 mixed Walking sessions with changed live Auto-Pause counts** for the 4 December replay. Cite the strict diagnostic separately.
- Label CiTIUS, MotionSense and the public FDA sample as descriptive component comparisons. Keep the planned wheel trial sheet blank. [Rationale and sources](ALGORITHM_SELECTION_RATIONALE.md#evidence-and-permitted-claims) · [Proposed field study](../app_validation/CLOSURE_PHYSICAL_FIELD_PROTOCOL_20261203.md)
