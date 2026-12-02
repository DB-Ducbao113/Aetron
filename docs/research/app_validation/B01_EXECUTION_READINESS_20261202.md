# B01 execution readiness — 2026-12-02

Status: readiness audit started; no new empirical scoring executed. Source: existing [AV-07 protocol](APP_EMP_20261202_02_REVISED_PROTOCOL.md), [dataset receipts](dataset_provisioning_receipts_20261202.json), [benchmark matrix](APPLICATION_BENCHMARK_AND_GAP_MATRIX_20261202.md). Frozen runtime 6579d87ca5a98b16307905926d09b44c44c75d19. Preserve supervisor approval gate in AV-07. No runtime changes.

| Cohort | Recorded custody | Offered | Evidence role | Next action |
|---|---|---:|---|---|
| TU Wien Walking RTK | Archive MD5 verified in receipt | 10 device-route pairs | EXPOSED partial-input | Verify local archive and normalized tree; run saved-distance replay per AV-07 after approval |
| TU Wien Cycling RTK | Archive MD5 verified in receipt | 10 pairs, 4 phase-only | EXPOSED partial-input | Verify archive/tree; report phase+code and phase-only separately |
| Oxford WPD | Pinned commit and per-file SHA256 in receipt | 12 traces, 2 people | EXPOSED step adapter | Verify local tree; execute annotated trace benchmark |
| Clemson PedEval | Rights/custody unresolved | 0 eligible | EXCLUDED | Do not score |
| ShakeUnlock | Local provisioning required | 580 conditional | EXPOSED negative controls | Verify authorization and hashes |
| Running route RTK | No eligible dataset established | 0 | BLOCKED | Identify independent licensed reference dataset |
| Unseen Z3 | No protected cohort established | 0 | BLOCKED | Establish exposure-independent split before claims |

## Existing evidence (not new results)
Matrix reports Z2 Walking route-total MAE 2.028 m (10 pairs), Cycling 24.726 m (10 pairs), PedROAM 59.739 m (4 pairs). These are not MAPE and must not be directly ranked against Runkeeper MAPE. Preserve raw-better AEKF position RMSE, Hervanta stationary leakage 10.353/3.047 m, Xu stationary false steps 107, and EC-P6-03 provenance failure. All exposed results remain regression evidence, not independent validation.

## First executable work
1. Reconnect local workspace and verify branch/status, runtime SHA, Flutter/Deno/Python versions and locally gitignored datasets.
2. Run deterministic harness checks: `python -m unittest discover -s tooling/verification/app_validation -v`. This is verification, not empirical scoring.
3. After AV-07 supervisor approval, execute exact per-cohort commands in protocol with production debug override disabled. Preserve missing channels and failed cases; export raw per-route outputs and coverage. Compute session APE/MAPE from independent reference, never from aggregate MAE.
4. Report B01 results by metric, cohort, evidence tier and exposure; N/E for missing truth. Proceed to B04 and B03. B02 MARS and V01 remain deferred.

## Blockers
Local workspace connector returned tunnel-client offline; sandbox cannot resolve GitHub for cloning, and dataset archives are gitignored. Receipts reviewed remotely; local bytes not independently reverified in this session. No Flutter replay or Python test has been claimed executed. The existing AV-07 document explicitly awaits scientific supervisor approval; preserve that distinction from the owner's authorization to start implementation.


## B01 implementation continuation
- Adapter correction: `b488f72`. Cycling pedestrian contribution is now read from `aetron_step_distance_m` only; missing means NOT_AVAILABLE, never inferred zero. Updated evaluator integration regression cases for absent/zero/nonzero (`855dc4a`), not yet executed.
- JSON bridge: [gps_replay_bridge.py](../../../tooling/verification/app_validation/gps_replay_bridge.py) (`18b6f88`), matching the observed Dart runner and Deno worker output schemas. The bridge does not assert that finalizer output has actually been persisted to Isar. Worker-final distance discrepancies are retained for evaluation; mismatched membership/reference/local-distance custody is rejected. Skipped sessions and reference roles retained in suite metadata; carry into final report explicitly.
- [Bridge tests](../../../tooling/verification/app_validation/test_gps_replay_bridge.py) (`4136efb`): **8/8 PASS** on Python in an isolated sandbox using synthetic fixtures, with Git blob hashes matching the GitHub files. This is not a production replay or the full evaluator regression suite.

After AV-07 approval and local environment recovery, run the existing cohort command to generate raw replay JSON, redirect the Deno worker JSON to a separate file, then:
```bash
python -m unittest discover -s tooling/verification/app_validation -v
python tooling/verification/app_validation/gps_replay_bridge.py "$out/tu_wien_walk.json" --worker "$out/tu_wien_walk_worker.json" --protocol-id APP-EMP-20261202-02:TU_WIEN_WALK --output "$out/tu_wien_walk_suite.json"
python tooling/verification/app_validation/app_validation_eval.py "$out/tu_wien_walk_suite.json" --output "$out/tu_wien_walk_eval.json"
```
Repeat for Cycling, using separate files and protocol IDs for phase+code and phase-only cohorts. No new empirical scores; local connector still offline, Flutter/Deno unavailable in sandbox. The original blocker statement above applies to the prior turn; only the newly added bridge's isolated synthetic tests have now run.
