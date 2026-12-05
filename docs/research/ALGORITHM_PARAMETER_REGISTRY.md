# Selected configuration and parameter provenance

The selected method table is [FINAL_SELECTED_ALGORITHMS.md](FINAL_SELECTED_ALGORITHMS.md). Code constants are frozen before scoring, without dataset-score optimization.

| Parameter | Value / units | Provenance |
|---|---|---|
| Walking state / observation | [position m, velocity m/s], A=[[1,dt],[0,1]], H=[1,0] | Caramaschi §3.3; independent longitude/latitude axes expressed in local metres to keep Q/R units consistent |
| Walking Q | [[36,12],[12,4]] per 1Hz update | Published std_pos6m/std_speed2m/s, Eq.8 |
| Walking R | reported accuracy_m² | Published confidence-interval definition; selected path bypasses historical covariance inflation |
| Walking P0 / v0 | diag(first-used accuracy²,4), 0m/s | Aetron initialization; original full convention unavailable |
| Walking sampling | causal current observation after >=1s accumulated observed time, actual dt | Aetron real-time adaptation of published 1Hz processing; no future interpolation, no filler observations |
| Coordinate projection | local east/north, radius6378137m; longitude wrap | Engineering unit adapter; pole reanchor at origin latitude magnitude >=89.999 degrees; not a geodesic claim |
| Running structure | two cascaded second-order Butterworth IIR biquads | Published second-order cascade structure; coefficients are Aetron adaptation because original sets are unavailable |
| Running cutoff | min(0.1,0.4/dt)Hz | Aetron explicit 10s smoothing period for 1Hz trend observations; cap below Nyquist on irregular samples. No development score fit or paper attribution for this number. |
| Running pace reset | abs(new-previous observed speed)>=3/3.6m/s | Published3km/h trigger adapted to available speed; unavailable accelerometer/satellite switching is not simulated |
| Running distance | filtered speed_mps × actual interval seconds | Aetron causal backward rectangle; seed/missing/rejected/pause spans reanchor; route remains independent |
| Cycling quality | speed>25m/s, accuracy>50m rejected | Lißner & Huber causal subset; inherited independent validation also applies |
| Haversine radius | 6378137m | Existing verified Geolocator/worker parity convention |
| Walking population stride | male0.415H; female0.413H; H metres | Owner-approved Pratama Eq.3; missing measurements unavailable |
| Running stride | sum(measured development metres) / sum(Android native counter increments), native count and distance separately validated, profile-specific | Owner-required effective metres-per-native-count adaptation; pending actual physical profile, no coefficient invented |
| Environment daylight | 2000lux + independent corroboration | IODetector source threshold adapted to multi-cue authorization |
| Other environment thresholds | absent until a valid device development profile is supplied | No arbitrary or unverified cross-platform threshold installed; Uncertain is a valid output |

The current benchmark freezes absence of unsupported profiles as well as numerical parameters. Missing calibration remains an explicit configuration state; it does not gate unrelated components. New physical calibration later requires a new configuration receipt and separate evaluation sessions.

Authoritative interpretation: [consolidated report, section 6](AETRON_FINAL_RESEARCH_REPORT.md#6-scientific-equations-and-parameter-provenance). The native-count denominator is implemented in both the guarded calibrator and packet diagnostics. Manual/video references remain separate count-validation evidence; no Running profile is installed.
