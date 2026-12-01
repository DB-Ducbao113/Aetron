# WP-14 targeted closure submission

**2026-12-01 · For scientific review.** Under [ledger §5.13](RESEARCH_EXECUTION_STATUS.md#513-scientific-supervisor-verdict--wp-14-targeted-closure-and-g04-2026-12-01), both engineering corrections are integrated on `ekf` and both fixed G04 evaluations are complete. The tested runtime pin is [965f9c1](https://github.com/DB-Ducbao113/Aetron/commit/965f9c10da79d72a75ccc040bd2b8f1cb9772a81). [Machine evidence](wp14_closure_evidence_20261201.json) includes frozen code/input digests, per-event source logs, all 28 gaps, all 50 author-trial outputs, all 580 nuisance outputs and test failures. [Integration specification](WP14_CORE_ENGINE_INTEGRATION_20261201.md) · [Citation matrix](SCIENTIFIC_CITATION_APPLICATION_MATRIX.md)

## Integrated engineering evidence

| Correction | Failing-before and passing-after | Verified production boundary |
|---|---|---|
| [EC-14A](https://github.com/DB-Ducbao113/Aetron/commit/88a6de8b96b1254852c8675b86551d902f41e77d) | All six new behavioral cases failed on stock. All six passed after integration, with the fixture identity check passing in both. The same future-capture rejection and following-leg controls passed in the strict 23-case set. | Stream ingress keeps the receipt clock for transport health. It archives active future rows with `_future_at_receipt` appended to the existing source, retaining any `recovery` marker. It refuses to update live capture continuity, anchor, route or health acknowledgement from that future capture. Paused callbacks retain the established paused custody behavior and cannot replace the live anchor with future data. |
| [EC-14B](https://github.com/DB-Ducbao113/Aetron/commit/965f9c10da79d72a75ccc040bd2b8f1cb9772a81) | The two direct reordered DTO cases failed after EC-14A alone and passed after EC-14B. Offered active totals 5, 5, 3, 7 now save exactly seven instead of twelve. Real service-to-Record controls pass together with fixture identity (3/3). | Record consumes monotone **active-session** totals within one workout. The service normalizes raw hardware counter resets and source shifts. This correction does not require raw hardware totals to be monotone. |

In all three GPS modes, the stream is restarted before the future receipt at 8.250 s (capture 11.500 s). That receipt does not acknowledge recovery or change measured distance/position. The valid 9.300 s fix acknowledges recovery and reseeds without a cross-gap chord, then the following 10.300 s fix adds 2.226390 m. The paused cases inject a callback after pause begins and before cancellation. The future preview/anchor remains unchanged, and the first valid post-resume edge follows a zero-meter reseed. New recovery tests required a bounded fake-clock wait for the restarted stream and a mocked preferences plugin. Early harness errors and digests are retained separately from the six behavioral red/green cases.

The real step service rebased a raw counter from 1005 to 3 without spending a step, rejected duplicate and reversed samples, and advanced Record from five to seven on the next legitimate delta. Counts observed during pause stayed excluded. A cumulative update known to close before resume moved the service frontier to nine without adding Record steps. The next accepted publication moved Record from seven to ten, with no re-credit of the delayed two. A new workout reset to zero and saved four steps from a new raw baseline. An actual Forest Oak partial flush delivered 14 steps with 6.750 s of observed support at the adapter handoff. Record credited six whole supported moving seconds and retained the counts. The OS baseline added zero steps, the next distinct positive update added four, and 18 steps were saved. These tests model transport at the adapter boundary. Opaque pause-straddling batches and native device delivery remain unresolved.

## Worker and WP-15/16 handoff

The canonical worker preserved saved time and counts **23/23**, and exact distance **20/23**. It also retained exact client kilometers in all six new future/paused cases and all 28 pinned GNSS custody routes (24 primary and four Cycling sensitivity). The 28-route check replayed the actual worker on the hashed saved-client records and compared raw audit amounts with the prior result. It reused the client artifacts. Raw worker audit applies its existing parsed-instant order and recovery breaks. In each future/recovery fixture it shows three recovery-crossing breaks and one 2.22 m valid audited segment. The raw marker carries provenance. The worker does not interpret `_future_at_receipt` as an exclusion rule. [Raw versus canonical traces](wp14_closure_evidence_20261201.json)

| Pure step-only case | Client saved m | Canonical m | Claim-stripped replay m | Reported moving s |
|---|---:|---:|---:|---:|
| Walking counter-order | 5.278465 | 0 | 5.278465 | 0 |
| Running counter-order | 8.494139 | 0 | 8.494139 | 1 |
| Walking wall-reversal | 4.524398 | 0 | 4.524398 | 1 |

The canonical reason for all three is `mixed_or_step_claim_not_corroborated_archive_preserved`. Its reconciliation audit reports zero `server_raw_distance_km`. Removing the claim triggers a different existing indoor branch that can return submitted fallback distance. The nonzero results do not establish raw GPS measurement or independent step-route distance. The three outcomes must remain distinct.

WP-15 should define persisted metrics with explicit elapsed time, supported moving time, confirmed stationary time where established, and missing/unknown active coverage. Incomplete support yields a partial moving estimate. It cannot turn unknown intervals into confirmed stops or a measured zero for energy. Preserve raw and projected/capture/receipt clocks, true-zero versus unavailable cadence, source generation, ownership, and precision with optional values and a versioned legacy interpretation. Use supported time unions and distinguish pause from measurement loss. Treat publication-derived raw step interval boundaries as custody only. WP-16 should verify client claim identity and custody, worker selection/rejection reason, available coverage and exact source ownership before changing step-only reconciliation. Preserve the three rejections as regression cases. Keep reported-but-unverified data and canonical validation status separate during retry and sync. [Current worker and coverage contracts](WP14_CORE_ENGINE_INTEGRATION_20261201.md#mode-and-transition-contract)

## Approved fixed ULISS comparison and H3/H4

[Execution manifest and per-gap scores](wp14_closure_evidence_20261201.json) at [2807160](https://github.com/DB-Ducbao113/Aetron/commit/2807160e59ab09ba8509b3da37017ced0e1055f6). Inputs match the approved V2.1 trees and all six TEST_01–06 IDs. The explicit projector allows the anchor and prefix through `start`, discards all GNSS fields in `(start,end]`, and verifies 280 withheld fixes across 28 windows. History is fed in order, with an independent read-only foot scorer opened after each session inference. All 28 registered windows and 280 reference epochs remain. In the historical schedule, one extra TEST_01 boundary was excluded because the first fix arrived six seconds after it, outside the existing one-second eligibility rule. One TEST_01 window has no supported inherited heading and both PDR projections abstain for its ten epochs. GNSS-only emits no position within any gap. No mask, hidden fix or reference coordinate is passed to the estimator. The first observed NAV-PVT return is one second after the mask for all 28 windows. This is sampling geometry in replay, with physical recovery latency pending.

| Arm | Position epochs out of 280 | Scalar epochs out of 280 | Position RMSE m | Endpoint RMSE m | Gap-distance MAE m |
|---|---:|---:|---:|---:|---:|
| GNSS-only during gap | 0 | 0 | — | — | — |
| Last-anchor hold | 280 | — | 8.012 | 12.853 | 12.764 |
| Velocity hold | 280 | — | 5.912 | 9.622 | 2.535 |
| Step-only | 0 | 280 | — | — | 2.774 |
| PDR with inherited heading | 270 | — | 4.889 | 7.984 | 2.877 |
| Gyro-heading PDR | 270 | — | 4.183 | 6.524 | 2.877 |

Step-only integrates per-second estimated m/step × spm/60 from the same historical cadence proxy. It emits no geographic pose. The 22 zero-cadence bins are model outputs with usable accelerometer samples, not confirmed stops. Path-length scores for positional comparators use chords including the shared anchor at time zero. Distance is reported only on a fully covered gap. Hold and velocity aggregate values match the existing historical benchmark. The published historical PDR values with a default heading are retained as prior scoped evidence. The fixed projector here is used once to add scalar and missingness arms, per-gap paired scores and return checks. The prior runner is not invoked. The experimental object supplies both PDR egress arms, with IGG/IAE on, IMM and IOD off, and separately supplies velocity hold with PDR off. It gives the next GNSS-only position, velocity and NIS exactly on all 28 reacquisitions. These are outputs of the unmodified object in research, with no fused posterior claim.

- **H3 joint screen fails.** On the 27 matched gaps, gyro PDR lowers positional RMSE from **6.020 to 4.183 m** and raises distance MAE from **2.611 to 2.877 m**. It also loses ten position epochs relative to velocity hold. S2 increases gap-distance MAE from 0.492 to 2.614 m despite lower positional RMSE. The exact original Rehman reproduction and full-route evaluation remain blocked.
- **H4 component screen met on this exposure.** On common coverage, gyro improves positional/endpoint RMSE over inherited heading (4.889→4.183 m and 7.984→6.524 m). Gap-distance MAEs agree to six decimal places (2.876906417 versus 2.876906179 m), with the tiny numeric difference from local propagation/chording. Both arms retain 270 position epochs. TEST_02 and TEST_03 worsen in position against inherited heading. These are descriptive outcomes under a common schedule. System-level H4, physical latency and independent efficacy remain unresolved.

## Streaming Xu · approved guard verdicts

Both approved commands ran against the manifest code and inputs. Preflight matched all 50 source hashes, both label versions, all 580 negative members and exact observed spans. The 580 stock trial counts, durations and timestamp-order removals also match the previous reviewed outputs. Every trial's absolute error uses its own count label and every nuisance rate divides by admitted duration. Runtime event recall and cross-device timing are outside these labels. [Frozen protocol](WP08_WP09_STREAMING_G04_20261201.md) · [Per-trial outputs and complete guard data](wp14_closure_evidence_20261201.json)

| Guard | Stock → fixed result | Verdict |
|---|---|---|
| Free-hand lower MAE, equal support | 25/25 each. Table 5 MAE 29.44→4.84 steps, accuracy 85.97→97.70%. Workbook MAE 29.08→4.64, accuracy 86.24→97.82%. | **PASS**, both labels |
| Running 11–15 group MAE | 3.00→4.80 steps, accuracy 98.69→98.07%. | **FAIL** |
| Running 11–15 per-trial ≤1 additional absolute error | ID 11 error 4→13, ID 13 error 1→5. | **FAIL**, 2/5 exceed the guard |
| Stroll 01–05 group MAE | 6.00→2.60 steps, accuracy 96.61→98.56%. | **PASS** |
| Stroll 01–05 per-trial ≤1 additional absolute error | ID 4 error 3→5. | **FAIL**, 1/5 exceeds the guard |
| Positive-count retention in both genuine-motion strata | Stock-positive counts remained positive in all 10/10 guard trials. | **PASS** count-level only |
| ShakeUnlock sitting | 7,237→5,118 detections, **61.46→43.47/min**, 7,064.724 s. 290→289/290 trials positive. No participant increases. | **PASS** |
| ShakeUnlock standing | 7,216→5,126 detections, **71.42→50.74/min**, 6,061.837 s. 289→289/290 trials positive. No participant increases. | **PASS** |
| Seed-42 stationary | 107→0 emissions. | **PASS** candidate. Shipping regression still fails. |
| Component lifecycle | Ordered, unique, causal timestamps. Duplicate/reversed stamps, reset, sample gap and malformed input controls pass. No terminal drain added. | **PASS** at the component boundary |

The fixed cap is an L3 adaptation of Xu Table 1. Xu §3.1 uses the adaptive minimum, and neither the online candidate nor the offline diagnostic establishes faithful reproduction. The running and stroll failures trigger the predeclared decision to **DEFER adoption**. The nuisance improvement does not establish robustness to all non-locomotion. No thresholds were tuned after the run. [Original Xu source, Table 1 and §3.1](https://doi.org/10.3390/rs14122926)

## Local regression and closure decision

| Verification | Result at the integrated runtime |
|---|---|
| Flutter analyze | 0 issues |
| Strict WP-14 plus fixture and estimator witness | 25/25 |
| Future ingress / real step service | 7/7 and 3/3, including fixture identities |
| Shared / following / capture / cadence | 18/18, 4/4, 4/4, 3/3 |
| Affected Flutter | 114 passed, 1 optional skip |
| Full Flutter with available P0 fixtures | 883 passed, 24 skipped, 4 failed. Confirmed stock Xu stationary failure, two missing live iPhone database fixtures and one unusable iPhone archive. |
| Deno and worker custody | 53 tests passed. The 23-case reconciliation and 28 pinned saved-distance results are separate from the test count. |

The integrated replay commands use `flutter test --no-pub --concurrency=1 --dart-define=FLOWFIT_DEBUG_LOCATION=false --reporter expanded test/wp12_record_causal_replay_test.dart` with `AETRON_WP12_RECORD_OUTPUT` set to a fresh trace. Select `AETRON_WP14_CONTRACT=true`, `AETRON_WP14_FUTURE=true` or `AETRON_WP14_STEP_SERVICE=true` separately, each with `AETRON_WP14_STRICT=true`. Add `test/wp14_estimator_state_contract_test.dart` for the 25-assertion run. Use the same harness bytes on the pre-correction runtime to reproduce the red arms. The Deno harness `tooling/benchmark/wp14_record_worker_replay.ts` accepts a trace and the matching fixture path. The [machine manifest](wp14_closure_evidence_20261201.json) has pins and log digests, the ULISS command and exact configuration. The [Xu protocol](WP08_WP09_STREAMING_G04_20261201.md) provides the two approved commands.

**KEEP** EC-14A/B within their tested bounds, reviewed source ownership and advisory IOD. Cycling retains zero pedestrian distance. **DEFER** experimental position egress adoption, H4 system conclusions, honest partial moving-time schema, worker step-only policy and all Running step-distance authority claims. Shipping Xu noise, live Oak Auto-Pause timing, static GPS leakage, stale/reversed/invalid recovery edge cases, startup-lock/preview, real clock skew, pressure freshness and actual device behavior remain restricted. **BLOCKED** for full Rehman reproduction, protected Z3 and physical efficacy. P5 closure awaits supervision and P6 remains gated.

[Integrated diff](https://github.com/DB-Ducbao113/Aetron/compare/6901c429a8fdd2f4b8d49a563d09f78db70f03c0...965f9c10da79d72a75ccc040bd2b8f1cb9772a81)
