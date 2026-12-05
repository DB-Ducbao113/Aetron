# WP12 — Conditional Apple platform motion evidence

The selected platform contract supplies original `CMMotionActivity` flags and metadata, with no Aetron classifier, confidence cutoff, rate or expiry. This selection is suitable independent of workout-error superiority. It is verified at the iOS foreground transport and prospective GNSS-edge scope; it does not close all WP12 stillness/AutoPause classification.

The channel `com.aetron.app/motion_activity` emits `available`, stationary/walking/running/cycling/automotive/unknown booleans, original confidence0/1/2, `start_time_us` and native `received_time_us`. Dart records distinct `app_received_time_us`. Apple reports the current activity then changes on a best-effort basis. Its flags overlap; stationary+automotive is valid. All-false, unknown and stationary+locomotion abstain. Unsupported hardware, permission denial, inactive app, absent observation and stream loss clear the cue. The native generation guard rejects old callbacks; foreground resume restarts and awaits current evidence. No suspended-history reconstruction is claimed.

A stationary cue can only add suppression to an admitted, contiguous GNSS edge whose start is at/after both native receipt and app delivery. Seeds, gaps, route resets and source recovery abstain. Moving/unknown native cues do not override existing admission. Missing GNSS never becomes stationary. Legacy GNSS stationary anchors and step-lock methods remain unchanged, so this cue cannot suppress Forest Oak counts or native step-distance acceptance. Suppressed edges no longer supply positive GNSS moving-time support through existing accounting; no claim of identical total moving time is made. Full stillness/AutoPause and no-GNSS nuisance suppression remain separately unresolved.

Valid source fields are preserved without coercion in an optional version1 `platform_motion_activity` block of existing `routeMatchMetricsJson`. JSON-unsafe/malformed codec input becomes a typed unavailable envelope; arbitrary extra fields are omitted. Local checkpoints and terminal Isar results retain the block. `ScientificResultMetadata.mergeCache` preserves it across remote refresh. `withoutLocalEvidence` strips it recursively from normal cloud and field-client result projection. No new raw activity timeline is logged remotely. This records source/availability callbacks and app receipt times; it does not claim complete replay of arbitrary suspend/history intervals or physical source accuracy.

References: [Apple activity flags](https://developer.apple.com/documentation/coremotion/cmmotionactivity), [current/change-driven delivery and suspension](https://developer.apple.com/documentation/coremotion/cmmotionactivitymanager/startactivityupdates(to:withhandler:)), [authorization](https://developer.apple.com/documentation/coremotion/cmmotionactivitymanager/authorizationstatus()). Apple does not publish the internal model parameters or workout F1/latency here. Physical delivery/efficacy remains Benchmark2 evidence, rather than a superiority gate on selecting this source contract. The fallback retains its explicit UNSOURCED—interim12.01 status.

Scoped data requirements and verification (reusing the existing recording ownership model):

| Actor/boundary | Permission and control | Verification |
|---|---|---|
| Active local workout | Existing Motion/Fitness authorization; source unavailable when unsupported/denied; event collection only during active recording | Native source guards, codec lifecycle tests, stop/pause cleanup |
| Local workout store/cache | Preserve raw source block with the same workout result; local remote-refresh merge must retain it | Offline Record terminal test, merge contract; no new schema or ownership rules |
| Cloud/field-client projection | Exclude raw platform timeline, including nested summaries | buildResearchResult projection and nested strip test |
| Malformed boundary input | No invented source class, no nonfinite JSON value poisoning save | NaN and extra-map tests through actual codec/Record and safe envelope |
| Research exports | Only synthetic fixtures committed; no private motion timeline, GPS or restricted1B data added | Explicit staged paths/source-only review |

No auth/RLS change, production deployment or broader security-gate approval is claimed.
