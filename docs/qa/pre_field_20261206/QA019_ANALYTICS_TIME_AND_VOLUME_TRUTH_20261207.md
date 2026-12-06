# QA-019 — Current-period Analytics and unsupported training-volume claims

**2026-12-07 | Medium / P2 | SOURCE CORRECTED; native platform acceptance NOT TESTED.** The corrective code was prepared exclusively in a detached QA worktree from Git `4ca0d5c7100b129b579f338fbe35a896ddfaf04b`. No authenticated QA account, emulator application data, GPS reference, iOS app, production worker or backend service was modified by this investigation. QA-019 is a new source-level correctness defect, not a promotion of the already-failing Android `STATS-07` negative-path case.

## Reproducible defects in the existing implementation

1. `analytics_screen.dart` previously passed `DateTime.now()` into `_filterWorkouts` but, if the filtered period was empty, silently **fell back to the first saved workout's date**. The UI kept displaying **This Week**, **This Month** or **This Year** despite rendering an older period's data. An account with only a prior-year workout did not show the current period's `_EmptyAnalyticsPanel`; historical training values could be presented as current achievements. The current-year `Year` filter also included **future-dated** workouts from later in that calendar year.
2. `kinetic_performance_story_bento.dart` inferred that at least four sessions implied **evenly distributed training volume**. Four zero/unavailable-distance sessions, or skewed positive-distance sessions of 4.0km + 0.1km + 0.1km + 0.1km, do **not** support that claim. Four zero/unavailable-distance sessions compared with a previous 5km period also displayed an ungrounded **`-100% vs prev`** badge; the app cannot infer a measured decline from GPS-unavailable distance.

These defects are in **display and comparison semantics**. They do not prove altered saved-workout metrics, revised GPS measurements or a backend aggregation error.

## Bounded correction

- `_filterWorkouts` returns **only** the current local Week (last seven inclusive days), Month (last 30 inclusive days) or Year (January 1 through today's local date); no fallback to a historical reference date. All three periods exclude future-dated local workout dates. No workout is deleted, and the History/Personal Records lifetime data sources remain separate.
- When the current cohort's saved aggregate distance equals 0km, the **narrative** in `KineticPerformanceStoryBento` reports only the **number of recorded sessions**, which is defensible even if sensors had no distance measurement. It suppresses the `-100%` distance-comparison badge in this ambiguous state. This intentionally does **not** certify that the user exercised zero distance or that a sensor measured zero accurately. **Remaining limitation:** the separate hero distance and weekday chart can still display `0.0 km` / `0 km`; this patch does not introduce unambiguous per-session unavailable-versus-measured-zero distance provenance into those surfaces. Do not certify full measurement semantics from the narrative fix.
- A positive-distance period with four or more sessions reports its actual **count and rounded aggregate distance** rather than claiming uniform volume distribution from count alone. Existing verified positive percent-change branch and short positive workouts remain unchanged.

## Tests and independent limits

Deterministic widget tests use injected local in-memory workout lists, not fabricated device, backend or physical evidence. Explicit **RED before source fix**:

- `test/analytics_current_period_truth_test.dart`: three prior-year-only `This Week/Month/Year` cases incorrectly render historical values and one same-year future Year case incorrectly renders a future workout; current live workout control remains present. **4 RED / 1 control PASS** before correction.
- `test/kinetic_analytics_screen_test.dart`: EN/VI × four zero-distance sessions incorrectly show even-volume claims (**2 RED**); EN/VI × same zero sessions with a previous 5km period incorrectly show a `-100%` badge (**2 RED**); EN/VI × skewed four positive sessions incorrectly show even-volume claim (**2 RED**). These cases were introduced and failed before the corresponding source corrections.
- Final combined focused execution: **31/31 PASS**. Full standard `flutter test --no-pub --exclude-tags external-data --concurrency 4 --reporter expanded`: **1214 PASS / 6 SKIP / 0 FAIL**, command exit 0, full Flutter analyzer **No issues found**, changed-file formatter **0 differences**, `git diff --check` clean. Relative to the prior 1205 PASS baseline, exactly nine new widget tests were added.

**Native and scientific boundary:** These are **host-only** regression oracles. No fresh Android/iOS rebuild was installed with this patch, no native Z/S/E authenticated owner cohorts were constructed, and no raw GPS quality/validity claim is made. Android `STATS-07` remains **FAIL** pending its specified 18-screen (3 cohorts × 3 periods × 2 languages), independently authenticated Isar/backend/provenance matrix. The 16 physical Anti-Shake pairs, original Android `PERM-01` FAIL, and the `PRE-FIELD NOT READY` release gate remain unchanged.
