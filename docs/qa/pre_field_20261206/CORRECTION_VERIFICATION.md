# Permission and accessibility corrections

Source base d5ad2ecf; final runtime fingerprint88ddaa56897696f2424fee1492052ef20a81302eaf987e40a29d8724118621cf, Debug1.0.1(6120604). Builds identify isolated loopback backend, auth bypass false, relaxed GPS false, mock playback false. No physical-device release approval.

QA-002: explicit live metric semantics, including secondary notes in values. iOS6120602 actual compact/expanded/paused XCUI retest passed. Earlier independent review rejected hint-only notes; those were moved into values and retested. Official semantics contract: [Semantics](https://api.flutter.dev/flutter/widgets/Semantics-class.html), [SemanticsProperties.value](https://api.flutter.dev/flutter/semantics/SemanticsProperties/value.html).

QA-003: Cycling bypasses pedestrian permission preflight, while GPS and pedestrian checks remain. Android6120603 native denied-motion Cycling start/pause/resume/stop-cancel/save passed. iOS6120604 native Motion revoked Cycling start/pause/resume/save passed. Both6120604 runtimes retain denied Walking guidance. Permission DB/dumpsys evidence retained.

Validation: full standard Flutter1137 PASS/6 SKIP/0 FAIL; final focused20 PASS/0 FAIL; analyzer0 issues. Earlier red failures and harness fixes are retained. Final simulator/APK builds succeeded. Isar readback and isolated worker reconciliation show three baseline UUIDs stable across offline/reconnect, no duplicate raw rows and maximum distance readback difference2.23e-13m. This is specific evidence, not a universal no-corruption claim.

The changes do not alter canonical metrics, source arbitration, distance or sensor algorithms, selected Native Pedometer, research benchmark results or thesis scope. Tracking behavior re-evaluation is unnecessary for these presentation/preflight corrections; regression still covers the affected flows.
