import Foundation
import CoreFoundation
import CoreMotion
import Flutter

struct ProbeError: LocalizedError { var errorDescription: String? { "probe" } }
func drainMainQueue() {
    var reachedBarrier = false
    DispatchQueue.main.async {
        reachedBarrier = true
        CFRunLoopStop(CFRunLoopGetMain())
    }
    let deadline = ProcessInfo.processInfo.systemUptime + 5
    while !reachedBarrier {
        let remaining = deadline - ProcessInfo.processInfo.systemUptime
        precondition(remaining > 0, "main queue barrier timed out")
        CFRunLoopRunInMode(.defaultMode, remaining, false)
    }
}
let plugin = AetronStepSensorPlugin()
var old: [Any] = []
var fresh: [Any] = []
_ = plugin.onListen(withArguments: nil) { if let value = $0 { old.append(value) } }
let oldCallback = CMPedometer.callbacks.last!
oldCallback(CMPedometerData(100), nil) // enqueued before cancellation
_ = plugin.onCancel(withArguments: nil)
_ = plugin.onListen(withArguments: nil) { if let value = $0 { fresh.append(value) } }
let currentCallback = CMPedometer.callbacks.last!
oldCallback(CMPedometerData(101), nil) // produced after replacement
oldCallback(nil, ProbeError())
currentCallback(CMPedometerData(110), nil)
currentCallback(nil, ProbeError())
drainMainQueue()
precondition(old.isEmpty && fresh.count == 2, "stale callback delivered or current callback lost")
let payload = fresh[0] as! [String: Any]
precondition(payload["rawSteps"] as? Int == 110 && payload["timestampMs"] as? Int64 == 1000)
precondition(payload["source"] as? String == "iosCoreMotion")
precondition(payload["distance"] as? Double == 20.0 && payload["nativeCadenceSps"] as? Double == 1.5)
precondition((fresh[1] as? FlutterError)?.code == "ERROR")
var replacement: [Any] = []
currentCallback(CMPedometerData(111), nil)
_ = plugin.onListen(withArguments: nil) { if let value = $0 { replacement.append(value) } }
currentCallback(nil, ProbeError())
CMPedometer.callbacks.last!(CMPedometerData(112), nil)
drainMainQueue()
precondition(fresh.count == 2 && replacement.count == 1 && (replacement[0] as? [String: Any])?["rawSteps"] as? Int == 112)
print("PASS iOS actual plugin: queued old data, late old data/error dropped; fresh data/error and fields retained")
