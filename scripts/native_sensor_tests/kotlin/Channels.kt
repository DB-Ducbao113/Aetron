package io.flutter.plugin.common
interface BinaryMessenger
class MethodCall(val method: String)
class MethodChannel(messenger: BinaryMessenger, name: String) {
    interface Result { fun success(value: Any?); fun notImplemented() }
    interface MethodCallHandler { fun onMethodCall(call: MethodCall, result: Result) }
    fun setMethodCallHandler(handler: MethodCallHandler?) {}
}
class EventChannel(messenger: BinaryMessenger, name: String) {
    interface EventSink { fun success(value: Any?) }
    interface StreamHandler { fun onListen(arguments: Any?, events: EventSink?); fun onCancel(arguments: Any?) }
    fun setStreamHandler(handler: StreamHandler?) {}
}
