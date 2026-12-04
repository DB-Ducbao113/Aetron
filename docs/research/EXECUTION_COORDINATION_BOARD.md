# Aetron Core Engine — Multi-Agent Execution Coordination & Task Lock Board

**Last updated:** 2026-12-05 00:02 +07:00
**Integration branch:** `ekf`
**Baseline SHA (`BASE` for Benchmark 1A `pre` arm):** `406d701f449913e56cd2f76d2ded38057671e0d3` (`32fc021` is an ancestor)
**Latest observed `origin/ekf` at board creation:** `5e93b288f2e73dae3e0dbcf9d0a476df9169884b`
**Target release status:** `DEVELOPMENT CANDIDATE — NOT FROZEN` (do NOT merge, push, or deploy to `main`)

---

## 1. Multi-Agent Claim & Mandatory Skip Rules

All agents (this workspace agent and any external/parallel agent) MUST follow this protocol before modifying any file on `ekf`:

1. **Sync & inspect first:** Run `git status --short`, `git fetch origin`, and read this file (`docs/research/EXECUTION_COORDINATION_BOARD.md`). Synchronize with `origin/ekf` without overwriting uncommitted work.
2. **Mandatory skip rule (`IN_PROGRESS` lock):** Any task marked `IN_PROGRESS` is currently locked by its listed owner. **Do NOT work on, edit, or duplicate an `IN_PROGRESS` task — skip it and pick an eligible `PENDING` task instead.**
3. **Eligibility check:** Only claim a `PENDING` task when:
   - All tasks in its `Dependencies` column are `DONE`.
   - None of its `Owned / Target Files` overlap with any `IN_PROGRESS` task or any currently dirty file in `git status`.
4. **Claim before editing:** Update the task row in this file to `IN_PROGRESS`, fill in your `Owner` ID and claim timestamp, and commit/push the lock (or keep clean file boundaries if working in a separate worktree before integrating into `ekf`).
5. **Dirty-file & staging discipline:** Stage ONLY explicit intended paths (`git add <explicit paths>`). Never run `git add -A`, `git stash`, `git pull --rebase --autostash`, `git reset --hard`, or `git push --force`. Never touch the unrelated dirty files listed in Section 3.
6. **Completion & handoff:** Run all applicable checks (`flutter analyze --no-pub`, affected Flutter tests, Deno tests where applicable), update the task row in this file to `DONE (<commit-sha>)`, commit code + tests + docs together, push to `origin/ekf`, and verify `git fetch origin && git merge-base --is-ancestor <sha> origin/ekf`.

---

## 2. Execution Task Board (WP-01–16 Campaign)

| Task ID | Workstream / Scope | Status | Owner | Dependencies | Owned / Target Files | Checkpoint SHA / Notes |
|---|---|---|---|---|---|---|
| `T0` | Sync & baseline validation (`32fc021` / `406d701`) | `DONE` | Parent agent (`fd370ca8`) | — | `lib/core/services/sensor/native_step_sensor_adapter.dart`, `test/wp01_sensor_contract_test.dart`, `docs/research/RESEARCH_EXECUTION_STATUS.md` | Verified at `406d701f449913e56cd2f76d2ded38057671e0d3` (`test/wp01_sensor_contract_test.dart` 8/8 pass, `flutter analyze --no-pub` 0 issues). |
| `T1` | WP-01–16 initial selection pass & registries | `DONE` | Parent agent (`fd370ca8`) | `T0` | `docs/research/INITIAL_ALGORITHM_SELECTION.md`, `docs/research/ALGORITHM_PARAMETER_REGISTRY.md`, `docs/research/ALGORITHM_REPRODUCTION_MATRIX.md`, `docs/research/CORE_ENGINE_INTEGRATION_MATRIX.md` | Pushed on `origin/ekf` at `5e93b288f2e73dae3e0dbcf9d0a476df9169884b`. |
| `T2` | D1 WP-04 live display (`acceptedGnss` for W/R/C) + audit & tests | `DONE` | Parent agent (`fd370ca8`, claimed 2026-12-04 23:12 +07:00) | `T1` | `lib/features/workout/domain/services/gps_smoothing_service.dart`, `lib/features/workout/presentation/screens/record/workout_session_finalizer.dart`, `test/gnss_research_runtime_selection_test.dart`, `test/production_build_config_test.dart`, audit/display callers | Published `40c7da4`. Commit records analyze 0 issues, Flutter 1046 pass / 6 skip / 0 fail, Deno 155 pass / 0 fail. Agent B reconciled stale board from the published commit. |
| `T3` | D2 WP-11 step length (Pratama Eq. 3 + iOS `CMPedometerData.distance` + unavailable semantics; remove Aetron fits/means/legacy stride from `lib/`) | `DONE` | Parent agent (`fd370ca8`, completed 2026-12-04 23:31 +07:00; GNSS recovery fix `78ed461` merged `9f6a36e` at 23:53 +07:00) | `T1` (coordinate if `record_providers.dart` or `workout_session_finalizer.dart` is touched by `T2`) | `ios/Runner/AetronStepSensorPlugin.swift`, `lib/core/services/sensor/native_step_sensor_adapter.dart`, `lib/features/workout/domain/services/research_walking_step_length.dart`, `lib/features/workout/presentation/screens/record/record_providers.dart`, `lib/features/workout/presentation/screens/record/workout_session_finalizer.dart`, `test/helpers/benchmark/legacy_step_length_comparators.dart`, `test/wp11_d2_step_length_contract_test.dart`, affected unit/contract tests | Published `b09980b544dccf06fe413ee9c3204aeb602e203e` + follow-up `78ed461` (`recoveringFromSteps` & finalizer `hasUnavailableStepDistance` guards, merged on `origin/ekf` at `9f6a36e`). Deleted `research_running_step_length.dart` and `research_step_length_fallback.dart`; moved benchmark comparators to tracked `test/helpers/benchmark/`. Post-fix checks: `flutter analyze --no-pub` 0 issues, Flutter 1050 pass / 6 skip / 0 fail, Deno 155 pass / 0 fail. |
| `T4a` | Benchmark 1A pre-registration draft in `docs/research/BENCHMARK_1A_REPORT.md` (dataset coverage matrix, `P0_ACCEPTANCE_TOLERANCES_20261201.md` criteria, guards `G-a`..`G-d`) | `DONE` | Agent B (2026-12-04 23:18 +07:00) | `T1` | `docs/research/BENCHMARK_1A_REPORT.md` | Published at `4a04f18`. Roster/hash, guard and local-link checks passed. T4b scoring pending. |
| `T4b` | Benchmark 1A paired 1,752-session replay (`BASE=406d701` vs `POST=9f6a36e`) + results & receipt JSON | `DONE` | Parent agent (`fd370ca8`, completed 2026-12-05 00:00 +07:00) | `T2`, `T3`, `T4a` | `tooling/verification/integrated_benchmark/final_score.py`, `tooling/verification/integrated_benchmark/test_final_integrated_score.py`, `docs/research/BENCHMARK_1A_REPORT.md`, `docs/research/benchmark_1a_source_fidelity_20261205.json` | 1,752/1,752 pairs completed (`PRE=406d701`, `POST=9f6a36e` incl. `78ed461`). Protected 1B data accessed: 0 (`false`). Guards: `G-a PASS (1752/1752)`, `G-b PASS (286/286 pure GNSS exact)`, `G-c PASS (0 unexpected, 0 gps_live_diffs)`, `G-d PASS (117 -> 6, 111 resolved, 0 new)`. Python unit tests 5/5 pass. |
| `T5a` | `docs/research/TARGETED_IMPROVEMENT_REGISTER.md` (draft G08/SmartStep, WP-12/13, WP-02.01 entries now; fill D1/D2 PRE/POST after `T4b`) | `DONE` | Parent agent (`fd370ca8`, completed 2026-12-05 00:02 +07:00) | `T1` (draft); `T4b` (final PRE/POST numbers) | `docs/research/TARGETED_IMPROVEMENT_REGISTER.md` | Draft `6fbc42b` (`T7d` merged cleanly). Finalized D1/D2 PRE/POST results from `benchmark_1a_source_fidelity_20261205.json` (`T4b` `a44c74c`), citing `T3` (`b09980b` + `78ed461`). Preserved Agent B `G08`, `WP-16` (`T5b`), `WP-12`, `WP-13`, `WP-02.01`, and `T7d` entries. |
| `T5b` | WP-16 3 Cambridge custody mismatch root-cause trace (within ~1h budget using `walking_worker_gps_custody_20261204.json` workflow) | `DONE` | Agent B (2026-12-04 23:20 +07:00) | `T1` | Read-only trace / findings note (e.g., `docs/research/TARGETED_IMPROVEMENT_REGISTER.md` or dedicated trace note linked from it) | Trace and receipt at `1a50f4a`. Pinned custody replay 1752/1752, identical result hashes; 111 residual (3 Cambridge). Two exceed 3 m/s, one has zero moving support. Tooling tests 4/4; root-cause checks pass. |
| `T6a` | Draft `docs/research/BENCHMARK_1B_REPORT.md` (`BLOCKED`) & `docs/research/BENCHMARK_2_REPORT.md` (`NOT TESTED`) | `DONE` | Agent B (2026-12-04 23:22 +07:00) | `T1` | `docs/research/BENCHMARK_1B_REPORT.md`, `docs/research/BENCHMARK_2_REPORT.md` | Both reports at `dce8177`. 1B BLOCKED; protected integrated access 0 for this campaign. 14 physical scenarios and 18 balanced trial slots NOT TESTED. Roster/status/local-link checks pass. |
| `T6b-pre` | Post-integration documentation and independent light verification for T2/T3 | `DONE` | Agent B (2026-12-04 23:39 +07:00) | `T2`, `T3` | `docs/research/ALGORITHM_PARAMETER_REGISTRY.md`, `docs/research/CORE_ENGINE_INTEGRATION_MATRIX.md`, `docs/research/FINAL_SELECTED_ALGORITHMS.md`, `docs/research/MASTER_RESEARCH_PLAN.md` (deliverable links only) | Documentation/audit published at `cfe2cae`. Analyze 0 issues; Swift parse PASS; requested suites 20/20 PASS. Static coefficient/helper scan PASS. Whole-service display-only check FAIL: accepted-fix isStationary feeds Record distance suppression and motion accounting (pre-existing at 406d701). 112 file:line anchors checked. Master Plan adds 10 links only; freeze-manifest link pending T6b. |
| `T6b` | Remaining candidate manifest and execution-status update after T4b | `DONE` | Parent agent (`fd370ca8`, completed 2026-12-05 00:02 +07:00) | `T2`, `T3`, `T4b`, `T5a`, `T6a`, `T6b-pre` | `docs/research/CORE_ENGINE_FREEZE_MANIFEST.md`, `docs/research/RESEARCH_EXECUTION_STATUS.md`, `docs/research/MASTER_RESEARCH_PLAN.md` (freeze-manifest link) | Published `DEVELOPMENT CANDIDATE — NOT FROZEN` manifest consolidating WP-01–16 config, `T0`–`T6b` SHAs, test counts, `T4b` paired Benchmark 1A + guards `G-a..G-d`, `T6b-pre` `isStationary` WP-12 coupling, and all open freeze blockers (`main` untouched). |

| `T7a` | WP-15 Walking/Cycling mapping and non-energy metric evidence | `DONE` | Agent B (2026-12-04 23:52 +07:00) | T1, T3 | docs/research/wp15_mapping_screen_20261205.json; CORE_ENGINE_INTEGRATION_MATRIX.md; ALGORITHM_REPRODUCTION_MATRIX.md; user_profile.dart and compendium_met.ts only if source/input eligible | Published at `8d09d51`. Official W/C row/context screen EVIDENCE_GAP; 38 Flutter pass, 2 external-data skips, 0 fail; 69 Deno pass. No runtime adoption; source digests and non-energy metric evidence linked. |
| `T7b` | WP-07/09 causal and native pedometer candidate screening | `DONE` | Agent B (2026-12-04 23:53 +07:00) | T1, T3 | docs/research/ALGORITHM_RESEARCH_CARDS_20261205.md; wp0709_candidate_screen_20261205.json; INITIAL_ALGORITHM_SELECTION.md; ALGORITHM_REPRODUCTION_MATRIX.md | Published at `204b292`. Four 23-field official-source cards; ADI/Khedr adoption BLOCKED, native OS DEVICE_EVIDENCE; G08 FAIL retained. Host native/distance contracts 13/13 pass. No eligible candidate for matched replay. |
| `T7c` | WP-10 fallback cadence and generic burst gate audit | `DONE` | Agent B (2026-12-04 23:55 +07:00) | T1, T3 | docs/research/wp10_fallback_audit_20261205.json; ALGORITHM_PARAMETER_REGISTRY.md; ALGORITHM_REPRODUCTION_MATRIX.md | Published at `841c127`. Native/count-rate arithmetic and native gate bypass verified; 10.02 EVIDENCE_GAP, 10.03 DEVICE_EVIDENCE retained. Cadence/lifecycle 27 pass, 2 external-data skips, 0 fail. No runtime policy change. |
| `T7d` | WP-02/05/12/13 separate live/batch/edge/stillness/IOD screening | `DONE` | Agent B (2026-12-04 23:56 +07:00) | T1, T3 | docs/research/ALGORITHM_RESEARCH_CARDS_20261205.md; wp02051213_candidate_screen_20261205.json; INITIAL_ALGORITHM_SELECTION.md; ALGORITHM_REPRODUCTION_MATRIX.md; TARGETED_IMPROVEMENT_REGISTER.md | Published at `e8e98e5`. Eight 23-field cards and seven separate live/batch/edge/stillness/IOD decisions, blocked/evidence-gap scopes explicit. Host tests 38 pass, 1 external solar skip, 0 fail. No runtime adoption. |
| `T7e` | WP-16.04/.05 custody versus speed/pace audit review | `DONE` | Agent B (2026-12-04 23:59 +07:00) | T1, T3 | docs/research/wp16_audit_rules_review_20261205.json; TARGETED_IMPROVEMENT_REGISTER.md; CORE_ENGINE_FREEZE_MANIFEST.md if available | Published at `33637cb`. Custody and raw/pace audit separated; Cycling ~120 s/km -> suspicious/zero canonical reproduced; 16.04/.05 EVIDENCE_GAP retained. Deno focused suites 55/55 pass; no runtime threshold change. |
| `T8` | Final A-L consistency and end-to-end verification gate | `IN_PROGRESS` | Agent B (2026-12-05 00:01 +07:00) | T0-T7e all DONE | Twelve deliverables; docs/research/core_engine_final_gate_20261205.json; EXECUTION_COORDINATION_BOARD.md | Owner directive 2026-12-04. Research branch only; source fidelity and protected custody apply. |

---

## 3. Pre-Existing Unrelated Dirty Files (Do Not Touch or Stage)

These files were already modified in the workspace before this campaign started and belong outside this Core Engine selection campaign. Never edit, revert, stash, or stage them:

- `backend/supabase/functions/password-recovery-by-linked-email/index.ts`
- `tooling/verification/integrated_benchmark/exhaustive_partition_audit.py`
- `tooling/verification/integrated_benchmark/exhaustive_publish.py`

---

## 4. Known Open Blockers (Carry Forward Without Tuning)

- **G08 (`FAIL`):** Missing-GNSS Walking nuisance (77/290 seated, 78/290 standing ShakeUnlock trials). Robust SmartStep deferred due to unsynchronized/uncalibrated live iOS gyro/accel input, unresolved AGPL-3.0/GPLv3/ONNX licensing, and unverified mobile execution (`wp09_robust_smartstep_screen_20261204.json`).
- **Interim unsourced parameters blocking freeze:** WP-02 P01 kinematic admission (`02.01`/`02.02`/`02.04`) and batch median (`02.06`), WP-10 generic plugin `4.5 steps/s` burst gate (`10.03`), WP-12 GNSS stillness (`12.01`, SHL Running stillness F1 = 17.20%), WP-13 IOD HMM/emission weights (`13.02`–`13.05`, SHL Running indoor F1 = 0.00%), WP-15 legacy Compendium paths (`15.04`/`15.08`), WP-16 worker pace bands (`16.05`).
- **Benchmark 1B (`BLOCKED`):** No approved eligible protected integrated roster; cohort seal preserved.
- **Benchmark 2 (`NOT TESTED`):** 14 physical iPhone scenarios + 18-trial measuring-wheel pilot awaiting owner execution.

## 5. Historical Agent B handoff — 2026-12-04 at `8f87321`

- Published checkpoints are T4a `4a04f18`, T5b `1a50f4a`, T6a `dce8177` and the T5a draft `6fbc42b`. Every checkpoint was pushed to `origin/ekf` and checked for remote ancestry.
- T5b re-ran the historical `1188b35` worker over 1,752 exposed archived records. The custody receipt/result hashes match the published control. Four focused Python tooling tests passed. Documentation roster, receipt-value, local-link and whitespace checks passed. Flutter analysis, Flutter/Deno suites and Swift parsing were inapplicable to this read-only diagnosis/documentation slice. T2's recorded suite results belong to its own published implementation checkpoint.
- T3 remains pending in the board, with active overlapping implementation and test edits observed in the main worktree. Its owner must publish the task claim/checkpoint. Agent B has released all document locks and has no eligible independent task remaining while those edits are active.
- T4b requires published T3 completion. Final T5a requires T4b. T6b requires both. The historical T5b worker replay supplies custody diagnosis only; the new D1/D2 paired Benchmark 1A remains pending.
- G08, interim parameter/input gaps, protected integrated membership and physical execution retain their published blockers. Protected integrated payload access in Agent B's slice is zero. Status remains `DEVELOPMENT CANDIDATE — NOT FROZEN`.

## 6. Agent B T6b-pre handoff — 2026-12-04 23:45 +07:00

- Lock `60ff3d7` and completed documentation/audit `cfe2cae` were pushed to `origin/ekf` and verified by remote ancestry. T6b-pre is DONE. This checkpoint changes the parameter registry, integration matrix, selected-algorithm page, Master Plan deliverable links and this board.
- Checks passed with analyzer zero issues, Swift syntax parsing, all 20 tests across the three requested suites, removed coefficient/helper scanning, 112 nonempty source-line anchors, Markdown tables and local links. The Master Plan retains the entire previous text as a byte-identical prefix and adds 10 deliverable links. The freeze-manifest link is explicitly pending T6b.
- The independent assertion that the entire GpsSmoothingService is display-only is FAIL. Its accepted-fix `isStationary` feeds Record stationary evidence, edge suppression and motion accounting. The same coupling exists at `406d701`. The updated documents and diagrams expose this interim WP-12 dependency for the remaining candidate review.
- A fresh fetch after `cfe2cae` still shows T4b IN_PROGRESS with Agent A. T5a final and the remaining T6b manifest/execution-status work stay PENDING on its actual PRE/POST results. Agent B has released its document lock and hands off at this dependency boundary under the owner's instruction.
- Candidate status remains `DEVELOPMENT CANDIDATE — NOT FROZEN`. G08, interim parameter/input evidence, eligible protected integrated membership and physical execution remain open.

## 7. Agent B T8 readiness — 2026-12-05

- All T7 screens are published. T7a `8d09d51`, T7b `204b292`, T7c `841c127`, T7d `e8e98e5`, T7e `33637cb`. Each has its actual tests, skipped external checks, decisions and receipt. These tasks introduced no runtime change.
- T4b is DONE at `8f299e5`, with PRE `406d701`, POST `9f6a36e` and recovery fix `78ed461`. T5a final and T6b are locked by Agent A. Agent B is monitoring their completion and will claim T8 only after all dependencies are DONE.
- T5a final requires the per-weakness §22 termination criteria and T7 source/input/device dispositions. T6b requires all twelve §23 categories, model/artifact/native/build identity, complete open blockers and T7 progress in the ledger.
- Preliminary consistency read found one wording discrepancy to resolve in the final gate. The Benchmark 1A weakness row W-WP10 says a 25 s generic-plugin window, while the current live fallback CadenceCalculatorService default is 6 s and the scored detector/native paths require separate attribution. T7c records the actual 6/1.5/4/270 policies. No causal attribution from cadence MAE alone is established.
- The current A-L local-link check finds only the explicitly pending freeze-manifest target missing. All remaining current links resolve. Full final checks await the final integrated documents and task locks.
