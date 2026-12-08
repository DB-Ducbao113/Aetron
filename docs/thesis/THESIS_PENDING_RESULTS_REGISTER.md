# Pending results register — final authoring

The manuscript is scoped to frozen runtime3cbc3333 and evidence publication6995939e. Current computational results are complete at their stated exposed-data scope. Later source changes are outside evaluation. Physical effectiveness remains unestablished.

| Requirement / item | Current status | Required evidence / reserved table |
|---|---|---|
| Device/configuration and trialmanifest | NOT_TESTED; no enrolled devices/participants or trialcounts claimed | tablefield-devices; freeze runtime/build/profiles, participant/device/placement, route, membership, repetitions, ordering, references, exclusions beforecollection |
| FR-25 outdoor Walking/Running/Cycling | NOT_TESTED | tablefield-outdoor; independent wheel route and trial-level app distance/errors |
| FR-26 indoor Walking/Running and native steps/fallback | NOT_TESTED | tablefield-indoor +field-steps; independent wheel/observer-video footfalls, synchronized native increments, estimator provenance |
| FR-27 actual environment classification | NOT_TESTED | tablefield-classification; independent labels, confusion/Uncertain, coverage with conditional accuracy |
| FR-28 timed transitions/source changes | NOT_TESTED | tablefield-transitions; independently timed crossings and GPSloss/recovery separately, clockuncertainty, misses/repeats/latency |
| FR-29 complete mixed pedestrian routes | NOT_TESTED | tablefield-mixed; fullwheel route, actualowned intervals and missing support |
| FR-30 stationary/shake robustness | NOT_TESTED | tablefield-robustness; actualfalsemetres/steps under predeclared conditions |
| FR-31 background/lifecycle | NOT_TESTED | tablefield-lifecycle; actualAndroid/iOSscreenlock,pause/resume,permission/interruption evidence |
| FR-32 persistence/synchronization | NOT_TESTED | tablefield-sync; live/local/reopened/offline/reconnected/worker/History records with identifiers/source sums |
| Optional personal/device refinement | Physically NOT_TESTED, no profileinstalled | Separate calibration/validation; freeze profile before new summative trials; not a prerequisite for GPS or other eligible fallback |
| Signed iOS installation | Not demonstrated by frozen build receipt | Actualsigning,installedbuild/configuration; recordedreceipt blocked by authentication/profiles; unsignedcompile is notinstallation |
| Overleaf cloud execution | Not performed | LocalXeLaTeX check reported separately; uploading/building in owner'sOverleaf is a distinct action |
| Institutional committee appointment/approval | Pending institutional process | Actualappointment/approval; no build or technicalQA can supply it |

No field data collection should begin until the trialmanifest declares membership and repetitions. Do not select counts after inspecting errors. If later sessions inform tuning or a new profile, classify those sessions as formative, refreeze and collect new summative sessions.

Independent Running speed/distance, fallback metres, manual native-footfall accuracy, physical transition latency and complete mixed-route accuracy remain NOT_SUPPORTED by the admitted public replay. Their absence does not block compatible Walking/Cycling/classification endpoints. Severe Walking undercount, classifier abstention and false decisions, FitRec rejection and unknown custody remain findings, not pending fabricated successes.
