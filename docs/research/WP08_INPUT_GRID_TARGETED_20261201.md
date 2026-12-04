# WP-08 isolated Xu input-grid diagnostic

**Submitted 2026-12-01 · executable 3d012f43cd347bc58c8233c70598100b708b440b.** The offline diagnostic varies the scalar magnitude grid on the same 50 exposed author recordings. The alternative uses a fixed 20,000 µs grid anchored to the first sample, with linear interpolation within observed bounds. All source gaps were under 37 ms. FIR settings, 15-point mean, 256-point spectral support and peak logic stay fixed. The physical duration of sample-count windows can vary after resampling. [Frozen flags and per-trial outputs](wp08_input_grid_targeted_results_20261201.json) · [Original §§2.1–3.2](https://doi.org/10.3390/rs14122926)

| Existing support | Observed-rate offline | Fixed-50 Hz offline | Difference |
|---|---:|---:|---:|
| Unconstrained, Table 5 labels | 84.85% | 85.23% | +0.37 pp |
| Unconstrained, workbook sensitivity | 85.13% | 85.50% | +0.37 pp |
| Constrained flat Running 11–15 | 98.34% | 98.39% | +0.05 pp |
| All 25 constrained, offline detector | 95.85% | 96.00% | +0.15 pp |

Primary free-hand MAE moves from 31.60 to 30.92 steps per trial, with +30.28 steps signed bias. Fixed 50 Hz remains 13.12 pp below the paper. The exactly 50 Hz stationary fixture produced **110 false steps in both offline arms**. Equality passed and the zero-count guard failed descriptively. The existing Xu runtime stationary regression remains failed. This input-grid diagnostic leaves the original and runtime discrepancy unresolved. [Prior scoped result](WP08_RESULTS_20261201.md)

**DEFER adoption.** FIR edge handling, the threshold interpretation, peak frontier and terminal drain remain separate factors. Preserve the same reference memberships and genuine-running guards.
