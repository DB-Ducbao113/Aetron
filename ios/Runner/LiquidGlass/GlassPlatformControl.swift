import Flutter
import UIKit

final class GlassControlFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger

    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        FlutterStandardMessageCodec.sharedInstance()
    }

    func create(
        withFrame frame: CGRect,
        viewIdentifier viewId: Int64,
        arguments args: Any?
    ) -> FlutterPlatformView {
        GlassPlatformControl(
            frame: frame,
            id: viewId,
            arguments: args as? [String: Any] ?? [:],
            messenger: messenger
        )
    }
}

final class GlassPlatformControl: NSObject, FlutterPlatformView {
    private let root: UIView
    private let channel: FlutterMethodChannel
    private let applyUpdate: ([String: Any]) -> Void

    init(frame: CGRect, id: Int64, arguments: [String: Any], messenger: FlutterBinaryMessenger) {
        let channel = FlutterMethodChannel(
            name: "aetron/liquid_glass/\(id)",
            binaryMessenger: messenger
        )
        self.channel = channel
        if #available(iOS 26.0, *) {
            if (arguments["kind"] as? String) == "panel" {
                let panel = GlassPanelView(frame: frame, properties: arguments)
                root = panel
                applyUpdate = { [weak panel] in panel?.update($0) }
            } else {
                let control = GlassControlView(frame: frame, properties: arguments)
                control.onTap = { [weak channel] in channel?.invokeMethod("tap", arguments: $0) }
                root = control
                applyUpdate = { [weak control] in control?.update($0) }
            }
        } else {
            root = UIView(frame: frame)
            applyUpdate = { _ in }
        }
        super.init()
        channel.setMethodCallHandler { [weak self] call, result in
            guard call.method == "update" else {
                result(FlutterMethodNotImplemented)
                return
            }
            if let properties = call.arguments as? [String: Any] {
                self?.applyUpdate(properties)
            }
            result(nil)
        }
    }

    func view() -> UIView {
        root
    }

    deinit {
        if #available(iOS 26.0, *), let control = root as? GlassControlView {
            control.onTap = nil
        }
        channel.setMethodCallHandler(nil)
    }
}

@available(iOS 26.0, *)
final class GlassPanelView: UIView {
    private static let defaultCornerRadius: CGFloat = 28.0
    private static let minTintAlpha: CGFloat = 0.004
    private static let darkOpaqueFill = UIColor(red: 0x1C / 255.0, green: 0x1C / 255.0, blue: 0x1E / 255.0, alpha: 1.0)
    private static let darkOpaqueBorder = UIColor(red: 0xAE / 255.0, green: 0xAE / 255.0, blue: 0xB2 / 255.0, alpha: 1.0)
    private static let lightOpaqueBorder = UIColor(red: 60.0 / 255.0, green: 60.0 / 255.0, blue: 67.0 / 255.0, alpha: 0.72)
    private static let topCorners: CACornerMask = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
    private static let allCorners: CACornerMask = [
        .layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner,
    ]
    private static let clearedCorners = UICornerConfiguration.corners(
        topLeftRadius: nil,
        topRightRadius: nil,
        bottomLeftRadius: nil,
        bottomRightRadius: nil
    )

    private let glassView = UIVisualEffectView()
    private var observerTokens: [NSObjectProtocol] = []
    private var lastProperties: [String: Any]?
    private var dark = false
    private var cornerRadius: CGFloat = GlassPanelView.defaultCornerRadius
    private var flushBottom = false
    private var capsule = false
    private var resolvedTint: UIColor?

    init(frame: CGRect, properties: [String: Any]) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        backgroundColor = .clear
        isOpaque = false
        clipsToBounds = false
        glassView.isUserInteractionEnabled = false
        glassView.isAccessibilityElement = false
        glassView.backgroundColor = .clear
        addSubview(glassView)
        registerAccessibilityObservers()
        update(properties)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        observerTokens.forEach(NotificationCenter.default.removeObserver)
        observerTokens.removeAll()
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        false
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        glassView.frame = bounds
        if glassView.effect == nil {
            glassView.layer.cornerRadius = capsule ? bounds.height / 2 : cornerRadius
        }
    }

    func update(_ properties: [String: Any]) {
        if let last = lastProperties, NSDictionary(dictionary: last).isEqual(to: properties) {
            return
        }
        lastProperties = properties
        dark = properties["dark"] as? Bool ?? false
        overrideUserInterfaceStyle = dark ? .dark : .light
        cornerRadius = Self.resolveCornerRadius(properties["cornerRadius"])
        flushBottom = properties["flushBottom"] as? Bool ?? false
        capsule = properties["capsule"] as? Bool ?? false
        resolvedTint = Self.resolveTint(properties["tint"])
        applyAppearance()
        setNeedsLayout()
    }

    private func registerAccessibilityObservers() {
        let names: [Notification.Name] = [
            UIAccessibility.reduceTransparencyStatusDidChangeNotification,
            UIAccessibility.darkerSystemColorsStatusDidChangeNotification,
        ]
        observerTokens = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.applyAppearance()
                self?.setNeedsLayout()
            }
        }
    }

    private func applyAppearance() {
        let prefersOpaque = UIAccessibility.isReduceTransparencyEnabled
            || UIAccessibility.isDarkerSystemColorsEnabled
        if prefersOpaque {
            let border = dark ? Self.darkOpaqueBorder : Self.lightOpaqueBorder
            glassView.effect = nil
            glassView.cornerConfiguration = Self.clearedCorners
            glassView.backgroundColor = dark ? Self.darkOpaqueFill : .white
            glassView.layer.borderWidth = 1.5
            glassView.layer.borderColor = border.cgColor
            glassView.layer.cornerCurve = .continuous
            glassView.layer.cornerRadius = capsule ? bounds.height / 2 : cornerRadius
            glassView.layer.maskedCorners = flushBottom ? Self.topCorners : Self.allCorners
            glassView.clipsToBounds = true
            return
        }
        let effect = UIGlassEffect(style: .regular)
        effect.isInteractive = false
        effect.tintColor = resolvedTint
        glassView.effect = effect
        glassView.backgroundColor = .clear
        glassView.layer.borderWidth = 0
        glassView.layer.borderColor = nil
        glassView.layer.cornerRadius = 0
        glassView.clipsToBounds = false
        glassView.cornerConfiguration = resolvedCornerConfiguration()
    }

    private func resolvedCornerConfiguration() -> UICornerConfiguration {
        if capsule {
            return .capsule()
        }
        let radius = Double(cornerRadius)
        if flushBottom {
            return .uniformEdges(topRadius: .fixed(radius), bottomRadius: .fixed(0.0))
        }
        return .uniformCorners(radius: .fixed(radius))
    }

    private static func resolveCornerRadius(_ value: Any?) -> CGFloat {
        guard let number = value as? NSNumber else {
            return defaultCornerRadius
        }
        let parsed = CGFloat(number.doubleValue)
        return parsed.isFinite ? max(0, parsed) : defaultCornerRadius
    }

    private static func resolveTint(_ value: Any?) -> UIColor? {
        guard value is NSNumber else {
            return nil
        }
        let candidate = GlassPropertyParser.color(value, fallback: .clear)
        return candidate.cgColor.alpha > minTintAlpha ? candidate : nil
    }
}
