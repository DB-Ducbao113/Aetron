# AI-assisted MARS application evaluation

**2026-12-03 · exploratory objective 3.69/5, subjective 2.88/5.** Two agents independently rated a shared, 34-screenshot interaction record and its accessibility trees from the real Aetron `43f769a` iPhone 17 Pro Simulator app. The operator exercised the synthetic fixture and manually controlled the simulator route. The raters reviewed the captures before seeing each other's judgments. This is AI-assisted review of a captured workflow. Independent human-expert MARS validation and full-app efficacy evidence remain unavailable. [Original scale](https://mhealth.jmir.org/2015/1/e27) · [B02 scoring protocol](app_validation/AETRON_APPLICATION_EVALUATION_PLAN.md#b02--application-quality-mars) · [Actual app workflow](SIMULATOR_FUNCTIONAL_TEST_REPORT.md)

| Domain | Rater 1 | Rater 2 | Mean |
| --- | ---: | ---: | ---: |
| Engagement | 3.80 | 3.80 | 3.80 |
| Functionality | 3.25 | 3.75 | 3.50 |
| Aesthetics | 4.00 | 4.00 | 4.00 |
| Information quality, partial | 3.50 | 3.40 | 3.45 |
| Objective, exploratory | 3.6375 | 3.7375 | 3.6875 |
| Subjective, hypothetical | 2.75 | 3.00 | 2.875 |

Both omitted item 13 for missing version-matched store material. Item 18 was unevaluated by rater 1 and rated 2 by rater 2. The evidence-base item was omitted by both, recorded as N/E by rater 1 and N/A by rater 2. Objective means use each rater's available items and weight the four domains equally. On the 16 common numeric objective items the two-rater domain-weighted mean was **3.73125/5**. Three common objective ratings differed by one point (ease, gesture design and visual information). The star judgment differed by one point and the other subjective items agreed. One app and two AI ratings provide no interrater reliability estimate.

The engineering review confirmed that simulator automation denied the native Location prompt in the baseline. A post-rating simulator retest resolved the incorrect version badge. The later targeted follow-up verified native acceptance, permission recovery, confirmation semantics, status interpretation and Cycling split units. [Verified version correction](SIMULATOR_FUNCTIONAL_TEST_REPORT.md#settings-version-correction) · [Targeted simulator follow-up](SIMULATOR_TARGETED_CLOSURE_20261203.md)

Screenshot numbers refer to `ui/` under the private verification root. Selected synthetic screenshots are published in the [evidence manifest](system_verification_evidence/manifest.json).

## Rater 1

AI-assisted review of 34 screenshots numbered 01–35 and their available accessibility trees and recorded interactions. Capture 06 is a tree only. The evidence is the running iOS Simulator app using a synthetic account and injected locations. The rater reviewed the shared interaction evidence independently, without operating the simulator or consulting other ratings. Ratings use the published MARS item structure and 1–5 scale. N/E records insufficient evidence. [Stoyanov et al., MARS Methods](https://mhealth.jmir.org/2015/1/e27) · [Original Multimedia Appendix 2](https://jmir.org/api/download?alt_name=mhealth_v3i1e27_app2.pdf&filename=86161240dc0e5f7e86306b19d1bcd1a8.pdf)

| Item | Rating | Simulator evidence and reason |
| --- | ---: | --- |
| 01 Entertainment | 3 | Weekly progress, a streak and achievements offer light motivation (02, 30, 35). The workout remains primarily utilitarian. |
| 02 Interest | 4 | Route previews, sport-specific live metrics, training-plan examples and a weekly trend give several ways to inspect performance (02, 12, 23, 27–29, 34–35). |
| 03 Customization | 4 | Theme changes visibly and persists across screens. Settings expose language, units, reminders and privacy controls, while Home has an adjustable weekly target (02, 31–35). Only the theme applies end to end in this evidence set. |
| 04 Interactivity | 4 | Pause, Resume, Continue and Finish & Save give visibly different outcomes. GPS degraded/recovered feedback and theme confirmation are observable (09–15, 20–21, 24–27, 32–33). Reminder delivery was outside these captures. |
| 05 Target group | 4 | Mode presets, visible start actions and prominent distance and pace/speed suit recreational walking, running and cycling (02, 05, 09, 19, 23). Labels such as “Period telemetry matrix” are less accessible to first-time exercisers (16, 28). |
| 06 Performance | 3 | All three observed modes update and reach Summary. Walking reappears after relaunch and Cycling shows GPS recovery (12–18, 19–28). Weak GPS and continued-workout feedback operate, while the observed controls and capture cadence give limited evidence of perceived latency. |
| 07 Ease of use | 3 | Primary actions are legible and the empty History state leads to Record (03, 05, 08, 10, 14). The permission recovery explanation uses generic “App Settings > Permissions > Location” wording for iOS (04), and the paused-state “15:00” needs explanation (10–11). The native prompt sequence is outside this rating. |
| 08 Navigation | 4 | The five-tab structure and progression from recording to Summary, History and details are recognizable across repeated flows. Profile leads to Settings and Appearance (02–03, 14–18, 27–33). A calendar affordance is visible, with its endpoint outside the reviewed captures. |
| 09 Gestural design | 3 | Observed taps and scrolling follow familiar patterns on settings, theme selection and tab navigation (28–35). Some workout map actions use small or icon-only controls (09, 23). Pinch and native assistive gestures remain unobserved. |
| 10 Layout | 4 | Live distance and primary actions receive the most space and analytics cards group related values (09–14, 29, 34). The floating tab bar visually overlaps lower card content and secondary labels are small (28, 30, 34–35). |
| 11 Graphics | 4 | Route pins, polylines, sport glyphs and charts appear crisp. Theme palettes remain coherent (15, 19, 27, 29, 33–35). Gym-use visibility over changing satellite imagery remains unknown. |
| 12 Visual appeal | 4 | Consistent rounded surfaces, type hierarchy and blue accents carry between light and dark Home, Settings and Analytics (02, 29, 31, 33–35). Pale secondary text and glass-on-image controls weaken contrast in spots (05, 09, 15). |
| 13 Accuracy of app-store description | N/E | No version-matched store listing was supplied with the captured build. The sign-in view (01) provides no store description. |
| 14 Goals | 4 | Home presents a concrete distance target and progress, with an Adjust action. Analytics exposes a fitness-goal setup entry (02, 34–35). Goal setup and attainment were outside these captures. |
| 15 Quality of information | 3 | Units and key values are readable. Walking distance agrees at 0.06 km across Summary, History and detail (15–17). “Verified”, “Unverified” and “Partial” appear without an explanation in the captured Summary views (15, 22, 27). No scientific accuracy is inferred. |
| 16 Quantity of information | 4 | Summary, detailed reference values, date and sport filters, and weekly metrics provide useful levels of detail (15–17, 27–29, 34). Some unavailable readings appear only as dashes and lack a reason on the main surface. |
| 17 Visual information | 3 | Weekly bars and mode breakdown label their measures, and Summary plots a visible route (15, 27, 29, 34). The Walking detail preview does not visibly show the same connecting path through its endpoints (17). Cycling's dashed section has no visible explanation (27). |
| 18 Credibility | N/E | Brand and version are visible (01, 31), while the captured screens and absent store metadata do not establish the original rubric's source credentials. |
| 19 Evidence base | N/E | No qualifying published efficacy evaluation of this build was provided. Synthetic verification and repository benchmarks are insufficient evidence for this item. |
| 20 Recommendation | 3 | Hypothetical recommendation to a limited audience seeking straightforward multisport logging. The complete record and revisit flow is visible (15–18, 22, 27–28). |
| 21 Estimated use | 4 | Hypothetical 10–50 uses over a year if relevant. History continuity, a weekly target and multiple exercise modes support repeated use (18, 28, 35). |
| 22 Willingness to pay | 1 | The hypothetical response is no given the unresolved measurement-state explanations in Summary (15, 22, 27). |
| 23 Overall stars | 3 | Three stars for the observed prototype experience, with functional recording and navigation retained alongside clarity issues (04, 15–17, 22, 27). |

Engagement **3.80** (5/5), functionality **3.25** (4/4), aesthetics **4.00** (3/3), and information **3.50** (4/7). The equally weighted objective mean is **3.6375 / 5** on 16/19 scored items. The four hypothetical subjective ratings have a separate mean of **2.75 / 5**. AI-assisted appraisal reflects the captured workflows, with no accessibility certification, market comparison or health efficacy claim.

### Findings for verification

- Update or localize the blocked-permission recovery path to match the iOS destination and verify a denied-to-granted cycle through the dialog (04). The native permission prompt itself is outside this assessment.
- Confirm whether Walking detail is intended to draw the route. Summary shows its connected line clearly and detail shows start and end pins on the same place, with no clearly visible connecting stroke (15, 17).
- Explain the verification-state labels and dashed route intervals in-context, and verify accessible labels for unavailable quantities and map controls (09, 15, 17, 22, 27). Check the contrast of pale labels and the reading/tap order near the floating navigation (28, 30, 34–35) through separate accessibility testing.
## Evaluator 2

Independent AI-assisted scoring of the shared iPhone 17 Pro simulator capture (`01`–`35`) from the 2026-12-03 workflow. Evidence identifiers are PNG and accessibility-tree filename prefixes in the local `ui` directory. I viewed all available shared screenshots and sampled the native accessibility trees for the key flows. The archive shows the actual app with a loopback test account and simulated locations. My rating uses a shared recorded workflow, with no additional direct gestures by this evaluator. Training plans, calendar content, notification delivery, chart exploration across multiple weeks, camera, text scaling, VoiceOver announcements and physical sensor performance lack direct evidence in the common capture. No ratings were discussed before scoring. The published five-level item anchors and the repository B02 scoring rules were used. [Original MARS Appendix 2](https://jmir.org/api/download?alt_name=mhealth_v3i1e27_app2.pdf&filename=86161240dc0e5f7e86306b19d1bcd1a8.pdf) · [Repository B02 protocol](app_validation/AETRON_APPLICATION_EVALUATION_PLAN.md#b02--application-quality-mars)

| Item | Score | Observation and rationale |
| --- | ---: | --- |
| 1 Entertainment | 3 | Streak, achievement and training-plan cues add brief variety. The observed sessions center on a utilitarian recorder. `02`, `30`, `35`. |
| 2 Interest | 4 | Live maps and a route recap make sessions easy to revisit. Weekly distance and sport breakdown give short-term feedback beyond a list. `12`, `15`, `29`, `34`. |
| 3 Customization | 4 | Goal adjustment, units, theme, language and reminder schedule are offered. The capture verifies the theme change across screens. Save/relaunch retention for the other settings is unresolved. `02`, `31`–`35`. |
| 4 Interactivity | 4 | Countdown, pause/resume, continue/save choice and GPS recovery provide visible responses. The theme change displays a confirmation. `08`, `10`–`14`, `20`–`21`, `25`–`26`, `33`. |
| 5 Target group | 4 | The mode selector, pace for foot activities and speed for Cycling fit recreational activity tracking. Phrases such as “Period telemetry matrix” are less approachable to a first-time user. `05`, `12`, `23`, `28`. |
| 6 Performance | 3 | After simulator permission setup, all three runs produced summaries and History retained the Walking record through relaunch. First Start encountered a blocking Location dialog. `04`–`09`, `15`–`18`, `22`, `27`–`28`. |
| 7 Ease of use | 4 | Empty-state CTAs, tab labels and explicit pause/finish actions guide the core tasks. The first permission message leaves recovery to Settings, and the finish affordance is an icon in active recording. `02`–`05`, `09`–`14`. |
| 8 Navigation | 4 | Five persistent labeled tabs lead to the main sections. History supports detail drill-down and screens present clear back affordances. The permission exit and the scroll needed to reach lower content add friction. `03`, `04`, `15`–`18`, `28`–`34`. |
| 9 Gestural design | 4 | Recorded taps, scrolls and confirmation sheets follow familiar patterns. The primary action changes predictably on pause and resume. The active flag and adjacent lock controls are less self-explanatory than the paused labels. `09`–`14`, `19`–`21`, `32`–`34`. |
| 10 Layout | 4 | Distance and primary actions get clear priority. Dense secondary text and tab-adjacent content on Home and Analytics require more scanning or scrolling. `02`, `09`, `16`, `29`, `34`–`35`. |
| 11 Graphics | 4 | Map, route overlay, glyphs and mode styling are coherent across recording and Summary. Translucent controls over busy satellite detail can be harder to parse in some states. `05`, `09`, `15`, `23`, `27`, `32`–`35`. |
| 12 Visual appeal | 4 | The light and dark versions preserve hierarchy, with coordinated rounded cards, typography and spacing. Muted small labels and translucent surfaces reduce some visual clarity. `02`, `15`, `29`, `33`–`35`. |
| 13 Store description accuracy | N/E | The shared simulator evidence contains no store listing to verify against the observed sign-in, recording, History and analytics. A missing artifact is treated as missing evidence rather than proof that the app has no description. This is mandatory in a complete score and is omitted from the partial information mean. `01`–`03`, `28`–`29`. |
| 14 Goals | 4 | Weekly distance uses a numeric target, period and progress, with an adjustment affordance. Analytics offers a fitness goal setup. The displayed default is measurable and adjustable, with attainability depending on the user. `02`, `34`–`35`. |
| 15 Quality of information | 3 | Summary and details call out metric units, moving/elapsed time and estimate availability. Status badges offer little visible context about what they certify, and Cycling shows a split in min/km beneath speed-led values. `15`, `17`, `22`, `27`. |
| 16 Quantity of information | 4 | Workout map, pace or speed, time breakdown, splits, History filters and Analytics provide broad coverage. The visible screens give little explanation of status or missing metrics. `15`–`17`, `27`–`29`, `34`. |
| 17 Visual information | 4 | The map gives an understandable trace with endpoints. Analytics pairs the weekly chart and sport shares with labeled numeric totals. The compact labels and sparse sample history limit what could be judged. `15`, `27`, `29`, `34`. |
| 18 Credibility | 2 | Visible branding, version and coherent product presentation indicate an identifiable app. The observed surfaces provide no verifiable institutional or funding attribution. `01`, `30`–`33`. |
| 19 Evidence base | N/A | No published whole-app trial supporting a MARS evidence anchor was identified in the supplied evidence. These simulator runs and the registered component and replay results supply engineering evidence. `09`–`28`, B02 evaluator protocol. |
| 20 Recommend | 3 | A provisional recommendation for recreational users interested in a multi-mode log, with caution about first-use permissions and metric interpretation. `04`, `15`, `22`, `27`–`29`. |
| 21 Use over next year | 4 | Projected use of 10–50 sessions for a relevant recreational profile, supported by multi-mode recording and weekly tracking. `02`, `23`, `28`, `35`. |
| 22 Pay | 1 | The archive supports interest in basic recording. It offers insufficient evidence of sustained value or validated outcomes for a payment choice. `15`, `22`, `27`–`29`. |
| 23 Stars | 4 | Coherent everyday recording, History and summaries support four stars in this scenario, with first-use permission and interpretation friction. `04`, `15`–`18`, `22`, `27`–`29`, `33`–`35`. |

| Score | Mean | Numeric support |
| --- | ---: | --- |
| A Engagement | 3.80 | 5/5 |
| B Functionality | 3.75 | 4/4 |
| C Aesthetics | 4.00 | 3/3 |
| D Information | 3.40 | 5/7, partial |
| Objective score | 3.7375 | 17/19 objective items, exploratory partial mean across four domains |
| E Subjective | 3.00 | 4/4, projected judgments |

### Verified usability observations

- `04` shows the location blocker with Cancel and Open Settings. `05` still shows Enable GPS. The recording screens after simulator permission setup establish that the permission problem can gate the ordinary first workout. Treat the setup path as a test precondition and verify the permission fix with a clean simulator's native prompt and visible Start outcome.
- `14-walk-finish-dialog.tree` exposes `Finish & save session` and `Continue workout` twice within each button label. The History and Analytics trees also expose some redundant button/static text labels. These are accessibility-tree observations. VoiceOver announcements, focus order and touch coverage were untested.
- `15`, `22` and `27` expose Unverified, Verified and Partial while using the same Saved marker. The Cycling card also mixes an average speed in km/h with a split in min/km. Explicit explanations for verification and a sport-appropriate split unit would improve interpretation. The synthetic/mock test conditions do not explain what a physical workout verified on live transport would establish.

## Evaluator 2 targeted reassessment

An independent AI evaluator compared the four affected items with fresh iPhone 17 Pro simulator screenshots, accessibility trees and action records from the `4fcbca7` interaction build. The published `4adfec1` build separately passed the native prompt retest. The original aggregate ratings above remain the baseline. [Original MARS item anchors](https://jmir.org/api/download?alt_name=mhealth_v3i1e27_app2.pdf&filename=86161240dc0e5f7e86306b19d1bcd1a8.pdf) · [Simulator evidence and scope](SIMULATOR_TARGETED_CLOSURE_20261203.md)

| Item | Baseline → follow-up | Evidence and rationale |
| --- | ---: | --- |
| 07 Ease of use | 4 → 4 | The denial dialog names the permission path and tells the user to return and tap Start. Settings opened and Aetron returned to Record. A separate native acceptance run reached live Cycling. Recovery still involves navigating iOS Settings. [Denial dialog](system_verification_evidence/targeted-permission-denied.jpg) |
| 09 Gestural design | 4 → 4 | The native tree offered one action each for Continue and Finish. Continue returned to live tracking and Finish saved the workout. Accessibility announcement and swipe order lack runtime evidence. [Stop sheet](system_verification_evidence/targeted-stop.jpg) |
| 15 Quality of information | 3 → 4 | Summary explains Verified as the result of the app's route checks. The same saved Cycling split shows 61 km/h on both screens. The explanation uses small type. The interaction build displayed “1 splits”. The published build showed “1 split” on the saved record reopened through History. [Summary](system_verification_evidence/targeted-cycling-splits.jpg) · [Published Details retest](system_verification_evidence/targeted-published-cycling-readback.jpg) |
| 17 Visual information | 4 → 4 | The split speed bar and labels communicate the observed metric consistently. The run contains one split, so the visual comparison across multiple splits still lacks fresh simulator evidence. [Details](system_verification_evidence/targeted-cycling-details-splits.jpg) |

The follow-up covers simulator usability. Human-expert MARS, physical sensor accuracy and audible VoiceOver remain unverified.
