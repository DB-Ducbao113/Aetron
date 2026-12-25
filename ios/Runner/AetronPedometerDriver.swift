import CoreMotion
import Foundation

// Keep Core Motion access separate from channel delivery so native lifecycle
// and late-callback custody can be tested without claiming simulated steps.
struct AetronPedometerReading {
  let steps: Int
  let startDate: Date
  let endDate: Date
  let cadenceStepsPerSecond: Double?
  let distanceMeters: Double?

  init(steps: Int, startDate: Date, endDate: Date,
       cadenceStepsPerSecond: Double?, distanceMeters: Double?) {
    self.steps = steps
    self.startDate = startDate
    self.endDate = endDate
    self.cadenceStepsPerSecond = cadenceStepsPerSecond
    self.distanceMeters = distanceMeters
  }

  init(data: CMPedometerData) {
    self.init(
      steps: data.numberOfSteps.intValue,
      startDate: data.startDate,
      endDate: data.endDate,
      cadenceStepsPerSecond: data.currentCadence?.doubleValue,
      distanceMeters: CMPedometer.isDistanceAvailable() ? data.distance?.doubleValue : nil
    )
  }
}

protocol AetronPedometerDriver: AnyObject {
  var stepCountingAvailable: Bool { get }
  var cadenceAvailable: Bool { get }
  var distanceAvailable: Bool { get }
  var authorizationStatus: CMAuthorizationStatus { get }
  func query(from start: Date, to end: Date,
             completion: @escaping (AetronPedometerReading?, Error?) -> Void)
  func startUpdates(from start: Date,
                    handler: @escaping (AetronPedometerReading?, Error?) -> Void)
  func stopUpdates()
}

final class CoreMotionPedometerDriver: AetronPedometerDriver {
  private let pedometer = CMPedometer()

  var stepCountingAvailable: Bool { CMPedometer.isStepCountingAvailable() }
  var cadenceAvailable: Bool { CMPedometer.isCadenceAvailable() }
  var distanceAvailable: Bool { CMPedometer.isDistanceAvailable() }
  var authorizationStatus: CMAuthorizationStatus {
    if #available(iOS 11.0, *) { return CMPedometer.authorizationStatus() }
    return .authorized
  }

  func query(from start: Date, to end: Date,
             completion: @escaping (AetronPedometerReading?, Error?) -> Void) {
    pedometer.queryPedometerData(from: start, to: end) { data, error in
      completion(data.map(AetronPedometerReading.init(data:)), error)
    }
  }

  func startUpdates(from start: Date,
                    handler: @escaping (AetronPedometerReading?, Error?) -> Void) {
    pedometer.startUpdates(from: start) { data, error in
      handler(data.map(AetronPedometerReading.init(data:)), error)
    }
  }

  func stopUpdates() { pedometer.stopUpdates() }
}
