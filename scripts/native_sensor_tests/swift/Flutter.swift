import Foundation
public typealias FlutterEventSink = (Any?) -> Void
public typealias FlutterResult = (Any?) -> Void
public protocol FlutterPlugin {}
public protocol FlutterStreamHandler {}
public protocol FlutterPluginRegistrar {
    func messenger() -> Any
    func addMethodCallDelegate(_ delegate: FlutterPlugin, channel: FlutterMethodChannel)
}
public class FlutterMethodChannel {
    public init(name: String, binaryMessenger: Any) {}
}
public class FlutterEventChannel {
    public init(name: String, binaryMessenger: Any) {}
    public func setStreamHandler(_ handler: FlutterStreamHandler) {}
}
public class FlutterMethodCall {
    public let method: String
    public let arguments: Any?
    public init(_ method: String, _ arguments: Any? = nil) { self.method = method; self.arguments = arguments }
}
public class FlutterError: Error {
    public let code: String
    public init(code: String, message: String?, details: Any?) { self.code = code }
}
public let FlutterMethodNotImplemented: Any = "not implemented"
