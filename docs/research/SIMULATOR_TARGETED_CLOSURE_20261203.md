# Targeted simulator verification

The iPhone 17 Pro simulator ran iOS 26.5 with Xcode 27.2 and a disposable loopback backend. The initial interaction build was `4fcbca7`. The published runtime `4adfec1` adds Android-specific Location Services guidance and correct English singular split counts. Its simulator build passed the native permission automation and the integrated Flutter regression.

| Check | Before | Targeted result |
| --- | --- | --- |
| Native permission acceptance | The baseline recorded Location denial but the acceptance harness exited before selection. | Fresh Location and Motion TCC decisions were made through actual native dialogs. XCTest selected **Cho phép khi dùng ứng dụng** (While Using the App) for Location and **Cho phép** (Allow) for Motion. The app then reached live Cycling with the Finish control. |
| Location recovery | The blocked dialog named a generic app permissions screen. | Under existing denial, the app named Privacy & Security, Location Services and While Using the App. Open Settings brought the native Settings app forward. Returning showed Start Cycling and waited for user action. The native acceptance check used a fresh permission decision. [Recovery dialog](system_verification_evidence/targeted-permission-denied.jpg) |
| Stop or continue | The baseline exposed each stop-sheet action twice in its accessibility label. | The native tree exposed one `Finish & save session` button and one `Continue workout` button with each label occurring exactly once. Continue returned to live Cycling and Finish saved the workout on the same run. Independent widget tests activated both the Flutter semantic action and the physical tap path. [Stop sheet](system_verification_evidence/targeted-stop.jpg) |
| Cycling splits | Summary showed pace per km under a speed-led header. | The same saved synthetic record displayed **61 km/h** in both Summary and Details. The paired widget tests use a fixed 0.5 km, 60 s split and expect **30 km/h** or **19 mph**. An unavailable legacy split shows `--` and cannot receive the fastest marker or an equivalent speed bar. After relaunch, History reopened the same record on the published build and displayed `1 split` and **61 km/h**. [Summary split](system_verification_evidence/targeted-cycling-splits.jpg) · [Published Details retest](system_verification_evidence/targeted-published-cycling-readback.jpg) |
| Route data status | Summary used Saved alongside quality badges without explaining their meaning. | The synthetic saved Cycling summary showed Verified with “Route data passed the app’s quality checks.” Widget tests verified distinct explanatory text for Verified, Partial and Unverified. A displayed badge describes the app quality check. |
| VoiceOver | Announcement and focus-order evidence was missing. | The runtime accessibility tree and control activation are verified. The installed iOS 26.5 simulator did not expose a VoiceOver toggle in Accessibility Settings, and the local XCUIVoiceOverService API requires iOS 27. Audible announcements and swipe focus order remain unobserved. [Apple XCTest automation](https://developer.apple.com/documentation/xcuiautomation) |

The app retains its existing visual layout. Cycling speed ordering and display use each persisted split's distance and duration. GNSS admission, route quality classification, saved split values and sensor estimators stay on the same code paths. The same-input widget checks and the fresh simulator record scope the changed behavior. The Walking replay addresses measurement behavior separately. [Simulator evidence](system_verification_evidence/targeted-simulator.json) · [Walking integrity](WALKING_MOTION_TARGETED_CLOSURE_20261203.md)

## Reproduce the native prompt check

Use a dedicated booted iOS simulator with the Debug fixture build installed, the app language set to English and an authenticated disposable account. Inject a synthetic moving route before the test. Reset permission decisions on that simulator and let XCTest select the UI buttons. The system dialog selector accepts English or Vietnamese. The launcher uses the `xcodeproj` Ruby gem available with CocoaPods and creates a disposable test project. The test ends when live Cycling is visible.

```sh
xcrun simctl privacy "$simulator" reset location com.aetron.app
xcrun simctl privacy "$simulator" reset motion com.aetron.app
xcrun simctl location "$simulator" start --speed=11 --interval=1 \
  37.33000,-122.03000 37.35500,-122.03000
ruby tooling/verification/ios/run_workout_permission_ui_test.rb "$simulator"
```

The actual test passed **1/1**. Flutter passed **68/68** across summary, details, live controls, stop resilience, unit display and native motion permission. Static analysis returned **0** issues. The independent fallback control and historical split checks passed **2/2**. [XCTest source](../../tooling/verification/ios/WorkoutPermissionUITests.swift) · [Regression receipt](system_verification_evidence/targeted-simulator.json) · [MARS assessment](MARS_ASSISTED_EVALUATION_REPORT.md)
