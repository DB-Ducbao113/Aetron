import Foundation
public enum CMAuthorizationStatus { case authorized, notDetermined }
public final class CMPedometerData {
    public let numberOfSteps: NSNumber
    public let startDate: Date
    public let endDate: Date
    public let currentCadence: NSNumber?
    public let distance: NSNumber?
    public init(_ steps: Int) {
        numberOfSteps = NSNumber(value: steps)
        startDate = Date(timeIntervalSince1970: 0)
        endDate = Date(timeIntervalSince1970: 1)
        currentCadence = NSNumber(value: 1.5)
        distance = NSNumber(value: 20.0)
    }
}
public final class CMPedometer {
    public static var callbacks: [(CMPedometerData?, Error?) -> Void] = []
    public init() {}
    public static func isStepCountingAvailable() -> Bool { true }
    public static func isCadenceAvailable() -> Bool { true }
    public static func isDistanceAvailable() -> Bool { true }
    public static func authorizationStatus() -> CMAuthorizationStatus { .authorized }
    public func startUpdates(from: Date, withHandler: @escaping (CMPedometerData?, Error?) -> Void) { Self.callbacks.append(withHandler) }
    public func stopUpdates() {}
    public func queryPedometerData(from: Date, to: Date, withHandler: @escaping (CMPedometerData?, Error?) -> Void) { withHandler(nil, nil) }
}
