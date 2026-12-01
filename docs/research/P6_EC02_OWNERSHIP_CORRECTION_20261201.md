# EC-P6-02 Record ownership correction

**Ready for integrated scientific review.** Host execution now limits estimated GPS time to eligible accepted edges within positive ticks, removes ambiguous Oak wall-clock support, and leaves unmatched meter/time metrics unavailable. Versioned Record copies the terminal time projections from its saved result. Legacy scalar callers keep their existing values and carry no manufactured v1 coverage block. [Supervisor authorization §5.20](RESEARCH_EXECUTION_STATUS.md#520-scientific-supervisor-verdict--independent-p6-evidence-and-targeted-correction-authorization-2026-12-01) · [Machine results](p6_ec02_ownership_correction_results_20261201.json) · [Ownership implementation](https://github.com/DB-Ducbao113/Aetron/blob/6579d87ca5a98b16307905926d09b44c44c75d19/lib/features/workout/presentation/screens/record/workout_motion_accounting.dart#L191-L326)

## Actual consumer contract

- Record journals positive meter contributions at the point they are accepted. It maps eligible ordered capture endpoints into their owning active GPS epoch, then intersects each edge with the existing positive GPS ticks on that epoch. Neither isolated ticks nor silence extends the support. This is bounded policy-estimated motion inside admitted displacement, without a continuous-motion ground-truth claim. A recorded distance with an incompletely covered edge is still preserved. Aligned moving rates and energy require all contributing meters, the same support, and no conflicting source/clock evidence.
- Manual pause, fallback and wall reversal establish separate active epochs. Oak spans are placed only where they can identify one compatible step-fallback epoch that existed by receipt. A competing interval is left unknown, including the case of two matching wall-clock epochs. An ambiguous report cannot erase unambiguous earlier reports received before the later epoch existed. Duplicate spans do not increase the union. A known subsequent plugin source does not inherit earlier live speed as movement evidence or authorize a late Oak interval. Existing count and distance decisions remain separate from time evidence.
- Oak and native step totals cannot identify which accepted distance belongs to particular supported intervals. A complete Oak time partition therefore supplies estimated time without matched step distance, moving pace, moving speed, or gross energy. Actual reported live cadence can still be displayed. Durable cadence remains unavailable without a compatible numeric basis. GPS algorithm labels remain in route audit provenance. They no longer serve as step generations.
- Record supplies exact millisecond active-time and available-energy state to its live consumers, freezes weight when sealing stop, and attaches the saved coverage to its finished view. Where alignment is present, finalizer energy uses the exact supported duration and matched recorded meters. Unavailable modern energy has zero as the non-nullable compatibility scalar and unavailable metadata. Legacy direct calls retain their numeric recomputation, including a legacy zero scalar without stationary meaning.

## Measured correction

| Independent case | Previous runtime | Corrected runtime |
|---|---|---|
| Outside tick | 1,000 ms supported, 800 unknown, 5.550 m aligned | 950 ms supported from 50 to 1,000, 850 unknown, same 5.550 m **unaligned** |
| Stale GPS | 6,000 ms supported, 500 unknown | 450 ms supported from 50 to 500, 6,050 unknown, same 1.500 m bounded to actual eligible edge |
| GPS control | 1.500 m preserved | Same distance and zero steps, 450 ms eligible edge support |
| Delayed Oak | 4,400 ms support, 2,900 unknown, partial cadence and 1 kcal despite unavailable metadata | Same support, 20 steps and 15.020 m. Cadence and energy unavailable, 0 kcal serialization sentinel |
| Complete Oak | 3,000 ms support, 6.033 m falsely aligned | Same support and meters, **unaligned**, no moving rate/cadence/energy claim |
| Overlapping Oak wall epochs | One 400 ms span credited twice | **0 supported ms** for the ambiguous span, 4,800 unknown, 1,000 ms manual pause, same count and meters |
| Mixed handoff | 3,150 ms support, including held GPS speed in the next lane | 2,250 ms support from 450 GPS + 1,800 Oak, 1,250 unknown, same 7.508 m unaligned |
| Omitted snapshot, both paths | Fabricated 6,000 ms, compatible wall clock and GPS or Oak source | **Legacy absent**, original 10 s elapsed, 6 s moving, 12 m and 17 kcal retained |

The two old independent assertions used 1,000 ms for the outside-tick case and 2,800 ms for the mixed case. Those bounds included unsupported time before the first capture or after the last GPS edge. The separately specified assertions require the precise interval intersections without changing any injected event, distance/count guard or availability expectation. Exact original fixture remains 7 pass / 2 fail under those superseded expectations. With the narrow assertion adapter, all nine pass. [Independent frozen fixture](p6_alignment_independent_fixture_20261201.patch) · [Coverage assertion adapter](p6_ec02_coverage_oracle_adapter_20261201.patch)

The unchanged strict replay reports 24/25. The remaining historical assertion expected four moving seconds in the Walking terminal case from old held plugin speed, with an Oak proof span delivered after that capture epoch. The new result retains the two seconds of earlier eligible Oak support, terminal delta zero, three flushed steps, scalar meters and no invented route. The separate strict adapter expects two seconds and retains every other condition. Adapted strict is **25/25**, including the fixture and estimator witness. Across the 23 shared IDs, saved client distance, steps, raw GPS counts and step interval counts are exactly equal to the historical strict fixture outputs. Moving-second projections decrease in 17 records, as expected when unsupported ticks are removed. Canonical worker selection and its v1 historical fixtures belong to the integrated comparison. [Strict assertion adapter](p6_ec02_strict_oracle_adapter_20261201.patch) · [Pinned prior worker and client evidence](wp14_closure_evidence_20261201.json)

Prior shared, following-leg, Oak capture, cadence, future ingress and step-service scopes pass **18/18, 4/4, 4/4, 3/3, 7/7 and 3/3** respectively. The default P6 harness is **13/13** after explicitly asserting legacy absence and withholding the 50 ms startup and 1,000 ms terminal silence from the all-mode positive time control. Its existing legacy energy scalars and mode/seam inputs are unchanged. Scoped analyzer is clean.

## Reproduce

Use an isolated checkout of the reviewed implementation and Flutter 3.47.1 / Dart 3.13.1. For exact historical replay, copy the original P6 test file from `0991a8c` before applying the frozen independence fixture with `git apply --unidiff-zero`. The optional review adapter applies only after the frozen fixture is present. These files are intentionally separate from the default suite. Restore the baseline test bytes after either diagnostic.

```sh
flutter test --no-pub --concurrency=1 --reporter expanded \
  --dart-define=FLOWFIT_DEBUG_LOCATION=false \
  --plain-name 'independent EC-P6-02' test/p6_m1_m3_m4_metrics_contract_test.dart

AETRON_WP14_CONTRACT=true AETRON_WP14_STRICT=true \
AETRON_WP12_RECORD_OUTPUT=/tmp/p6-ec02-strict.json flutter test --no-pub \
  --concurrency=1 --reporter expanded --dart-define=FLOWFIT_DEBUG_LOCATION=false \
  test/wp12_record_causal_replay_test.dart test/wp14_estimator_state_contract_test.dart
```

The prior tests use the same Record command with the designated environment selector, a distinct output path and only the Record test file. Use `AETRON_WP05_RECORD_FOLLOWING`, `AETRON_WP12_CAPTURE_CONTROL`, `AETRON_WP11_CADENCE_CONTROL`, `AETRON_WP14_FUTURE`, or `AETRON_WP14_STEP_SERVICE` set to true. Set strict for the two WP-14 overlays. The default shared command leaves selector flags unset. Raw console logs and test trace digests are recorded separately from the reduced metrics.

This correction uses deterministic synthetic observation timelines and the actual Record path. It supplies no physical iPhone clock, foot-contact, energy, or long-duration resource validation. G08 remains failed globally, protected evaluation blocked and P7 gated.
