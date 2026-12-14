import UIKit
import os

let liquidGlassLogger = Logger(subsystem: "com.aetron.app", category: "LiquidGlass")

enum GlassSymbolFactory {
    static let inactiveDockSymbols = [
        "house",
        "clock.arrow.circlepath",
        "plus",
        "aetron.analytics",
        "person.crop.circle",
    ]

    static let activeDockSymbols = [
        "house.fill",
        "clock.arrow.circlepath",
        "plus",
        "aetron.analytics.active",
        "person.crop.circle.fill",
    ]

    static func image(
        named name: String,
        pointSize: CGFloat,
        maxPointSize: CGFloat? = nil,
        weight: UIImage.SymbolWeight = .regular,
        textStyle: UIFont.TextStyle = .body
    ) -> UIImage? {
        let metrics = UIFontMetrics(forTextStyle: textStyle)
        let scaled = metrics.scaledValue(for: pointSize)
        let resolvedSize = maxPointSize.map { min(scaled, $0) } ?? scaled
        if name == "aetron.analytics" || name == "aetron.analytics.active" {
            let size = CGSize(width: resolvedSize, height: resolvedSize)
            let renderer = UIGraphicsImageRenderer(size: size)
            let image = renderer.image { context in
                let canvas = context.cgContext
                canvas.setStrokeColor(UIColor.black.cgColor)
                canvas.setLineCap(.round)
                canvas.setLineWidth(resolvedSize * (name == "aetron.analytics.active" ? 1.9 : 1.65) / 21.0)
                let tops: [CGFloat] = [0.42, 0.14, 0.48, 0.27]
                for (index, top) in tops.enumerated() {
                    let x = resolvedSize * (0.2 + 0.2 * CGFloat(index))
                    canvas.move(to: CGPoint(x: x, y: resolvedSize * top))
                    canvas.addLine(to: CGPoint(x: x, y: resolvedSize * 0.82))
                }
                canvas.strokePath()
            }
            return image.withRenderingMode(.alwaysTemplate)
        }
        let config = UIImage.SymbolConfiguration(pointSize: resolvedSize, weight: weight)
        return UIImage(systemName: name, withConfiguration: config)
    }
}

enum GlassPropertyParser {
    private static let darkInk = UIColor(
        red: 0x04 / 255.0,
        green: 0x11 / 255.0,
        blue: 0x20 / 255.0,
        alpha: 1.0
    )

    static func contrastingForeground(for background: UIColor) -> UIColor {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        guard background.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else {
            return .white
        }
        let luminance = 0.2126 * linearizeChannel(red)
            + 0.7152 * linearizeChannel(green)
            + 0.0722 * linearizeChannel(blue)
        return luminance > 0.42 ? darkInk : .white
    }

    private static func linearizeChannel(_ channel: CGFloat) -> CGFloat {
        let clamped = max(0.0, min(1.0, channel))
        if clamped <= 0.04045 {
            return clamped / 12.92
        }
        return pow((clamped + 0.055) / 1.055, 2.4)
    }

    static func stringList(
        in properties: [String: Any],
        listKey: String,
        joinedKey: String,
        fallback: [String]
    ) -> [String] {
        if let list = properties[listKey] as? [String] {
            return list
        }
        if let joined = properties[joinedKey] as? String {
            return joined.isEmpty ? [] : joined.components(separatedBy: "|")
        }
        return fallback
    }

    static func color(_ value: Any?, fallback: UIColor) -> UIColor {
        guard let number = value as? NSNumber else {
            return fallback
        }
        let raw = number.uint32Value
        return UIColor(
            red: CGFloat((raw >> 16) & 255) / 255.0,
            green: CGFloat((raw >> 8) & 255) / 255.0,
            blue: CGFloat(raw & 255) / 255.0,
            alpha: CGFloat((raw >> 24) & 255) / 255.0
        )
    }
}

final class GlassSpecularRimView: UIView {
    private let sheenGradient = CAGradientLayer()
    private let sheenMask = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        backgroundColor = .clear
        isOpaque = false

        sheenGradient.startPoint = CGPoint(x: 0.0, y: 0.0)
        sheenGradient.endPoint = CGPoint(x: 1.0, y: 1.0)
        sheenGradient.locations = [0.0, 0.34, 0.68, 1.0]
        sheenMask.fillColor = UIColor.clear.cgColor
        sheenMask.strokeColor = UIColor.white.cgColor
        sheenGradient.mask = sheenMask
        layer.addSublayer(sheenGradient)
        configure(dark: false, emphasized: false)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(dark: Bool, emphasized: Bool = false) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if dark {
            let boost: CGFloat = emphasized ? 0.08 : 0.0
            sheenGradient.colors = [
                UIColor.white.withAlphaComponent(0.19 + boost).cgColor,
                UIColor.white.withAlphaComponent(0.04).cgColor,
                UIColor.clear.cgColor,
                UIColor.white.withAlphaComponent(0.11 + boost * 0.5).cgColor,
            ]
        } else {
            let boost: CGFloat = emphasized ? 0.06 : 0.0
            sheenGradient.colors = [
                UIColor.white.withAlphaComponent(min(1.0, 0.39 + boost)).cgColor,
                UIColor.white.withAlphaComponent(0.09).cgColor,
                UIColor.clear.cgColor,
                UIColor.white.withAlphaComponent(0.26).cgColor,
            ]
        }
        sheenMask.lineWidth = emphasized ? 0.85 : 0.65
        CATransaction.commit()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 2, bounds.height > 2 else {
            return
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        sheenGradient.frame = bounds
        let strokeRect = bounds.insetBy(dx: 0.5, dy: 0.5)
        sheenMask.path = UIBezierPath(
            roundedRect: strokeRect,
            cornerRadius: strokeRect.height / 2
        ).cgPath
        CATransaction.commit()
    }
}

final class ExpandedHitAreaButton: UIButton {
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        guard isHidden == false, isUserInteractionEnabled, alpha > 0.01, bounds.isEmpty == false else {
            return false
        }
        let horizontal = max(0, (44 - bounds.width) / 2)
        let vertical = max(0, (44 - bounds.height) / 2)
        return bounds.insetBy(dx: -horizontal, dy: -vertical).contains(point)
    }
}

enum NativeSymbolRenderer {
    private static let orderedWeights: [UIImage.SymbolWeight] = [
        .ultraLight,
        .thin,
        .light,
        .regular,
        .medium,
        .semibold,
        .bold,
        .heavy,
        .black,
    ]

    private static let cache: NSCache<NSString, NSData> = {
        let store = NSCache<NSString, NSData>()
        store.countLimit = 256
        store.totalCostLimit = 4 * 1024 * 1024
        return store
    }()

    static func pngData(from arguments: Any?) -> Data? {
        assert(Thread.isMainThread)
        guard let payload = arguments as? [String: Any],
              let rawSymbol = payload["symbol"] as? String
        else {
            return nil
        }
        let symbol = rawSymbol.trimmingCharacters(in: .whitespacesAndNewlines)
        guard symbol.isEmpty == false,
              symbol.count <= 96,
              let sizeNumber = payload["size"] as? NSNumber
        else {
            return nil
        }
        let rawSize = CGFloat(sizeNumber.doubleValue)
        guard rawSize.isFinite else {
            return nil
        }
        let size = max(8.0, min(128.0, rawSize))
        let rawWeight = (payload["weight"] as? NSNumber)?.intValue ?? 400
        let weight = max(100, min(900, rawWeight))
        let rawScale = (payload["scale"] as? NSNumber).map { CGFloat($0.doubleValue) } ?? 3.0
        let clampedScale = rawScale.isFinite ? max(1.0, min(4.0, rawScale)) : 3.0
        let boldEnabled = (payload["bold"] as? NSNumber)?.boolValue ?? UIAccessibility.isBoldTextEnabled
        let key = "\(symbol)|\(size)|\(weight)|\(clampedScale)|\(boldEnabled ? 1 : 0)" as NSString
        if let cached = cache.object(forKey: key) {
            return cached as Data
        }
        let resolvedWeight = symbolWeight(for: weight, boldEnabled: boldEnabled)
        let config = UIImage.SymbolConfiguration(
            pointSize: size,
            weight: resolvedWeight,
            scale: .medium
        )
        let ltrTraits = UITraitCollection(layoutDirection: .leftToRight)
        guard let baseImage = UIImage(systemName: symbol, compatibleWith: ltrTraits),
              let image = baseImage.applyingSymbolConfiguration(config),
              image.size.width.isFinite,
              image.size.height.isFinite,
              image.size.width > 0,
              image.size.height > 0
        else {
            return nil
        }
        let canvasSize = CGSize(
            width: ceil(image.size.width) + 2.0,
            height: ceil(image.size.height) + 2.0
        )
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        format.scale = clampedScale
        let tinted = image.withTintColor(.white, renderingMode: .alwaysOriginal)
        let rendered = UIGraphicsImageRenderer(size: canvasSize, format: format).image { _ in
            let origin = CGPoint(
                x: (canvasSize.width - image.size.width) / 2.0,
                y: (canvasSize.height - image.size.height) / 2.0
            )
            tinted.draw(at: origin)
        }
        guard let data = rendered.pngData() else {
            return nil
        }
        cache.setObject(data as NSData, forKey: key, cost: data.count)
        return data
    }

    private static func symbolWeight(for numeric: Int, boldEnabled: Bool) -> UIImage.SymbolWeight {
        let baseIndex = max(0, min(orderedWeights.count - 1, (numeric + 49) / 100 - 1))
        let adjusted = boldEnabled ? min(baseIndex + 1, orderedWeights.count - 1) : baseIndex
        return orderedWeights[adjusted]
    }
}
