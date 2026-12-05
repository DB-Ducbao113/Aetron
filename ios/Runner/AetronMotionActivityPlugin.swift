import CoreMotion
import Flutter
import UIKit

/// Original Apple motion flags only. Foreground availability is explicit;
/// suspend/resume never backfills a stationary duration or fabricates a rate.
final class AetronMotionActivityPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private let manager = CMMotionActivityManager()
  private var sink: FlutterEventSink?
  private var observers: [NSObjectProtocol] = []
  private var generation = 0

  static func register(with registrar: FlutterPluginRegistrar) {
    let plugin = AetronMotionActivityPlugin()
    FlutterEventChannel(name: "com.aetron.app/motion_activity",
      binaryMessenger: registrar.messenger()).setStreamHandler(plugin)
  }

  override init() {
    super.init()
    observers.append(NotificationCenter.default.addObserver(
      forName: UIApplication.willResignActiveNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.invalidate("inactive") })
    observers.append(NotificationCenter.default.addObserver(
      forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.startIfAvailable() })
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    startIfAvailable()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    invalidate("cancelled")
    sink = nil
    return nil
  }

  private func invalidate(_ reason: String) {
    generation += 1
    manager.stopActivityUpdates()
    sink?(["available": false, "reason": reason,
      "received_time_us": Int64((Date().timeIntervalSince1970 * 1_000_000).rounded())])
  }

  private func startIfAvailable() {
    guard sink != nil else { return }
    invalidate("awaiting_current")
    guard UIApplication.shared.applicationState == .active else {
      invalidate("inactive"); return
    }
    guard CMMotionActivityManager.isActivityAvailable() else {
      invalidate("unsupported"); return
    }
    let authorization = CMMotionActivityManager.authorizationStatus()
    guard authorization != .denied && authorization != .restricted else {
      invalidate("permission_unavailable"); return
    }
    let token = generation
    manager.startActivityUpdates(to: .main) { [weak self] activity in
      guard let self, self.generation == token, self.sink != nil else { return }
      guard UIApplication.shared.applicationState == .active else {
        self.invalidate("inactive"); return
      }
      guard let activity else {
        self.sink?(["available": false, "reason": "no_observation"]); return
      }
      self.sink?([
        "available": true,
        "stationary": activity.stationary, "walking": activity.walking,
        "running": activity.running, "cycling": activity.cycling,
        "automotive": activity.automotive, "unknown": activity.unknown,
        "confidence": activity.confidence.rawValue,
        "start_time_us": Int64((activity.startDate.timeIntervalSince1970 * 1_000_000).rounded()),
        "received_time_us": Int64((Date().timeIntervalSince1970 * 1_000_000).rounded())
      ])
    }
  }

  deinit {
    manager.stopActivityUpdates()
    for observer in observers { NotificationCenter.default.removeObserver(observer) }
  }
}
