# Field recording handoff

## Scope

The manuscript uses a compact, repeated-route evaluation. Application changes belong to the application/research branch, not report/thesis. The inspected design reference is b30d0fa25dca7acccea006f5f3394b327b102c78; freeze and identify the actual final recording build before collecting final data. Do not assume that the current installed app corresponds to the inspected source.

## Minimum capture contract (implementation and smoke test pending)

| Record | Required fields |
|---|---|
| Trial | trial_id, route_id, repetition, activity, device/OS, app revision/configuration, placement, reference distance and its uncertainty, optional map distance, reference steps |
| Ground truth | trial/session ID, actual indoor/outdoor/ambiguous label, UTC event time, elapsed monotonic time where available, annotation method, timing uncertainty, note |
| Record decisions | trial/session ID, UTC and elapsed time, actual recording-controller environment state, distance source, reason/eligibility where available |
| Observation | session ID, capture and receipt timestamps, raw GPS metadata or native step interval/count and metres where supported |
| Ledger | interval start/end, source/generation, accepted metres, support/validation status, rejected or unavailable span |
| Terminal result | session ID, active duration, recorded metres, steps, final local snapshot, reopened values, sync/worker status and reconciled totals |

Ground-truth annotation must be evaluator-only, not fed into source selection. Missing values remain missing, never zero-filled. Preserve timestamps before asynchronous writes, distinguish capture/receipt/decision time, and align the clocks for each device. Use session IDs in every exported file. Export terminal local data even if offline; verify no partial file or duplicate session export. Protect raw location and participant information.

## Existing code at the design reference

- FieldBenchmarkConfig: FLOWFIT_FIELD_BENCHMARK is a non-release mode, with source identity, real sensors/authentication and a private-network Supabase requirement.
- IodDebugPill / IodGroundTruthSheet: live prediction and operator labels; markGroundTruth records DateTime.now() and appends a ground-truth event. CSV/JSON sensor/prediction export exists.
- Record's _onEnvironmentChanged and _reconcileDistanceSource apply actual recording decisions. The telemetry classifier prediction is not by itself proof of the actual Record environment or distance source timeline.
- Local field client archive exists for completed unsynchronized records. Verify that actual Record decision events, ledger and terminal state are exported with a common ID; the present inspection does not establish complete custody or a successful device export.

## Short collection workflow

1. Measure and mark three reusable paths: outdoor ~500 m, indoor ~100 m, mixed ~200–300 m (extend mixed route to permit sufficient dwell). Take two wheel readings and verify the wheel against a known length. Map distance is secondary.
2. Run a pilot on both devices: start, mark actual environment, cross in both directions, finish, export, reopen files and verify IDs/timestamps/decision/ledger completeness. A video of the marked doorway can provide independent crossing times; otherwise manual tap uncertainty must be reported. Do not wait for the predicted state before marking.
3. Freeze the final binary/configuration and scoring rules. Use three repetitions per seven activity/route groups plus three stationary and three handset-manipulation trials (27 occasions; co-carried device records are paired). Include identified lifecycle and offline stress trials; add a targeted trial if an endpoint is not exercised.
4. Keep one export per trial/device and a reference record. Report failures, missed transitions and unavailable data. Do not retune on final trials; any tuning requires a new freeze and new trials.

Prospective classification criterion: stable new state for 3 s, with 30 s post-crossing observation horizon. Record a miss if no qualifying run occurs within that window. Report premature/false transitions separately. Record source changes independently of doorway crossings, and only score source recovery delay where the support event is observable.

## Code verification handoff

Run the existing relevant Dart tests and compare actual outputs to independently derived cases from Chapter 4. `python3 tools/field_math_reference.py` computes analytic references only, not actual Dart outcomes. Include exact revision, command, output/tolerance and any failures. Verify the complete recording path separately from component behavior. Eleven dedicated Dart component tests passed at the pinned design revision b30d0fa2; rerun them against the final recording build. No final-build or physical result is claimed.

Screenshots of real screens (Record, Summary, History, Analytics) may be added after the final build is available. Do not use fabricated UI images as implementation evidence.
