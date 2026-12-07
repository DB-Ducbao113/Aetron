# QA-001 — instrumented physical formative pilot protocol (draft, 2026-12-07)

**Status: protocol prepared; no physical-device run authorized or performed.** This is a controlled *development/pilot* to select and falsify a motion-validation operating point. It does not substitute for independent summative Field Evaluation, and no Anti-Shake threshold or hardware performance result is accepted here. See `QA001_PERSISTENT_MOTION_FORMATIVE_PLAN_20261207.md` and `PHYSICAL_QA_NONINSTALLING_BUILD_20261207.md`.

## Prerequisites and non-installing acceptance gate

1. Review the separate `com.aetron.qa.physical` iPhone app/extension identifiers and distinct app name/icon, QA-only keychain/Isar container, dedicated QA OAuth callback scheme, isolated backend connectivity and TLS certificate chain. The existing personal `com.aetron.app` and its data must remain intact. The current simulator build uses an intentionally unreachable QA backend URL and placeholder anon key; it **cannot** be deployed or used to assert authenticated field results.
2. Obtain a separately provisioned, reviewed iPhoneOS build and test signing/entitlements without changing developer-portal provisioning. Do not install anything on a personal iPhone until the owner explicitly authorizes the specific app identity, signing and install. Confirm exercise-motion, pedometer, accelerometer, gyroscope, location and activity-recognition availability/permissions on each supported device. Record unsupported sensor combinations honestly.
3. Add a QA-only source-trace mode that records the *unmodified* source observations, source timestamps and receipt timestamps, platform clock epoch/monotonic boot uptime and UTC mapping, client pause/resume epochs and exactly-once ledger transitions. Audit the source fingerprint, schema version and configuration for each session. Test retention, app background/resume, clock jumps, native counter reset and sensor loss on simulator before collecting physical labels.

## Physical ground truth and time alignment

- Use an independent manual step count, with two observers or reviewable consented time-aligned video for disputed short intervals. The app's own pedometer, GPS, step algorithms and derived route must **not** define reference steps. Resolve observer disagreements before analysis; report uncertainty rather than silently interpolating.
- Independently measure route length with a calibrated survey wheel or a documented external measurement process; measure treadmill belt travel independently when possible. Use the same walked route for repeatability, but do not assume wheel distance substitutes for a footfall count, step length or indoor positioning oracle. For stationary shake, reference displacement and human footfalls are zero by independent observation, not by the app.
- Observer must mark transitions (shake start/end, true first/last step, walking↔running, GPS shield/removal, permission state, phone placement, pause/resume, device clock changes) in an independently timestamped log. Record calibration marker events observed by both the QA app and reference timeline; establish offset/drift tolerance based on observed clock jitter, never by arbitrary rebinding of old IMU windows to later native step packets.
- Record the device, OS, app/source commit, signed package, backend owner, orientation, carry position, actual sensor sample rate and gaps, permission state, route, conditions and session-scoped independent data consent. Separate anonymized raw sensor captures from personal account/route data; use synthetic QA accounts.

## Pre-registered trial strata

Keep **entire continuous sessions**, including transitions and sensor outages, intact when splitting development and holdout sets. Record each condition and the sensor availability matrix; do not fabricate missing gyroscope, GPS, platform activity recognition or native counter callbacks.

| Stratum | Ground-truth task | Required failure boundary |
|---|---|---|
| Stationary handheld/pocket shake (vary frequency and orientation) | Zero observer footfalls and external displacement | False native steps and credited false distance, irrespective of UI animation |
| Stationary taps, pickup and reposition | Zero observer footfalls | Prevent a shake-only tuning set from penalizing benign phone handling |
| Genuine Walking, outdoor with turns and interruptions | Observer counted footfalls, independently measured route | Preserve valid gait on curves and near junctions; avoid GPS-only veto |
| Genuine Running, outdoor with turns and changes of speed | Observer counted footfalls, independently measured route | Step retention and transition recovery; no gait-specific overfitting |
| Indoor Walking/Running and treadmill | Independent footfalls, independent belt/reference travel if available | Correctly handle absent/unreliable GPS without deleting true steps |
| Shake→Walking, shake→Running and reverse transitions | Exact observer transition markers and true footfalls | Historical shaking state cannot suppress a later new gait interval |
| Mixed/partial native counter packets | Original native packet capture intervals, independent motion labels | State persistence across short packets without rejecting unsupported mixed intervals |
| GPS unavailable→recovered and permission/background transitions | External segment/permission timestamps | Clock/receipt attribution, safe unknown state and no duplicate/lost cumulative steps |
| Counter reset, app pause/resume and native distance-only delivery | Source logs and app action markers | Exactly-once credit, no resurrection of rejected increments; correct distance ownership |
| Cycling separate control | Independent recorded cycling interval | Walking/Running validator cannot modify cycling accounting |

## Development, outcomes and stopping rules

1. Before tuning, freeze a source-data inventory with real step packet lengths, sensor rates, clock-domain evidence, sample counts and labels. Use a finite pre-declared candidate matrix: Native Pedometer alone; platform activity recognition; acceleration-only; gyro-only; combined IMU temporal state; GPS corroboration only where independently relevant. Parameter axes are window/hop, onset/exit persistence, hysteresis, freshness, confidence and recovery. Existing 2.5/1.25/6.25 s, 7.5 rad/s and 0.35 are **unverified candidate references**, not field-calibrated constants.
2. Report per-trial false steps/min, false distance, false-positive trial percentage, genuine footfall absolute/relative error, genuine movement retention, decision coverage, p50/p95 decision latency, recovery latency, time spent uncertain and end-to-end native→Record→Isar→backend canonical equality. Declare denominator, support and abstentions for each variant. Improve false-motion resistance **and** genuine gait retention jointly.
3. Separate parameter-development from holdout by complete person/session and device; keep overlapping motion windows on the same side of the split. Preserve real negative outcomes and trials where the algorithm abstains. Never tune to a public component dataset that lacks synchronized native pedometer packets, and never claim thesis holdout performance from parameter-development data.
4. Re-run WP12 native Record custody, clock-boundary and mixed-interval tests with the candidate, then stage read-only canonical reconciliation on disposable QA owner data. A source-only PASS cannot supersede a native FAIL. Require independent source, signed trace, dataset provenance and false-rejection review before any merge. If platform sensors cannot provide an auditable time contract, **retain Native Pedometer without Anti-Shake rejection** and mark the limitation open.

**Explicit remaining blockers:** distinct QA iPhoneOS signing/provisioning; reviewed authenticated LAN QA backend; approved separate install; real sensor timestamps and independent physical labels; native-packet clock equivalence; complete app-to-canonical custody and independent reviewer. Zero physical cases are marked PASS by this protocol.
