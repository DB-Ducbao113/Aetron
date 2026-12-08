import CoreMotion
import Flutter
import UIKit
import XCTest
@testable import Runner

private final class StubPedometerDriver: AetronPedometerDriver {
  var stepCountingAvailable = true
  var cadenceAvailable = true
  var distanceAvailable = true
  var authorizationStatus: CMAuthorizationStatus = .authorized
  var startCount = 0
  var stopCount = 0
  var lastQuery: (Date, Date)?
  var queryCompletion: ((AetronPedometerReading?, Error?) -> Void)?
  var updateHandler: ((AetronPedometerReading?, Error?) -> Void)?

  func query(from start: Date, to end: Date,
             completion: @escaping (AetronPedometerReading?, Error?) -> Void) {
    lastQuery = (start, end)
    queryCompletion = completion
  }

  func startUpdates(from start: Date,
                    handler: @escaping (AetronPedometerReading?, Error?) -> Void) {
    startCount += 1
    updateHandler = handler
  }

  func stopUpdates() { stopCount += 1 }
}

final class RunnerTests: XCTestCase {
  private func reading(at timestamp: TimeInterval, steps: Int = 12) -> AetronPedometerReading {
    AetronPedometerReading(
      steps: steps,
      startDate: Date(timeIntervalSince1970: timestamp - 1),
      endDate: Date(timeIntervalSince1970: timestamp),
      cadenceStepsPerSecond: 1.5,
      distanceMeters: 8.25
    )
  }

  func testMotionPermissionAndChannelStatusReflectDriver() {
    let driver = StubPedometerDriver()
    driver.stepCountingAvailable = false
    driver.authorizationStatus = .denied
    let plugin = AetronStepSensorPlugin(pedometer: driver)
    var status: [String: Any]?
    plugin.handle(FlutterMethodCall(methodName: "checkStatus", arguments: nil)) {
      status = $0 as? [String: Any]
    }
    XCTAssertEqual(status?["isAvailable"] as? Bool, false)
    XCTAssertEqual(status?["hasPermission"] as? Bool, false)
    XCTAssertEqual(status?["isCadenceAvailable"] as? Bool, true)
    XCTAssertEqual(status?["isDistanceAvailable"] as? Bool, true)
    XCTAssertEqual(status?["isHistoricalQueryAvailable"] as? Bool, false)

    var permission: Bool?
    plugin.handle(FlutterMethodCall(methodName: "requestPermission", arguments: nil)) {
      permission = $0 as? Bool
    }
    XCTAssertEqual(permission, false)
    XCTAssertNil(driver.queryCompletion)
  }

  func testHistoricalQueryRejectsMalformedTimeAndReturnsCapturedInterval() {
    let driver = StubPedometerDriver()
    let plugin = AetronStepSensorPlugin(pedometer: driver)
    var result: Any?
    for arguments in [
      ["startMs": 2000, "endMs": 1000],
      ["startMs": "invalid", "endMs": 2000],
      ["startMs": Double.infinity, "endMs": 2000]
    ] {
      plugin.handle(FlutterMethodCall(methodName: "queryHistoricalSteps", arguments: arguments)) {
        result = $0
      }
      XCTAssertNil(result)
      XCTAssertNil(driver.lastQuery)
    }

    plugin.handle(FlutterMethodCall(methodName: "queryHistoricalSteps", arguments: [
      "startMs": 1000, "endMs": 2000
    ])) { result = $0 }
    XCTAssertEqual(driver.lastQuery?.0.timeIntervalSince1970, 1)
    XCTAssertEqual(driver.lastQuery?.1.timeIntervalSince1970, 2)
    let delivered = expectation(description: "historical Core Motion callback")
    driver.queryCompletion?(reading(at: 2, steps: 7), nil)
    DispatchQueue.main.async { delivered.fulfill() }
    wait(for: [delivered], timeout: 2)
    let interval = result as? [String: Any]
    XCTAssertEqual(interval?["steps"] as? Int, 7)
    XCTAssertEqual(interval?["endMs"] as? Int64, 2000)
  }

  func testFirstMotionPermissionRequestWaitsForCoreMotionResult() {
    let driver = StubPedometerDriver()
    driver.authorizationStatus = .notDetermined
    let plugin = AetronStepSensorPlugin(pedometer: driver)
    var requestCompleted = false
    let permissionResult = expectation(description: "Core Motion permission callback")
    plugin.handle(FlutterMethodCall(methodName: "requestPermission", arguments: nil)) {
      requestCompleted = true
      XCTAssertEqual($0 as? Bool, true)
      permissionResult.fulfill()
    }
    XCTAssertFalse(requestCompleted, "Permission must not be assumed before the OS responds")
    XCTAssertNotNil(driver.queryCompletion)
    driver.authorizationStatus = .authorized
    driver.queryCompletion?(nil, nil)
    wait(for: [permissionResult], timeout: 2)
  }

  func testEventChannelCustodyAndStopRejectsLateCallback() {
    let driver = StubPedometerDriver()
    let plugin = AetronStepSensorPlugin(pedometer: driver)
    var delivered: [[String: Any]] = []
    let first = expectation(description: "one captured event")
    XCTAssertNil(plugin.onListen(withArguments: nil) { item in
      guard let event = item as? [String: Any] else { return }
      delivered.append(event)
      first.fulfill()
    })
    XCTAssertEqual(driver.startCount, 1)
    let originalCallback = driver.updateHandler
    originalCallback?(reading(at: 1_700_000_000), nil)
    wait(for: [first], timeout: 2)
    XCTAssertEqual(delivered.first?["rawSteps"] as? Int, 12)
    XCTAssertEqual(delivered.first?["timestampMs"] as? Int64, 1_700_000_000_000)
    XCTAssertEqual(delivered.first?["distance"] as? Double, 8.25)
    XCTAssertEqual(delivered.first?["source"] as? String, "iosCoreMotion")

    XCTAssertNil(plugin.onCancel(withArguments: nil))
    XCTAssertEqual(driver.stopCount, 1)
    originalCallback?(reading(at: 1_700_000_001, steps: 50), nil)
    let drained = expectation(description: "dispatch queue drained after cancellation")
    DispatchQueue.main.async { drained.fulfill() }
    wait(for: [drained], timeout: 2)
    XCTAssertEqual(delivered.count, 1, "A canceled stream must not receive custody events")

    let restarted = expectation(description: "new native subscription")
    XCTAssertNil(plugin.onListen(withArguments: nil) { item in
      if item is [String: Any] { restarted.fulfill() }
    })
    XCTAssertEqual(driver.startCount, 2)
    driver.updateHandler?(reading(at: 1_700_000_002, steps: 1), nil)
    wait(for: [restarted], timeout: 2)
    XCTAssertNil(plugin.onCancel(withArguments: nil))
    XCTAssertEqual(driver.stopCount, 2)
  }

  func testBackgroundNotificationDoesNotActAsAnImplicitSensorStop() {
    let driver = StubPedometerDriver()
    let plugin = AetronStepSensorPlugin(pedometer: driver)
    XCTAssertNil(plugin.onListen(withArguments: nil) { _ in })
    NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
    XCTAssertEqual(driver.stopCount, 0)
    XCTAssertNil(plugin.onCancel(withArguments: nil))
    XCTAssertEqual(driver.stopCount, 1)
    // This is a local notification simulation, NOT an iOS background execution test.
  }

  func testLiveActivityUnknownMethodDoesNotCreateActivity() {
    let plugin = WorkoutLiveActivityPlugin()
    var invoked = false
    plugin.handle(FlutterMethodCall(methodName: "unsupported", arguments: nil)) {
      invoked = true
      XCTAssertTrue(($0 as AnyObject) === FlutterMethodNotImplemented)
    }
    XCTAssertTrue(invoked)
    XCTAssertNotNil(Bundle.main.object(forInfoDictionaryKey: "NSMotionUsageDescription"))
  }
}
