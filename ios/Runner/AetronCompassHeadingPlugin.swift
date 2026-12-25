import CoreLocation
import Flutter
import UIKit

/// Presentation-only heading; never starts location or workout acquisition.
final class AetronCompassHeadingPlugin: NSObject, FlutterPlugin, FlutterStreamHandler,
  CLLocationManagerDelegate {
  private let manager = CLLocationManager()
  private var sink: FlutterEventSink?

  override init() {
    super.init()
    manager.delegate = self
    manager.headingFilter = 1
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = AetronCompassHeadingPlugin()
    let channel = FlutterEventChannel(
      name: "com.aetron.app/compass_heading",
      binaryMessenger: registrar.messenger()
    )
    channel.setStreamHandler(instance)
    registrar.addApplicationDelegate(instance)
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError? {
    manager.stopUpdatingHeading()
    sink = events
    guard CLLocationManager.headingAvailable() else {
      events(FlutterError(code: "heading_unavailable", message: "Compass unavailable", details: nil))
      return nil
    }
    manager.startUpdatingHeading()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    manager.stopUpdatingHeading()
    sink = nil
    return nil
  }

  func applicationDidEnterBackground(_ application: UIApplication) {
    manager.stopUpdatingHeading()
  }

  func applicationDidBecomeActive(_ application: UIApplication) {
    if sink != nil && CLLocationManager.headingAvailable() {
      manager.startUpdatingHeading()
    }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateHeading heading: CLHeading) {
    guard sink != nil, heading.headingAccuracy >= 0 else { return }
    let value = heading.trueHeading >= 0 ? heading.trueHeading : heading.magneticHeading
    guard value.isFinite, value >= 0 else { return }
    sink?(value.truncatingRemainder(dividingBy: 360))
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    manager.stopUpdatingHeading()
    sink?(FlutterError(code: "heading_failed", message: "Compass unavailable", details: nil))
  }

  deinit {
    manager.stopUpdatingHeading()
  }
}
