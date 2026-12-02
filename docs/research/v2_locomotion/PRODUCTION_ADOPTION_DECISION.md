# Walking-only adoption recommendation

**Decline adoption and stop the current candidate campaign.** Keep P17 SVM as the historical primary and C1 RF-40 as the historical secondary. Both reduced Forest Oak false positive trials in exposed ShakeUnlock and both failed to preserve matched step counts in the CiTIUS Walking diagnostic. Retain the measured negative result. Protected Z3 remains **BLOCKED** and unscored.

| Evidence | Disposition |
|---|---|
| Standing phone shake positive trials | The production Oak adapter reproduced 97/290. SVM reached 1/290 and RF-40 3/290 against the target of at most 24/290. Both left residual false steps and step-derived distance. |
| Genuine Walking | On 52 reference-qualified Validation bouts, SVM and RF-40 returned 614 and 612 counts versus Oak's 720 and 833 annotated steps. MAE increased by 2.04 and 2.08 steps per bout. Exact event recall and the preregistered independent step-count and slow-Walking cohorts remain incomplete. |
| Walking recognition | Validation all-window FPR was 9.01% for each model. Pure-75% FPR was 2.70% for SVM and 2.16% for RF-40. The confirmatory 5% all-window gate has no protected result. |
| Causality, availability and transition | Historical feature provenance and offline clock alignment leave streaming causal equivalence unverified. Real shake-to-walk recovery and slow-Walking event recall are blocked. |
| Application accuracy | The host replay exercised frozen step, motion, distance and MET seams. Local persistence passed on seven selected workouts. In the absence of raw intervals, the worker zeroed all five positive step-derived distances. Synchronized physical GNSS plus IMU observations and live iPhone behavior remain unverified. |

The supervisor's scope keeps production adoption separately gated. Any future proposal would require an independently validated causal Walking pipeline and freeze, untouched protected custody, complete matched guards and a separate authorization. Physical iPhone validation would need synchronized standing shake, slow and ordinary Walking, transition into and out of shaking, GNSS outage and recovery, background sampling and power, step and distance references, calorie eligibility, local saving and worker readback on the same sessions.

V1 remains the active scientific baseline. C3 and C5 remain rejected, Running remains not promoted, P8 **NOT TESTED**, P9 **GATED**, and Global G08 **FAIL**. The `ekf` and `main` branches are outside this submission.

[Integrated results](INTEGRATED_FALSE_MOTION_RESULTS.md) · [Causal audit](WALKING_CAUSAL_PROCESSING_AUDIT.md) · [Protected preflight](PROPOSED_PROTECTED_Z3_EVALUATION_PACKET.md)
