# Aetron — Physical Walking Field Evaluation (Three Recorded Trials)

- **Evidence date:** 12 December 2026 (Asia/Ho_Chi_Minh, UTC+07:00)
- **Device:** Physical iPhone 15 Pro Max
- **Recording application:** Aetron Field RC 1.0.1 (Build 10), `com.aetron.app.fieldrc`
- **Evaluation scope:** Two distance trials with a mechanical measuring wheel and one independently counted 100-step trial.
- **Status:** Preliminary empirical comparison. Wheel-to-session pairing and meter reset are not independently timestamped by the submitted photographs.

## 1. Experimental evidence and reference methodology

The analysis uses the original, locally stored Aetron Walking session archives and `finalized` trial journals, extracted from the physical iPhone. The app's reported distance, sensor step totals, accepted step totals, time and GPS counts are copied from those records. None of the values was recomputed using a different motion algorithm or substituted from cloud data.

For the two distance trials, the independent reference is a **TOTAL mechanical measuring wheel**, photographed after measurement. Photo `IMG_0487.webp` shows counter **`02844`**, and photo `IMG_0488.webp` shows **`01275`**. When read at a 0.1 m counter resolution (consistent with the published TOTAL TMT19945 resolution), these correspond to **284.4 m** and **127.5 m**, respectively. The exact model number is not visible in the photos. The pairing below assigns the 284.4 m reading to the 269.399 m workout and the 127.5 m reading to the 127.655 m workout because they are the two matching-length Walking sessions. **This assignment is provisional:** neither photo preserves a reliable workout timestamp, a workout UUID, a visible start-of-measurement zero, or a documented start/end route correspondence. If the wheel was not reset before each trial, its counter values must be corrected using independently recorded starting readings; the percentages below would then need to be recalculated.

For the third trial, the observer's independent reference was **100 physically counted steps**. There is no independent distance reference for this trial. The Aetron step-processing pipeline distinguishes steps detected by the native sensor from steps accepted by the motion validation gate. These are assessed separately.

Reference for counter resolution: TOTAL TMT19945 product specification (`0.1 m`) — https://www.totalthailand.net/en/product/measuring-wheel/TMT19945 . This is a **model-family specification**, not proof of the exact device model or its field calibration.

## 2. Recorded results

| Trial | Start time (UTC+7) | Independent reference | Aetron distance | Native sensor steps | Accepted steps | Duration / moving time | Raw GPS observations |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| W01 — wheel | 12 Dec, 15:56:43 | **284.4 m** (provisional pairing) | **269.399 m** | 403 | 381 | 258 s / 202 s | 258 |
| W02 — wheel | 12 Dec, 16:02:10 | **127.5 m** (provisional pairing) | **127.655 m** | 180 | 169 | 127 s / 94 s | 129 |
| W03 — manual steps | 12 Dec, 16:10:53 | **100 steps** | 47.454 m (no reference) | **101** | **84** | 78 s / 42 s | 79 |

**Source IDs:** W01 `3af60797…`, W02 `2837dcf9…`, W03 `decb4571…`. All three have a terminal `finalized` journal event. Their unaltered pre-sync archives were read from the device backup. Original GPS and user-specific route coordinates remain private.

Each workout also stored **0 kcal**, while the measurement contract recorded energy availability as `unavailable` and distance/time alignment as `unaligned_partial_or_aggregate`. Thus, **0 is a missing/unavailable estimate in these historical Build 10 sessions; it is not evidence of zero physiological energy expenditure**. Later RC11/RC12 calorie fixes do not retroactively validate these results.

## 3. Error computation and interpretation

Signed distance error is defined as the app's reported distance minus the independent wheel reference:

\[
E_d = D_{app} - D_{wheel},\qquad E_{d,\%} = 100\,\frac{D_{app} - D_{wheel}}{D_{wheel}}.
\]

| Trial | Wheel reference | Aetron | Signed error | Signed relative error | Interpretation |
| --- | ---: | ---: | ---: | ---: | --- |
| W01 | 284.400 m | 269.399 m | **−15.001 m** | **−5.27%** | Underestimation relative to the wheel reading |
| W02 | 127.500 m | 127.655 m | **+0.155 m** | **+0.12%** | Slight overestimation relative to the wheel reading |

These percentages remain **conditional on the photo/session pairing, meter units and zero-reset assumption**. The two runs are too few to establish general accuracy across locations, user placement, route geometry, GPS conditions, walking speeds or devices. A low error in one run does not establish that the system is consistently accurate.

For step counting in W03, the native sensor observed **101 steps** against the observer's **100-step** tally. Its signed count error was **+1 step (+1%)**. The motion gate accepted **84 steps** and rejected **17 of the native observations**, giving **−16 steps (−16%)** relative to the independent tally. The 17 rejected observations represent **16.83% of the 101 sensor observations**, which is not the same denominator as the −16% reference error. The app's accepted total may have intentionally suppressed suspected false movements, but this trial provides no independent event-by-event annotations proving whether those particular rejections were justified. It demonstrates a discrepancy in validated step count under these recording conditions.

For W01, **403 sensor observations became 381 accepted steps** (22 rejected); for W02, **180 became 169 accepted steps** (11 rejected). No independent manual step counts were captured for these two distance trials; neither their raw step count nor their accepted step count can be assigned a reference-based accuracy figure.

## 4. Threats to validity and next acceptance conditions

1. **Wheel association and scale:** Record the precise TOTAL wheel model, its display-unit markings, pre-run zero reading and stop reading, and a contemporaneous reference to the workout UUID. The photographs alone do not verify either photo-to-session mapping.
2. **Route equivalence:** Confirm the measuring wheel rolled along exactly the same start/end path as the iPhone recording, accounting for corners, detours, start/stop offsets and any wheel slippage.
3. **Step verification:** For each additional trial, record a manual/video step tally alongside the native observed and motion-gate accepted steps. Preserve validation rejections rather than replacing or tuning them against the same evaluation data.
4. **Measurement availability:** Record kcal as *unavailable* for these three Build 10 sessions. The later partial-MET estimate should be assessed in new physical trials using the exact installed build and without changing the locked stride-length models.
5. **Synchronization:** This comparison uses local archives; the hosted `Aetron-staging` project was not yet populated with the observed sessions at the time of the earlier inspection. Successful local finalization does not prove remote synchronization or signed-worker completion.

## 5. Thesis-ready interpretation

Three real-world Walking recordings were examined using two wheel-based distance references and one independently counted 100-step reference. Under the provisional assumption that the photographed wheel readings of 284.4 m and 127.5 m correspond to the recorded sessions of 269.399 m and 127.655 m, respectively, the observed signed distance errors were −5.27% and +0.12%. The 100-step trial yielded 101 native sensor observations (+1% relative to the manual tally), whereas motion validation retained 84 steps (−16% relative to the tally). These observations demonstrate both the potential for close distance agreement in one trial and sensitivity of validated step counts to the motion-gating policy. Because the sample is small and the wheel-to-session association is not timestamp-verified, these findings are preliminary diagnostic evidence rather than a comprehensive estimate of system accuracy. Calorie output for all three historical recordings was unavailable; its observed value of zero must not be interpreted as physical energy expenditure.

### Evidence custody

Original device records: private copied Field RC `Documents/field-benchmark/client-results` and `Documents/field-benchmark/evaluation` from the December 13 inspection. Submitted reference photos: `IMG_0487.webp` and `IMG_0488.webp` (supplied in chat, not stored with the repository). Neither screenshot preserves GPS coordinate data here. No workout, raw sample, model coefficient or application configuration was modified for this report.
