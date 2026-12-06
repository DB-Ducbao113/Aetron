# STATS-05 chart interaction fix — QA candidate, 2026-12-06

Clean isolated worktree: `.agent-qa-stats05-20261206` at `origin/research/adaptive-tracking` `1dd260dc5980144a13c3a871e1d35c70e23fbfdc`. Scope: the existing performance-story widget, new focused test, and this note. No cases/report changes; no backend, devices, private fixtures, or published code touched. **Uncommitted review candidate, not a native STATS-05 PASS.**

## Cause and implementation

The installed Android chart has seven bars but its `AnimatedFractionallySizedBox` columns had no tap handler, tooltip, or selectable semantics. Analytics already passes period-filtered saved `WorkoutSession` records, so interaction can live entirely in the widget without changing caller APIs.

- Converted `KineticPerformanceStoryBento` to `StatefulWidget`, preserving all constructor parameters. Each full weekday column has an `InkWell` and a separately accessible `Semantics` tap action with button/selected state and a value label. Each column has a minimum 48 logical px hit width, with horizontal scroll on narrow screens.
- Tapping Monday through Sunday highlights the bar and displays a persistent small detail `Mon · 0.183248787453134 km` using the unrounded stored weekday sum. An empty weekday or dataset displays `0 km`. For Month/Year, columns represent *sums over the selected period* for repeated weekdays, which is stated in accessible labels. Multiple sessions on the same local date aggregate correctly; nonfinite/negative source distances are excluded from chart heights.
- Clears selection on changed period or saved workout list, retains the chosen day during unit/language change. Provides VI/EN text, `Semantics(liveRegion: true)`, and zero-duration bar animation under OS Reduce Motion via existing `KineticTokens.respectingReduceMotion`.
- Fixed separate same-widget Imperial defect: old peak tag rendered canonical km numeric as `mi`. Peak badge and selected detail now both call `WorkoutFormatters.kmToMi` in Imperial; bar proportions remain based on canonical km. A source value of `1.609344 km` displays as `1.0 mi` in the peak badge.

## Verification

Fresh worktree had no `.dart_tool/package_config.json`; initial `flutter test --no-pub` crashed in Flutter's native-assets tooling (`Bad state: No element`). Fixed harness setup with `flutter pub get --offline`, without changing tracked dependencies. Before widget edits, all **five initial interaction tests failed** on the genuine missing tap/selection behavior (Monday/Sunday, zero/missing, month/year, locale/units, semantics). Added focused cases after source fix for Imperial peak value, multiple saved sessions, selection persistence on unit toggle and reset on period change, and a 320px dark viewport with large text.

Final command:

```sh
flutter test --no-pub test/kinetic_performance_story_bento_interaction_test.dart test/kinetic_analytics_screen_test.dart --reporter compact
```

**31 PASS / 0 FAIL** (9 new focused tests plus existing Analytics test suite). Whole-worktree `flutter analyze --no-pub`: **No issues found**. Targeted `dart format` and `git diff --check`: PASS. No source files outside the assigned widget/test/document scope changed.

## Self-review and native retest gate

Public constructor, Analytics period filtering, saved metrics, server authority, and database contracts are unchanged. The inline persistent selection detail deliberately replaces a transient floating tooltip for accessibility and complete precision; long values may wrap and should be visually checked on a real device. Theme and narrow/large-text widget tests passed; widget tests do not certify real TalkBack, hit-target ergonomics or native motion.

QA Lead should integrate only the owned patch into the accepted branch, rebuild a **new** Android QA app above native 6120613 with the existing trusted private configuration and without clearing Isar, record source/binary hashes, then retest STATS-05 by tapping Mon/Sun and all seven positions in Week/Month/Year, switching Metric↔Imperial and VI↔EN, checking zero and actual saved values, dark/light and narrow/large text, TalkBack selected announcements, Reduce Motion and no crash/overflow. The converted peak tag needs a separate visual check. Only native screenshot, full accessibility hierarchy, source and saved-data receipt support a QA Lead STATS-05 PASS. QA-001 and physical pre-field readiness remain independently blocked.
