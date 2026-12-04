# WP-10/WP-11 targeted G04 addendum — cadence availability to recorded distance

**Approved and executed under [§5.9](RESEARCH_EXECUTION_STATUS.md#59-scientific-supervisor-verdict--targeted-execution-and-engineering-correction-2026-12-01).** [Executable test-only patch](wp11_cadence_availability_proposal_20261201.patch), SHA-256 `7d1e339cfda94d811ed5c79bc62d4e12fd4229148280ce2dbad94aeae87ddeec`. Baseline seam execution at `a51c75d` and consolidated execution at `24752b4` each passed all three assertions including fixture identity. [Run evidence](p2_p4_closure_20261201.json)

Both synthetic arms reuse the C01 immediate-delivery timestamps and step counts with a 175 cm profile, Forest Oak provenance and identical receipt clock and route setup. One omits the cadence scalar. The other offers 120 spm on the first and subsequent active updates. Missing-cadence frequency 1.8835808833567846 Hz is the existing population assumption. The 120 spm input becomes 2 Hz and exercises the existing adaptation of Renaudin Eq. 8. Coefficients and receipt schedules match between the original and consolidated runners. [Renaudin Eq. 8](https://doi.org/10.3390/s120708507) · [Coefficient and transfer evidence](WP11_RESULTS_20261201.md)

| Input | Saved steps | Adaptive steps | Step distance (m) | Saved distance (km) |
|---|---:|---:|---:|---:|
| Unavailable cadence | 40 | 0 | 30.03944913211804 | 0.03003944913211804 |
| Synthetic 120 spm | 40 | 40 | 31.121383258660703 | 0.031121383258660703 |

Both runs preserve these distances at the approved 1e−10 m arithmetic tolerance and exact saved-km conversion. This fixture carries no observation intervals. Elapsed time remained 21 s in each arm. Moving time and kcal went from 11 s and 2 kcal in each arm to zero supported moving seconds and zero kcal under the new evidence requirement. The availability overlay does not measure sensor cadence or route accuracy. Synchronized labeled native data and protected evaluation remain blocked.

Run the existing Record test with `AETRON_WP11_CADENCE_CONTROL=true` and `AETRON_WP12_RECORD_OUTPUT` pointing to a fresh file. The 17-case baseline, capture control and three-case worker modes use separate invocations. [Consolidated run and restrictions](P2_P4_CLOSURE_20261201.md#record-accounting-and-cadence)
