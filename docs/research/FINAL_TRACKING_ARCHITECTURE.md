# Final tracking architecture

```mermaid
flowchart LR
  GPS[Recorded GNSS observations] --> V[Acquisition and causal validation]
  V --> A{Activity}
  A -->|Walking| K[Caramaschi two axis Kalman adaptation]
  K --> H[Haversine edges]
  A -->|Running| I[Adaptive IIR speed adaptation]
  I --> SD[One speed integrated distance]
  A -->|Cycling| B[Bicycle quality subset and Haversine]
  V --> Map[Independent route geometry]
  N[Native pedestrian counter] --> P{iOS or Android}
  P -->|iOS| M[Captured native metre spans]
  P -->|Android Walking| W[Pratama measured height]
  P -->|Android Running| R[Measured profile or unavailable]
  H --> L[Exclusive interval distance ledger]
  SD --> L
  B --> L
  M --> L
  W --> L
  R --> L
  Sensors[Available sensor evidence] --> E[Corroborated Indoor Outdoor Uncertain]
  E -->|Walking and Running advice only| Control[Separate source availability authorization]
  Control --> L
  L --> Canonical[Live final Isar JSON worker canonical result]
  Canonical --> UI[Existing summary history statistics details]
```

Cycling starts GPS without pedometer or environment classification. Walking and Running preserve bidirectional handover, missing sensors, delayed native batches, counter reset and pause/resume. A quality-rejected fix invalidates the next metric edge; a recovery sample anchors without drawing or crediting a gap chord. Running consumes every valid speed observation, including zero speed with repeated coordinates. Its route distance is never added to speed-derived distance.

Environment is descriptive sensor evidence and never directly grants a distance source. Missing classifier calibration abstains. Missing measured Android Running profile or iOS native distance withholds distance. Android Walking uses explicitly measured height and known coefficient category; it is an uncalibrated population estimate.

The actual Record integration is verified through finalization, isolated Isar persistence and the deterministic worker. The public benchmark invokes actual Dart domain services and reports its narrower scope; it does not claim public recordings exercise mobile permissions, background acquisition, cloud services or physical crossings.
