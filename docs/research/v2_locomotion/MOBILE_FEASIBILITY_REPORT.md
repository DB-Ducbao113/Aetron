# Mobile Feasibility Report — AETRON Research V2

- **Physical iPhone CPU / Memory / Battery / Thermal Status:** **`NOT TESTED`** (No physical iPhone or macOS Xcode profiling executed; no battery improvement claimed).
- **Host Microbenchmark Environment:** Windows host, pure Python 3.14.7 stdlib (zero C/SIMD/BLAS acceleration) — provides conservative upper-bound latency estimates relative to compiled Dart AOT / Swift vDSP.

---

## 1. Algorithmic Complexity & Resource Profile

| Candidate | Required Sensors & Rate | Causal Window | Update / Hop Interval | Startup Latency | Memory Footprint (Ring Buffer + Model) | Computational Complexity per Hop | Measured Host Latency (Pure Python 3.14) | Offline Operation | Missing-Channel Behavior |
|---|---|---|---|---|---|---|---|---|---|
| **C1 (P17 Casado 2020)** | Accel + Gyro @ `100 Hz` | `2.5 s` (`N = 250`) | `1.25 s` (`50%` overlap) | `2.5 s` | `~12 KB` ring buffer + `~50–500 KB` small RF/Logistic model | `O(N log N)` (`256`-pt radix-2 FFT) + `O(N)` stats | **`10.530 ms`** / hop (`0.84%` of `1.25 s` hop) | `100%` Offline | `UNKNOWN` if Gyro absent (or Accel-only fallback only if explicitly preregistered) |
| **C2 (P18 Rodríguez 2018)** | Accel (`lacc_z`/mag) @ `50 Hz` | `2.0 s` (`N = 100`) | `1.0 s` | `2.0 s` + 1–2 Bayes steps (`~3–4 s`) | `~4 KB` ring buffer + small SVM ensemble | `O(N)` stats + `O(K·d)` SVM | **`0.113 ms`** / hop (Bayes + std only) | `100%` Offline | `UNKNOWN` on gap |
| **C3 (P19 Kang 2018)** | 3-axis Gyro @ `20 Hz` | `3.2 s` (`N = 64`) | `1.2 s` (`hop = 24`) | `3.2 s` | `< 2 KB` ring buffer, **`0 KB`** model weights | `O(64 log 64)` (`~384` complex ops) | **`1.691 ms`** / hop (`0.14%` of `1.2 s` hop) | `100%` Offline | `UNKNOWN` if Gyro absent or gap `>= 3.2 s` |
| **C4 (Apple Core Motion)** | OS M-series coprocessor | OS managed | Event-driven | **`3–10+ s`** delivery delay (backdated `startDate`) | OS managed | Negligible app CPU | **`NOT TESTED`** (device-only) | `100%` Offline | Emits `unknown` flag; flags non-mutually-exclusive |
| **C5_PROTO (Accel+Gyro Spectral)** | Accel + Gyro @ `50 Hz` | `2.5 s` (`N = 125`) | `1.0 s` | `2.5 s` | `~6 KB` ring buffer, **`0 KB`** learned weights | `O(128 log 128)` (two 128-pt FFTs) | `< 6 ms` / hop (half of P17 `N=250`) | `100%` Offline | `UNKNOWN` if Accel/Gyro missing or gap `> 0.5 s` |

---

## 2. Deployment Constraints & Unverified Device Risks

- **No Cloud Inference:** All candidates run 100% offline on-device.
- **iOS Background Sensor Throttling (`NOT TESTED`):** As audited in `BASELINE_CAUSAL_PATH_AUDIT.md`, `ResearchWalkingStepSensorAdapter` already monitors `sensors_plus` stalls with a 2 s watchdog. Adding a gyroscope stream (`sensors_plus` `gyroscopeEventStream` or native `CMMotionManager`) requires physical iPhone background verification (screen-locked, 30+ min workout) before any production recommendation.
- **Battery Impact:** **`NOT TESTED`** — adding continuous 20–50 Hz gyroscope sampling increases hardware sensor power draw relative to accelerometer-only V1; must be measured physically on iPhone during Stage F.
