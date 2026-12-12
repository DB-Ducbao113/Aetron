import UIKit

@available(iOS 26.0, *)
extension GlassControlView {
    var prefersOpaqueSurface: Bool {
        UIAccessibility.isReduceTransparencyEnabled || UIAccessibility.isDarkerSystemColorsEnabled
    }

    var resolvedGlassStyle: UIGlassEffect.Style {
        useClearSurface ? .clear : .regular
    }

    var defaultClearTint: UIColor {
        dark
            ? UIColor(red: 58 / 255, green: 58 / 255, blue: 64 / 255, alpha: 0.34)
            : UIColor.white.withAlphaComponent(0.025)
    }

    static let glassOpacityScale: CGFloat = 0.50

    var defaultGlassTint: UIColor? {
        if useClearSurface {
            return defaultClearTint
        }
        return dark ? UIColor(white: 1.0, alpha: 0.08 * Self.glassOpacityScale) : nil
    }

    var secondaryActionGlassTint: UIColor {
        dark
            ? UIColor(white: 1.0, alpha: 0.09)
            : UIColor(red: 118 / 255.0, green: 118 / 255.0, blue: 128 / 255.0, alpha: 0.09)
    }

    var resolvedActionForegroundColor: UIColor {
        if isProminentAction {
            let fill = isDestructiveAction ? destructiveFill : accent
            return GlassPropertyParser.contrastingForeground(for: fill)
        }
        return isDestructiveAction ? destructiveFill : foreground
    }

    var opaqueSurfaceColor: UIColor {
        dark
            ? UIColor(red: 0x1C / 255.0, green: 0x1C / 255.0, blue: 0x1E / 255.0, alpha: 1.0)
            : .white
    }

    var opaqueBorderColor: UIColor {
        dark
            ? UIColor(red: 0xAE / 255.0, green: 0xAE / 255.0, blue: 0xB2 / 255.0, alpha: 1.0)
            : UIColor(red: 0x3C / 255.0, green: 0x3C / 255.0, blue: 0x43 / 255.0, alpha: 0.72)
    }

    func syncContainerEffect() {
        if prefersOpaqueSurface {
            glassContainer.effect = nil
            return
        }
        if glassContainer.effect == nil {
            let containerEffect = UIGlassContainerEffect()
            containerEffect.spacing = Self.toolbarGroupSpacing
            glassContainer.effect = containerEffect
        }
    }

    func applySurface(
        to target: UIVisualEffectView,
        rim: GlassSpecularRimView,
        tint: UIColor?,
        interactive: Bool,
        emphasizedRim: Bool = false
    ) {
        target.layer.shadowOpacity = 0
        if prefersOpaqueSurface {
            target.effect = nil
            target.backgroundColor = opaqueSurfaceColor
            target.layer.borderWidth = 1.5
            target.layer.borderColor = opaqueBorderColor.cgColor
            target.layer.cornerCurve = .continuous
            target.layer.cornerRadius = target.bounds.height / 2
            target.clipsToBounds = true
            rim.isHidden = true
            return
        }
        let effect = UIGlassEffect(style: resolvedGlassStyle)
        effect.isInteractive = interactive
        effect.tintColor = tint == .clear ? nil : tint
        target.effect = effect
        target.backgroundColor = .clear
        target.layer.borderWidth = 0
        target.layer.borderColor = nil
        target.layer.cornerRadius = 0
        target.clipsToBounds = false
        target.cornerConfiguration = .capsule()
        rim.isHidden = true
    }

    func applySelectionLensAppearance() {
        if prefersOpaqueSurface {
            selectionGlass.effect = nil
            selectionGlass.backgroundColor = dark
                ? UIColor(red: 0x2C / 255.0, green: 0x2C / 255.0, blue: 0x2E / 255.0, alpha: 1.0)
                : UIColor(red: 0xE5 / 255.0, green: 0xF0 / 255.0, blue: 0xFF / 255.0, alpha: 1.0)
            selectionGlass.layer.borderWidth = 1.5
            selectionGlass.layer.borderColor = accent.cgColor
            selectionGlass.layer.cornerCurve = .continuous
            selectionGlass.layer.cornerRadius = selectionGlass.bounds.height / 2
            selectionGlass.clipsToBounds = true
            selectionRim.isHidden = true
            selectionGlass.layer.shadowOpacity = 0
            return
        }
        if isLiftingLens {
            selectionGlass.effect = nil
            selectionGlass.backgroundColor = dark
                ? UIColor.white.withAlphaComponent(0.18)
                : UIColor.white.withAlphaComponent(0.62)
            selectionGlass.layer.borderWidth = 0.75
            selectionGlass.layer.borderColor = UIColor.white
                .withAlphaComponent(dark ? 0.30 : 0.78)
                .cgColor
            selectionGlass.layer.cornerCurve = .continuous
            selectionGlass.layer.cornerRadius = selectionGlass.bounds.height / 2
            selectionGlass.clipsToBounds = true
            selectionRim.isHidden = true
            selectionGlass.layer.shadowOpacity = 0
            return
        }
        let restingBorder = dark
            ? UIColor.white.withAlphaComponent(0.14)
            : UIColor.black.withAlphaComponent(0.06)
        selectionGlass.effect = nil
        selectionGlass.backgroundColor = dark
            ? UIColor.black.withAlphaComponent(0.42)
            : UIColor.black.withAlphaComponent(0.065)
        selectionGlass.layer.borderWidth = UIAccessibility.shouldDifferentiateWithoutColor
            ? 1.25
            : 0.5
        selectionGlass.layer.borderColor = restingBorder.cgColor
        selectionGlass.layer.cornerCurve = .continuous
        selectionGlass.layer.cornerRadius = selectionGlass.bounds.height / 2
        selectionGlass.clipsToBounds = true
        selectionRim.isHidden = true
        selectionGlass.layer.shadowOpacity = 0
    }

    func setLensLifted(_ lifted: Bool, stretchX: CGFloat = 1.0) {
        guard isLiftingLens != lifted || (lifted && stretchX != 1.0) else {
            return
        }
        let changed = isLiftingLens != lifted
        isLiftingLens = lifted
        if changed {
            applySelectionLensAppearance()
        }
        guard allowsMotion else {
            selectionGlass.transform = .identity
            return
        }
        let targetTransform = lifted
            ? CGAffineTransform(scaleX: 1.10 * stretchX, y: 1.07 / sqrt(stretchX))
            : .identity
        UIView.animate(
            withDuration: lifted ? 0.18 : 0.34,
            delay: 0,
            usingSpringWithDamping: lifted ? 0.72 : 0.62,
            initialSpringVelocity: 0.3,
            options: [.beginFromCurrentState, .allowUserInteraction]
        ) { [weak self] in
            self?.selectionGlass.transform = targetTransform
        }
    }

    func applyRecordOrbAppearance() {
        let recordActive = selected == 1
        recordGlass.effect = nil
        recordGlass.layer.shadowOpacity = 0
        recordGlass.clipsToBounds = true
        recordGlass.layer.cornerCurve = .continuous
        recordGlass.layer.cornerRadius = recordOrbSize / 2
        if prefersOpaqueSurface {
            recordGlass.backgroundColor = recordActive ? recordFill : opaqueSurfaceColor
            recordGlass.layer.borderWidth = 1.5
            recordGlass.layer.borderColor = opaqueBorderColor.cgColor
            recordRim.isHidden = true
            return
        }
        recordGlass.layer.borderWidth = 0.75
        if recordActive {
            recordGlass.backgroundColor = recordFill.withAlphaComponent(0.92)
            recordGlass.layer.borderColor = UIColor.white.withAlphaComponent(0.28).cgColor
        } else {
            recordGlass.backgroundColor = UIColor(
                white: 1.0,
                alpha: (dark ? 0.16 : 0.72) * Self.glassOpacityScale
            )
            recordGlass.layer.borderColor = dark
                ? UIColor(white: 1.0, alpha: 0.20).cgColor
                : accent.withAlphaComponent(0.22).cgColor
        }
        recordRim.isHidden = true
    }

    func applyAccessibilityAppearance() {
        syncContainerEffect()
        switch kind {
        case "dock":
            glass.isHidden = false
            applySurface(to: glass, rim: opticalRim, tint: defaultGlassTint, interactive: true)
            applySelectionLensAppearance()
            applyRecordOrbAppearance()
        case "segmented":
            glass.isHidden = false
            applySurface(to: glass, rim: opticalRim, tint: defaultGlassTint, interactive: true)
            applySelectionLensAppearance()
        case "toolbar_group":
            glass.isHidden = buttons.isEmpty
            if !buttons.isEmpty {
                applySurface(to: glass, rim: opticalRim, tint: defaultGlassTint, interactive: true)
            }
            leadingGlass.isHidden = !hasLeadingPill
            leadingButton.isHidden = !hasLeadingPill
            if hasLeadingPill {
                applySurface(
                    to: leadingGlass,
                    rim: leadingRim,
                    tint: defaultGlassTint,
                    interactive: true
                )
            }
        case "action":
            applyActionMaterial()
        default:
            glass.isHidden = false
            let tint = isActiveButton ? accent.withAlphaComponent(0.24) : defaultGlassTint
            applySurface(
                to: glass,
                rim: opticalRim,
                tint: tint,
                interactive: true,
                emphasizedRim: isActiveButton
            )
        }
    }

    private func copyActionContent(
        from source: UIButton.Configuration,
        into target: inout UIButton.Configuration
    ) {
        target.attributedTitle = source.attributedTitle
        target.image = source.image
        target.imagePlacement = source.imagePlacement
        target.imagePadding = source.imagePadding
        target.contentInsets = source.contentInsets
        target.baseForegroundColor = resolvedActionForegroundColor
    }

    private func baseGlassActionConfiguration() -> UIButton.Configuration {
        if useClearSurface {
            return isProminentAction ? .prominentClearGlass() : .clearGlass()
        }
        return isProminentAction ? .prominentGlass() : .glass()
    }

    func applyActionMaterial() {
        guard let button = buttons.first, let config = button.configuration else {
            return
        }
        let fill = isDestructiveAction ? destructiveFill : accent
        if prefersOpaqueSurface {
            glass.isHidden = false
            applySurface(to: glass, rim: opticalRim, tint: nil, interactive: false)
            if isProminentAction {
                glass.backgroundColor = fill
            }
            var plain: UIButton.Configuration = .plain()
            copyActionContent(from: config, into: &plain)
            plain.background.backgroundColor = .clear
            button.configuration = plain
            return
        }
        glass.isHidden = true
        var nativeConfig = baseGlassActionConfiguration()
        nativeConfig.cornerStyle = .capsule
        copyActionContent(from: config, into: &nativeConfig)
        let backgroundTint: UIColor?
        if isProminentAction {
            backgroundTint = fill.withAlphaComponent(0.86)
        } else if useClearSurface {
            backgroundTint = defaultClearTint
        } else {
            backgroundTint = secondaryActionGlassTint
        }
        nativeConfig.baseBackgroundColor = backgroundTint
        button.configuration = nativeConfig
    }
}
