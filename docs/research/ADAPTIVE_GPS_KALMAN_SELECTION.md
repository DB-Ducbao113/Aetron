# Adaptive GPS Kalman selection — 2026-12-05

Status: **preserved reference-code comparator**. Record currently selects the four-state extended Kalman filter with adaptive GNSS correction and bearing-ledger distance for Walking, Running and Cycling. Tracelet and the [One Euro candidate](ADAPTIVE_GPS_CALIBRATION.md) remain explicit comparison modes. The complete software port, original parameters and verified vectors are retained. Integrated independent System Benchmark and physical accuracy remain NOT TESTED.

## Bounded source decision

- Mathematical source: R. E. Kalman, *A New Approach to Linear Filtering and
  Prediction Problems*, Journal of Basic Engineering 82 (1960), 35–45,
  https://doi.org/10.1115/1.3662552.
- Concrete application implementation: Ikolvi/Tracelet, Apache License 2.0,
  pinned commit `0f39237096d7528a09a75f20a54e1983d6dd8a07`,
  [`sdk/rust-core/core/src/algorithms/kalman.rs`](https://github.com/Ikolvi/Tracelet/blob/0f39237096d7528a09a75f20a54e1983d6dd8a07/sdk/rust-core/core/src/algorithms/kalman.rs).
  The upstream repository ships [`algorithms/kalman_test_vectors.json`](https://github.com/Ikolvi/Tracelet/blob/0f39237096d7528a09a75f20a54e1983d6dd8a07/algorithms/kalman_test_vectors.json).
- Dart port:
  `lib/features/workout/domain/services/kalman/tracelet_position_kalman.dart`.
  Explicit comparator: `GpsSmoothingService(algorithm: GpsSmoothingMode.traceletCv)` retains this candidate. The `forActivity` default uses `GpsSmoothingMode.ekf4State` with correction enabled and the bearing ledger. December baselines, accepted-GNSS, fixed-alpha and the other modes require explicit selection.

This is the **fully specified fallback Kalman implementation**, selected after
the Caramaschi 2024 walking comparison and previously investigated references
failed the complete original-code/parameter gate. Tracelet has complete runnable
configuration and permissive source license; it is not the author code of
Kalman (1960), and no peer-reviewed Tracelet-specific fitness evaluation was
found. Do not attribute the application constants to the 1960 paper.

## Original, unchanged numerical specification

Coordinates: origin at first accepted `(latitude, longitude)`; translate
subsequent fixes to local north/east metres using `111320 m/degree` latitude
and `111320*cos(latitude_origin)` longitude. State:

`x = [east_m, north_m, east_velocity_m/s, north_velocity_m/s]^T`

Let `dt` be **the positive difference between successive sensor timestamps in
seconds**. Initial state and covariance:

```
x0 = [0, 0, 0, 0]^T
P0 = diag(a0², a0², 100, 100)
a = max(platform_horizontal_accuracy_metres, 1.0)
F = [[1,0,dt,0],[0,1,0,dt],[0,0,1,0],[0,0,0,1]]
H = [[1,0,0,0],[0,1,0,0]]
R = a² I2
Q = 3² * [[dt⁴/4,0,dt³/2,0],
          [0,dt⁴/4,0,dt³/2],
          [dt³/2,0,dt²,0],
          [0,dt³/2,0,dt²]]
x- = F x
P- = F P Fᵀ + Q
K = P- Hᵀ (H P- Hᵀ + R)⁻¹
x+ = x- + K (z - H x-)
P+ = (I - K H) P-
```

The reference uses direct covariance subtraction rather than Joseph update;
the port deliberately retains this. It ignores repeated/out-of-order fix
timestamps, uses the incoming accuracy and does not interpolate through gaps.
Record reanchors its filter at already detected GPS boundary gaps. No per-mode
Q/R/P0 tuning, old ekf constants or added AEKF feedback was used.

## Scientific caveats and verification gates

1. A phone's reported `horizontalAccuracy` is an API uncertainty radius, not
   proof of an unbiased independent one-sigma Cartesian Gaussian observation.
   Mapping it to `a²` is the published **software reference rule**, not a
   calibrated covariance for all phones and environments.
2. The local flat projection and fixed latitude origin become unsuitable for
   long routes, polar trajectories and antimeridian crossings. Workout
   acceptance/gap semantics need to bound these cases. No new invented
   geographic reset threshold is introduced here.
3. `GpsSmoothingService` currently retains historical source-independent
   stationary detection, display append thresholds and a 5-second gap
   boundary; these were **not inherited from Tracelet** and require a separate
   rule-source/calibration audit before claiming the complete pipeline is
   free of earlier tuning. The Kalman state/parameters themselves are isolated.
4. The paper establishes Kalman's estimator; there is no demonstrated
   domain-specific accuracy for this Tracelet configuration on Aetron's
   Walking, Running and Cycling. The independent System Benchmark and physical
   route measurements must measure these separately.
5. `test/adaptive_tracelet_kalman_test.dart` checks an analytically derived
   two-fix gain with original F/Q/R/P0, causal timestamp policy, initialization,
   reset, accuracy floor, input validation and Record per-mode selection.
   It also checks every sequence against the **position-range envelopes** in
   the pinned upstream `test/fixtures/tracelet_kalman_source_vectors.json`
   (initialization, CV motion, low-accuracy spike and reset). Those original
   vectors supply bounds rather than exact emitted positions or full covariance
   trajectories, so exact Rust/Dart state parity remains NOT VERIFIED.
   Dataset comparisons and physical-device verification remain separate gates.
