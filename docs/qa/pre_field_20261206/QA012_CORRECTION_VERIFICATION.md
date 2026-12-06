# QA-012 Android dock inset correction

Native6120609 light/dark screenshots independently confirm the Android three-button system strip covers bottom tab labels. The dock used iOS home-indicator clearance for Android. The correction reserves Android full viewPadding.bottom plus existing8/12dp clearance; all shared footprint/scroll/scrim callers use that same value. iOS geometry is preserved.

The new widget reproduction fails RED: Home label bottom768.75 exceeds safe boundary752 with48dp system inset. GREEN:11PASS across retained-tab and iPhone standardization suites; tests cover24/48dp Android insets and existing iOS layout/navigation. Independent code reviewer APPROVE, no findings, independently reran11PASS/0FAIL. Its log SHA256 isfdd55948b92104e0bd36cda5e27bb947d6201a2f87908ea6bc133d0b6e787f1b.

Source-fixed; native rebuilt Android retest and final full regression remain pending. Build6120610 predates this correction. UI-01/UI-02 Android retain FAIL until native verification. This correction changes only dock layout, not metrics or tracking.
