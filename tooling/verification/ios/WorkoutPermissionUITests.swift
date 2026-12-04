import XCTest

final class WorkoutPermissionUITests: XCTestCase {
    private let app = XCUIApplication(bundleIdentifier: "com.aetron.app")
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    func testAcceptLocationAndMotionWhenStartingCycling() throws {
        continueAfterFailure = false
        app.launch()
        defer { app.terminate() }

        try tapAppButton("Record")
        try acceptNativePrompt("Location") { label in
            label.contains("while using") || label.contains("khi dùng") ||
                label.contains("khi sử dụng")
        }
        try tapAppButton("Cycling")
        try tapAppButton("Start Cycling")
        try tapAppButton("Continue")
        try acceptNativePrompt("Motion") { label in
            label == "allow" || label == "cho phép"
        }
        XCTAssertTrue(app.buttons["Finish workout"].waitForExistence(timeout: 20))
    }

    private func tapAppButton(_ label: String) throws {
        let button = app.buttons[label].firstMatch
        guard button.waitForExistence(timeout: 12) else {
            throw FixtureError.missingButton(label)
        }
        button.tap()
    }

    private func acceptNativePrompt(
        _ permission: String,
        matching matches: (String) -> Bool
    ) throws {
        let deadline = Date().addingTimeInterval(12)
        while Date() < deadline {
            for target in [springboard, app] {
                let alert = target.alerts.firstMatch
                guard alert.exists else { continue }
                if let choice = alert.buttons.allElementsBoundByIndex.first(where: {
                    matches($0.label.lowercased())
                }) {
                    print("Accepted \(permission): \(choice.label)")
                    choice.tap()
                    return
                }
            }
            Thread.sleep(forTimeInterval: 0.2)
        }
        throw FixtureError.missingPrompt(permission)
    }

    private enum FixtureError: Error {
        case missingButton(String)
        case missingPrompt(String)
    }
}
