import UIKit

@available(iOS 26.0, *)
extension GlassControlView {
    private func updateDockTabButton(
        position: Int,
        button: UIButton,
        labels: [String],
        inactiveTint: UIColor
    ) {
        let active = button.tag == selected
        let symbols = active
            ? GlassSymbolFactory.activeDockSymbols
            : GlassSymbolFactory.inactiveDockSymbols
        guard symbols.indices.contains(position) else {
            return
        }
        let label = position < labels.count ? labels[position] : ""
        let activeWeight: UIImage.SymbolWeight = position == 1 ? .bold : .semibold
        let iconImage = GlassSymbolFactory.image(
            named: symbols[position],
            pointSize: 18.0,
            maxPointSize: 21.0,
            weight: active ? activeWeight : .regular,
            textStyle: .caption2
        )
        let tint = active ? accent : inactiveTint
        if let views = dockTabViews[button.tag] {
            views.iconView.image = iconImage
            views.iconView.tintColor = tint
            var attributes: [NSAttributedString.Key: Any] = [
                .font: scaledDockFont(active: active),
                .foregroundColor: tint,
            ]
            if UIAccessibility.shouldDifferentiateWithoutColor && active {
                attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
            }
            views.titleLabel.attributedText = NSAttributedString(string: label, attributes: attributes)
        }
        button.accessibilityLabel = label
        button.accessibilityValue = labels.isEmpty ? nil : "\(position + 1) / \(labels.count)"
        button.largeContentTitle = label
        button.largeContentImage = iconImage
        button.isSelected = false
        button.accessibilityTraits = active ? [.button, .selected] : [.button]
    }

    private func updateRecordSlot(labels: [String], inactiveTint: UIColor) {
        let recordActive = selected == 1
        let recordLabel = labels.count > 2 ? labels[2] : "Record"
        let plusImage = GlassSymbolFactory.image(
            named: "plus",
            pointSize: 16.0,
            maxPointSize: 19.0,
            weight: .semibold,
            textStyle: .caption1
        )
        recordIconView.image = plusImage
        recordIconView.tintColor = recordActive
            ? GlassPropertyParser.contrastingForeground(for: recordFill)
            : recordFill
        recordButton.configuration = nil
        recordButton.accessibilityLabel = recordLabel
        recordButton.accessibilityValue = labels.isEmpty ? nil : "3 / \(labels.count)"
        recordButton.largeContentTitle = recordLabel
        recordButton.largeContentImage = plusImage
        recordButton.isSelected = false
        recordButton.accessibilityTraits = recordActive ? [.button, .selected] : [.button]
        recordCaption.text = recordLabel
        recordCaption.textColor = recordActive ? accent : inactiveTint
        recordCaption.font = scaledDockFont(active: recordActive)
    }

    private func syncSelectionAfterUpdate(previousSelected: Int) {
        if previousSelected != selected {
            moveSelection(animated: true)
        } else if selectionBounds != .zero && previewIndex == nil {
            moveSelection(animated: false)
        }
        setNeedsLayout()
    }

    private func stringList(
        _ properties: [String: Any],
        listKey: String,
        joinedKey: String,
        fallback: [String] = []
    ) -> [String] {
        GlassPropertyParser.stringList(
            in: properties,
            listKey: listKey,
            joinedKey: joinedKey,
            fallback: fallback
        )
    }

    func updateDock(
        _ properties: [String: Any],
        previousSelected: Int,
        previousMinimized: Bool
    ) {
        let fallback = ["Home", "History", "Record", "Analytics", "Profile"]
        let labels = stringList(properties, listKey: "labelList", joinedKey: "labels", fallback: fallback)
        let inactiveTint = foreground.withAlphaComponent(dark ? 0.80 : 0.72)
        for (position, button) in buttons.enumerated() where button.tag != 1 {
            updateDockTabButton(
                position: position,
                button: button,
                labels: labels,
                inactiveTint: inactiveTint
            )
        }
        updateRecordSlot(labels: labels, inactiveTint: inactiveTint)
        applyAccessibilityAppearance()
        if previousMinimized != minimized {
            animateDockMinimizeChange()
            return
        }
        syncSelectionAfterUpdate(previousSelected: previousSelected)
    }

    private func updateToolbarLeadingPill(_ properties: [String: Any]) {
        let leadingText = (properties["leadingText"] as? String ?? "").trimmingCharacters(in: .whitespaces)
        let leadingSymbol = properties["leadingSymbol"] as? String ?? "flame.fill"
        let leadingLabel = properties["leadingLabel"] as? String ?? leadingText
        let leadingEnabled = properties["leadingEnabled"] as? Bool ?? true
        leadingTint = GlassPropertyParser.color(properties["leadingTint"], fallback: foreground)
        hasLeadingPill = !leadingText.isEmpty
        guard hasLeadingPill else {
            return
        }
        leadingIconView.image = GlassSymbolFactory.image(
            named: leadingSymbol,
            pointSize: 13.0,
            maxPointSize: 16.0,
            weight: .semibold,
            textStyle: .caption1
        )
        leadingIconView.tintColor = leadingTint
        let baseFont = UIFont.monospacedDigitSystemFont(ofSize: 13.0, weight: .semibold)
        let scaled = UIFontMetrics(forTextStyle: .caption1).scaledFont(for: baseFont, maximumPointSize: 16.0)
        leadingTitleLabel.font = scaled
        leadingTitleLabel.text = leadingText
        leadingTitleLabel.textColor = leadingTint
        let textWidth = ceil((leadingText as NSString).size(withAttributes: [.font: scaled]).width)
        leadingPillWidth = max(56.0, textWidth + 42.0)
        leadingButton.isEnabled = leadingEnabled
        leadingButton.accessibilityLabel = leadingLabel
        leadingButton.accessibilityTraits = leadingEnabled ? [.button] : [.button, .notEnabled]
        leadingGlass.alpha = leadingEnabled ? 1.0 : 0.48
    }

    private func updateToolbarTrailingButton(
        _ button: UIButton,
        symbol: String,
        label: String,
        enabled: Bool
    ) {
        var config: UIButton.Configuration = .plain()
        config.cornerStyle = .capsule
        config.contentInsets = .zero
        config.image = GlassSymbolFactory.image(
            named: symbol,
            pointSize: 17.0,
            maxPointSize: 20.0,
            weight: .medium,
            textStyle: .body
        )
        config.baseForegroundColor = foreground.withAlphaComponent(enabled ? 0.92 : 0.42)
        button.configuration = config
        button.isEnabled = enabled
        button.accessibilityLabel = label
        button.accessibilityTraits = enabled ? [.button] : [.button, .notEnabled]
    }

    func updateToolbarGroup(_ properties: [String: Any]) {
        updateToolbarLeadingPill(properties)
        let symbols = stringList(properties, listKey: "trailingSymbols", joinedKey: "trailingSymbolsJoined")
        let labels = stringList(properties, listKey: "trailingLabels", joinedKey: "trailingLabelsJoined")
        let enabledList = properties["trailingEnabled"] as? [Bool] ?? []
        if symbols.count != buttons.count {
            rebuildToolbarButtons(count: symbols.count)
        }
        for (index, button) in buttons.enumerated() where symbols.indices.contains(index) {
            let symbol = symbols[index]
            let label = index < labels.count ? labels[index] : symbol
            let enabled = index < enabledList.count ? enabledList[index] : true
            updateToolbarTrailingButton(button, symbol: symbol, label: label, enabled: enabled)
        }
        applyAccessibilityAppearance()
        setNeedsLayout()
    }

    func updateSegmented(_ properties: [String: Any], previousSelected: Int) {
        let labels = stringList(properties, listKey: "labelList", joinedKey: "labels")
        let symbols = stringList(properties, listKey: "symbolList", joinedKey: "symbols")
        if labels.count != buttons.count {
            rebuildSegmentButtons(count: labels.count)
        }
        let inactiveTint = foreground.withAlphaComponent(dark ? 0.80 : 0.72)
        for (index, button) in buttons.enumerated() {
            let active = index == selected
            var config: UIButton.Configuration = .plain()
            config.cornerStyle = .capsule
            if index < symbols.count, !symbols[index].isEmpty {
                config.image = GlassSymbolFactory.image(
                    named: symbols[index],
                    pointSize: 12.0,
                    maxPointSize: 15.0,
                    weight: active ? .semibold : .medium,
                    textStyle: .caption1
                )
                config.imagePlacement = .leading
                config.imagePadding = 4
            }
            config.baseForegroundColor = active ? accent : inactiveTint
            config.contentInsets = NSDirectionalEdgeInsets(top: 1, leading: 5, bottom: 1, trailing: 5)
            let label = index < labels.count ? labels[index] : ""
            var title = AttributedString(label)
            title.font = scaledFont(
                base: 12.0,
                maxSize: 16.0,
                weight: active ? .semibold : .medium,
                style: .caption1
            )
            config.attributedTitle = title
            config.titleLineBreakMode = .byTruncatingTail
            button.configuration = config
            button.accessibilityLabel = label
            button.accessibilityTraits = active ? [.button, .selected] : [.button]
            button.isSelected = false
        }
        applyAccessibilityAppearance()
        syncSelectionAfterUpdate(previousSelected: previousSelected)
    }

    func updateAction(_ properties: [String: Any]) {
        guard let button = buttons.first else { return }
        isProminentAction = properties["prominent"] as? Bool ?? false
        isDestructiveAction = properties["destructive"] as? Bool ?? false
        let enabled = properties["enabled"] as? Bool ?? true
        let label = properties["label"] as? String ?? ""
        var config: UIButton.Configuration = .plain()
        config.cornerStyle = .capsule
        var title = AttributedString(label)
        title.font = scaledFont(base: 15.0, maxSize: 20.0, weight: .semibold, style: .callout)
        config.attributedTitle = title
        if let symbol = properties["symbol"] as? String, !symbol.isEmpty {
            config.image = GlassSymbolFactory.image(
                named: symbol,
                pointSize: 15.0,
                maxPointSize: 19.0,
                weight: .semibold,
                textStyle: .callout
            )
            config.imagePlacement = .leading
            config.imagePadding = 6
        }
        config.baseForegroundColor = resolvedActionForegroundColor
        config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16)
        button.configuration = config
        button.isEnabled = enabled
        button.isSelected = false
        button.accessibilityLabel = properties["accessibilityLabel"] as? String ?? label
        button.accessibilityTraits = enabled ? [.button] : [.button, .notEnabled]
        glassContainer.alpha = enabled ? 1.0 : 0.55
        applyAccessibilityAppearance()
        setNeedsLayout()
    }

    func updateIconButton(_ properties: [String: Any]) {
        guard let button = buttons.first else { return }
        let enabled = properties["enabled"] as? Bool ?? true
        isActiveButton = properties["active"] as? Bool ?? false
        let symbol = properties["symbol"] as? String ?? "circle"
        let iconSize = CGFloat((properties["iconSize"] as? NSNumber)?.doubleValue ?? 17.0)
        var config: UIButton.Configuration = .plain()
        config.cornerStyle = .capsule
        config.image = GlassSymbolFactory.image(
            named: symbol,
            pointSize: iconSize,
            maxPointSize: iconSize + 3.0,
            weight: isActiveButton ? .semibold : .medium,
            textStyle: .body
        )
        config.baseForegroundColor = isActiveButton ? accent : foreground
        config.contentInsets = .zero
        button.configuration = config
        button.isEnabled = enabled
        button.accessibilityLabel = properties["label"] as? String
        let baseTraits: UIAccessibilityTraits = isActiveButton ? [.button, .selected] : [.button]
        button.accessibilityTraits = enabled ? baseTraits : baseTraits.union(.notEnabled)
        button.isSelected = false
        applyAccessibilityAppearance()
        setNeedsLayout()
    }
}
