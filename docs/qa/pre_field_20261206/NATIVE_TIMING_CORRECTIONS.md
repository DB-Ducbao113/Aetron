# Native receipt and resume timing verification

This continuation found two previously hidden software defects while executing ANTI-05/06. It preserves the selected Native Pedometer family and all scientific accuracy limitations. The corrections affect Record admission/lifecycle timing, so the earlier claim that this continuation changes no tracking behavior is superseded for this checkpoint.

## Reproduced contracts and corrections

QA-008: Record saved an observation receipt, changed state, synchronously advanced source controls, then submitted native distance with the older receipt. The ledger correctly rejected it. Distance admission now takes a fresh receipt after reconciliation; authority and ledger receive that same timestamp. No ledger guard, thresholds, fallback scale, cadence policy or backend validation changed.

QA-009: Resume started the active stopwatch before completing the active source-epoch transition. On real clocks the exported active duration could exceed wall time minus paused epochs by1–2ms, rejected by the real worker. Resume now finishes its state/ledger transition before restarting active time. Pause time continues through resume preparation. No metric clamp or worker tolerance was introduced.

The test uses NativeStepSensorAdapter→StepTrackingService→Record, with actual native method/event channel envelopes for iOS/Android sources. Record and native capture use compatible ambient wall time plus a real monotonic stopwatch. A1ms delay on clock reads exposes processing latency that a frozen clock hides. The first eligible publications anchor source ownership; Android's existing1.5s cadence warm-up and Running143–223spm scale bounds remain unchanged. The same12-case control test runs in the normal Flutter suite; exporting its synthetic data is optional via AETRON_QA_NATIVE_CONTROLS_OUTPUT.

Each granted pedestrian trial records7pre-pause steps, excludes193 offered during pause, and accepts9new post-resume steps, for16total. The first post-resume report anchors rather than backfills distance. iOS's14 wholly owned step-equivalent intervals at0.75m give10.5m. Android Walking/Running show positive pre/post distance using their existing supported scale; their observed totals are retained in the JSON rather than relabeled physical accuracy. Denied-counter and Cycling trials retain0steps/0motion distance and never start the native counter. Pause and first resume anchor hold distance; native capture≤Record receipt, saved/live scalars and the strict paused-epoch duration bound are asserted.

The first attempt mixed a real native clock with frozen Record time, so distance assertions were vacuous. That QA clock defect was identified independently and corrected; failed attempts remain evidence, not passes. A subsequent real-clock run exposed QA-008, and its corrected exports exposed QA-009. These findings were fixed at their causes rather than hidden by retrying or relaxing canonical checks.

## Actual verification

- Targeted native control:1 test PASS over12source/mode/permission combinations; FIN-native-custody-controls.log and JSON.
- Full standard Flutter after all corrections:1156PASS/6SKIP/0FAIL; FIN-qa009-flutter-standard.log. This includes the new real-clock control test and eight Analytics regression cases.
- Full analyzer:0issues; FIN-qa009-analyze.log.
- Actual canonical computation:13PASS/0FAIL over the12 regenerated native exports plus receipt-count assertion; FIN-native-controls-worker.log. Independent reviewer reran this computation.
- Analytics regression14PASS; EN/VI short/zero-session RED evidence and true-empty controls retained.
- Earlier false-motion characterization rerun:16synthetic trials/1testPASS and17real canonical checksPASS; FIN-native-false-motion-after-timing.json/log and FIN-native-false-motion-worker.log. Its assertions still characterize the open QA-001 rather than passing anti-shake acceptance.
- Historical external-data fixture failures retain their original scope; no full external-data green is claimed.

Strict historical WP14 is reported separately. Contract replay on a clean f04be50 baseline and the candidate, with FLOWFIT_DEBUG_LOCATION=false, gives the same32PASS/6FAIL: admission Walking/Running/Cycling, fallback recovery Walking/Running and pause-terminal Walking. Future ingress gives19PASS/2FAIL and step service15PASS/2FAIL in both pins. The independent reviewer confirmed identical failing names and assertion blocks. These are existing oracle/runtime discrepancies, not accepted outputs. Both logs and full traces are retained, with FIN-qa009-wp14-baseline-comparison.json. No existing oracle is rewritten merely to obtain green output.

## Research scope and release limits

Impacted application contracts are B02 native distance availability/scale (FR-06–08), B04 source ownership/continuity (FR-14/16), and B05 live/saved/canonical custody (FR-17/18). Reverification uses the actual affected adapter/service/Record endpoint, real canonical computation and the historical WP14 overlays. The public Quality-Aware benchmark's domain replay template directly assigns native counts and does not execute this ingress path; its old results are preserved and do not establish this timing contract or physical anti-shake protection. No new public accuracy score, algorithm selection or32-requirement acceptance is inferred.

Source review APPROVE is scoped to these changes and the Analytics correction; strict WP14 baseline failures, the open QA-001, incomplete application cases, physical sensors and signing remain disclosed. Installed Debug6120607 predates these corrections. The next identified Debug artifact must receive native smoke/retest and a new source fingerprint before it is reported as installed. No physical release, main/ekf integration or production deployment is authorized.

Reproduce the new controls with `AETRON_QA_NATIVE_CONTROLS_OUTPUT=/tmp/aetron-native-controls.json flutter test --no-pub test/wp12_record_causal_replay_test.dart --plain-name 'QA selected native custody controls'`, then pass the same variable to `deno test --allow-env --allow-read tooling/verification/application_qa/native_worker_test.ts`. To verify retained exports without rerunning Flutter, point that variable at the curated FIN-native-custody-controls.json.gz; the worker reader supports gzip. The full standard suite also runs the control test without exporting a file.
