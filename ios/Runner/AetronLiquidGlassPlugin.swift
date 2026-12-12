import Flutter
import UIKit

final class AetronLiquidGlassPlugin: NSObject, FlutterPlugin {
    private static var activeInstance: AetronLiquidGlassPlugin?
    private let channel: FlutterMethodChannel
    private var observerTokens: [NSObjectProtocol] = []

    init(channel: FlutterMethodChannel) {
        self.channel = channel
        super.init()
        registerAccessibilityObservers()
    }

    deinit {
        for token in observerTokens {
            NotificationCenter.default.removeObserver(token)
        }
        observerTokens.removeAll()
        channel.setMethodCallHandler(nil)
    }

    static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "aetron/liquid_glass",
            binaryMessenger: registrar.messenger()
        )
        let instance = AetronLiquidGlassPlugin(channel: channel)
        activeInstance = instance
        channel.setMethodCallHandler { call, result in
            switch call.method {
            case "isAvailable":
                if #available(iOS 26.0, *) {
                    result(true)
                } else {
                    result(false)
                }
            case "getAccessibilityState":
                result(Self.accessibilityPayload())
            case "renderSymbol":
                if let data = NativeSymbolRenderer.pngData(from: call.arguments) {
                    result(FlutterStandardTypedData(bytes: data))
                } else {
                    result(nil)
                }
            default:
                result(FlutterMethodNotImplemented)
            }
        }
        registrar.register(
            GlassControlFactory(messenger: registrar.messenger()),
            withId: "aetron/liquid_glass/control"
        )
        DispatchQueue.main.async { [weak instance] in
            instance?.pushAccessibilityState()
        }
    }

    private static func accessibilityPayload() -> [String: Bool] {
        [
            "reduceTransparency": UIAccessibility.isReduceTransparencyEnabled,
            "darkerSystemColors": UIAccessibility.isDarkerSystemColorsEnabled,
            "reduceMotion": UIAccessibility.isReduceMotionEnabled,
            "differentiateWithoutColor": UIAccessibility.shouldDifferentiateWithoutColor,
            "onOffSwitchLabels": UIAccessibility.isOnOffSwitchLabelsEnabled,
            "buttonShapesEnabled": UIAccessibility.buttonShapesEnabled,
            "boldText": UIAccessibility.isBoldTextEnabled,
        ]
    }

    private func registerAccessibilityObservers() {
        let names: [Notification.Name] = [
            UIAccessibility.reduceTransparencyStatusDidChangeNotification,
            UIAccessibility.darkerSystemColorsStatusDidChangeNotification,
            UIAccessibility.reduceMotionStatusDidChangeNotification,
            UIAccessibility.differentiateWithoutColorDidChangeNotification,
            UIAccessibility.onOffSwitchLabelsDidChangeNotification,
            UIAccessibility.buttonShapesEnabledStatusDidChangeNotification,
            UIAccessibility.boldTextStatusDidChangeNotification,
        ]
        for name in names {
            let token = NotificationCenter.default.addObserver(
                forName: name,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.pushAccessibilityState()
            }
            observerTokens.append(token)
        }
    }

    private func pushAccessibilityState() {
        channel.invokeMethod("accessibilityChanged", arguments: Self.accessibilityPayload())
    }
}
