import UIKit
import os

struct DockTabSlotViews {
    let iconView: UIImageView
    let titleLabel: UILabel
    let bottomConstraint: NSLayoutConstraint
}

@available(iOS 26.0, *)
final class GlassControlView: UIView {
    static let defaultDestructiveFill = UIColor(
        red: 0xB9 / 255.0,
        green: 0x1C / 255.0,
        blue: 0x1C / 255.0,
        alpha: 1.0
    )
    static let dockSlotIndices = [0, 2, 1, 3, 4]
    static let toolbarGroupSpacing: CGFloat = 8.0
    static let toolbarPillHeight: CGFloat = 40.0

    var onTap: ((Int) -> Void)?
    let kind: String
    let glassContainer = UIVisualEffectView()
    let glass = UIVisualEffectView()
    let opticalRim = GlassSpecularRimView()
    let stack = UIStackView()
    let selectionGlass = UIVisualEffectView()
    let selectionRim = GlassSpecularRimView()

    let recordGlass = UIVisualEffectView()
    let recordRim = GlassSpecularRimView()
    let recordButton = ExpandedHitAreaButton(type: .system)
    let recordIconView = UIImageView()
    let recordCaption = UILabel()
    var recordOrbSize: CGFloat = 33.0
    var recordBottomConstraint: NSLayoutConstraint?

    let leadingGlass = UIVisualEffectView()
    let leadingRim = GlassSpecularRimView()
    let leadingButton = ExpandedHitAreaButton(type: .system)
    let leadingIconView = UIImageView()
    let leadingTitleLabel = UILabel()
    var hasLeadingPill = false
    var leadingPillWidth: CGFloat = 0

    var dockTabViews: [Int: DockTabSlotViews] = [:]
    var previewIndex: Int?
    var isLiftingLens = false
    var selectionAnimator: UIViewPropertyAnimator?
    var minimizeAnimator: UIViewPropertyAnimator?
    var selectionBounds = CGRect.zero
    var buttons: [UIButton] = []
    private var observerTokens: [NSObjectProtocol] = []

    var selected = 0
    var minimized = false
    var accent = UIColor(red: 0, green: 0x66 / 255, blue: 0xCC / 255, alpha: 1)
    var recordFill = UIColor.systemBlue
    var destructiveFill = GlassControlView.defaultDestructiveFill
    var foreground = UIColor.label
    var leadingTint = UIColor.label
    var dark = false
    var reducedMotion = false
    var useClearSurface = false
    var isProminentAction = false
    var isDestructiveAction = false {
        didSet {
            if oldValue != isDestructiveAction {
                impactHaptic = nil
            }
        }
    }
    var isActiveButton = false
    var requestedVisualSize: CGFloat?
    var actionVerticalInset: CGFloat = 0
    var actionHorizontalInset: CGFloat = 0
    var lastProperties: [String: Any]?
    var lastDragX: CGFloat = 0
    var selectionHaptic: UISelectionFeedbackGenerator?
    var impactHaptic: UIImpactFeedbackGenerator?
    var rigidHaptic: UIImpactFeedbackGenerator?
    var lightTapHaptic: UIImpactFeedbackGenerator?
    var pressDownTimestamp: CFTimeInterval = 0
    var pressReleaseWorkItem: DispatchWorkItem?

    init(frame: CGRect, properties: [String: Any]) {
        kind = properties["kind"] as? String ?? "button"
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        clipsToBounds = false

        setupHierarchy(properties: properties)
        if kind == "dock" {
            stack.accessibilityTraits = .tabBar
        }
        registerAccessibilityObservers()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (self: Self, _) in
            if let props = self.lastProperties {
                self.lastProperties = nil
                self.update(props)
            }
        }
        update(properties)

        let kindLabel = kind
        let rt = UIAccessibility.isReduceTransparencyEnabled
        let ic = UIAccessibility.isDarkerSystemColorsEnabled
        let rm = UIAccessibility.isReduceMotionEnabled
        liquidGlassLogger.notice(
            "[LiquidGlass] native \(kindLabel, privacy: .public) created; reduceTransparency=\(rt) increaseContrast=\(ic) reduceMotion=\(rm)"
        )
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        pressReleaseWorkItem?.cancel()
        pressReleaseWorkItem = nil
        for token in observerTokens {
            NotificationCenter.default.removeObserver(token)
        }
        observerTokens.removeAll()
        selectionAnimator?.stopAnimation(true)
        minimizeAnimator?.stopAnimation(true)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            selectionAnimator?.stopAnimation(true)
            selectionAnimator = nil
            minimizeAnimator?.stopAnimation(true)
            minimizeAnimator = nil
            selectionHaptic = nil
            impactHaptic = nil
        }
    }

    private func registerAccessibilityObservers() {
        let names: [Notification.Name] = [
            UIAccessibility.reduceTransparencyStatusDidChangeNotification,
            UIAccessibility.darkerSystemColorsStatusDidChangeNotification,
            UIAccessibility.reduceMotionStatusDidChangeNotification,
            UIAccessibility.differentiateWithoutColorDidChangeNotification,
        ]
        for name in names {
            let token = NotificationCenter.default.addObserver(
                forName: name,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self else {
                    return
                }
                if notification.name == UIAccessibility.differentiateWithoutColorDidChangeNotification,
                   let props = self.lastProperties {
                    self.lastProperties = nil
                    self.update(props)
                    return
                }
                self.applyAccessibilityAppearance()
                self.setNeedsLayout()
            }
            observerTokens.append(token)
        }
    }

    func update(_ properties: [String: Any]) {
        if let last = lastProperties, NSDictionary(dictionary: last).isEqual(to: properties) {
            return
        }
        let previous = selected
        let previousMinimized = minimized
        let previousVerticalInset = actionVerticalInset
        let previousHorizontalInset = actionHorizontalInset
        lastProperties = properties
        dark = properties["dark"] as? Bool ?? false
        overrideUserInterfaceStyle = dark ? .dark : .light
        accent = GlassPropertyParser.color(properties["accent"], fallback: accent)
        recordFill = GlassPropertyParser.color(properties["recordFill"], fallback: accent)
        destructiveFill = GlassPropertyParser.color(
            properties["destructiveFill"],
            fallback: Self.defaultDestructiveFill
        )
        foreground = GlassPropertyParser.color(properties["foreground"], fallback: .label)
        reducedMotion = properties["reduceMotion"] as? Bool ?? false
        useClearSurface = (properties["surfaceStyle"] as? String) == "clear"
        selected = properties["selected"] as? Int ?? 0
        minimized = (properties["minimized"] as? Bool ?? false) && selected != 1
        requestedVisualSize = (properties["visualSize"] as? NSNumber).map { CGFloat($0.doubleValue) }
        actionVerticalInset = max(0, (properties["verticalInset"] as? NSNumber).map { CGFloat($0.doubleValue) } ?? 0)
        actionHorizontalInset = max(0, (properties["horizontalInset"] as? NSNumber).map { CGFloat($0.doubleValue) } ?? 0)

        switch kind {
        case "dock":
            updateDock(
                properties,
                previousSelected: previous,
                previousMinimized: previousMinimized
            )
        case "segmented":
            updateSegmented(properties, previousSelected: previous)
        case "toolbar_group":
            updateToolbarGroup(properties)
        case "action":
            updateAction(properties)
        default:
            updateIconButton(properties)
        }
        if previousVerticalInset != actionVerticalInset || previousHorizontalInset != actionHorizontalInset {
            setNeedsLayout()
        }
    }

    var allowsMotion: Bool {
        !reducedMotion && !UIAccessibility.isReduceMotionEnabled
    }

    func scaledFont(
        base: CGFloat,
        maxSize: CGFloat,
        weight: UIFont.Weight,
        style: UIFont.TextStyle
    ) -> UIFont {
        let baseFont = UIFont.systemFont(ofSize: base, weight: weight)
        return UIFontMetrics(forTextStyle: style).scaledFont(
            for: baseFont,
            maximumPointSize: maxSize
        )
    }

    func scaledDockFont(active: Bool) -> UIFont {
        let base: CGFloat = (bounds.width > 0 && bounds.width < 345) ? 9.5 : 10.0
        return scaledFont(
            base: base,
            maxSize: 12.5,
            weight: active ? .semibold : .medium,
            style: .caption2
        )
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        performControlLayout()
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        if kind == "dock" && minimized {
            return glass.frame.insetBy(dx: -4, dy: -4).contains(point)
        }
        if kind == "segmented" {
            return expandedHitRect(for: glass.frame).contains(point)
        }
        if kind == "toolbar_group" {
            return isPointInsideToolbarGroup(point)
        }
        return super.point(inside: point, with: event)
    }

    private func isPointInsideToolbarGroup(_ point: CGPoint) -> Bool {
        if !glass.isHidden && expandedHitRect(for: glass.frame).contains(point) {
            return true
        }
        if !leadingGlass.isHidden && expandedHitRect(for: leadingGlass.frame).contains(point) {
            return true
        }
        return false
    }

    func safeInset(_ rect: CGRect, dx: CGFloat, dy: CGFloat) -> CGRect {
        guard !rect.isNull, rect.origin.x.isFinite, rect.origin.y.isFinite else {
            return .zero
        }
        let clampedX = min(dx, max(0, rect.width / 2.0))
        let clampedY = min(dy, max(0, rect.height / 2.0))
        let inset = rect.insetBy(dx: clampedX, dy: clampedY)
        return inset.isNull ? .zero : inset
    }

    func safePositiveInset(_ rect: CGRect, dx: CGFloat, dy: CGFloat) -> CGRect? {
        let inset = rect.insetBy(dx: dx, dy: dy)
        guard !inset.isNull,
              inset.origin.x.isFinite,
              inset.origin.y.isFinite,
              inset.width > 0,
              inset.height > 0 else {
            return nil
        }
        return inset
    }

    private func expandedHitRect(for rect: CGRect) -> CGRect {
        let dx = max(0, (44.0 - rect.width) / 2.0)
        let dy = max(0, (44.0 - rect.height) / 2.0)
        return rect.insetBy(dx: -dx, dy: -dy)
    }
}
