import UIKit

@available(iOS 26.0, *)
extension GlassControlView {
    private func syncCapsuleRadius(for view: UIVisualEffectView, height: CGFloat) {
        view.layer.cornerCurve = .continuous
        if view.effect == nil {
            view.layer.cornerRadius = height / 2
        }
    }

    func performControlLayout() {
        guard bounds.width > 0, bounds.height > 0 else {
            return
        }
        glassContainer.frame = bounds
        if kind == "dock" {
            applyDockFrames()
            if !minimized, selectionBounds != stack.frame {
                selectionBounds = stack.frame
                moveSelection(animated: false)
            }
            return
        }
        if kind == "toolbar_group" {
            layoutToolbarGroup()
            return
        }
        if kind == "segmented" {
            glass.frame = bounds
            opticalRim.frame = glass.bounds
            syncCapsuleRadius(for: glass, height: bounds.height)
            stack.frame = safeInset(glass.frame, dx: 3, dy: 3)
            stack.layoutIfNeeded()
            if selectionBounds != stack.frame {
                selectionBounds = stack.frame
                moveSelection(animated: false)
            }
            return
        }
        let targetFrame: CGRect
        if kind == "button", let visual = requestedVisualSize, visual > 0 {
            let side = min(visual, min(bounds.width, bounds.height))
            targetFrame = CGRect(
                x: (bounds.width - side) / 2,
                y: (bounds.height - side) / 2,
                width: side,
                height: side
            )
        } else if kind == "action" {
            let maxDx = max(0, (bounds.width - 44.0) / 2.0)
            let maxDy = max(0, (bounds.height - 44.0) / 2.0)
            targetFrame = bounds.insetBy(
                dx: min(actionHorizontalInset, maxDx),
                dy: min(actionVerticalInset, maxDy)
            )
        } else {
            targetFrame = bounds
        }
        glass.frame = targetFrame
        opticalRim.frame = glass.bounds
        syncCapsuleRadius(for: glass, height: targetFrame.height)
        if glass.effect == nil {
            glass.clipsToBounds = true
        }
        buttons.first?.frame = kind == "action" ? targetFrame : bounds
    }

    func applyDockFrames() {
        let fullHeight = max(48, bounds.height)
        let barHeight: CGFloat = minimized ? min(50, fullHeight) : fullHeight
        let yOffset = fullHeight - barHeight
        let mainWidth: CGFloat = minimized ? min(132, bounds.width) : bounds.width
        let isRtl = effectiveUserInterfaceLayoutDirection == .rightToLeft
        let xOffset: CGFloat
        if minimized {
            xOffset = isRtl ? (bounds.width - mainWidth) : 0
        } else {
            xOffset = 0
        }

        glass.frame = CGRect(x: xOffset, y: yOffset, width: mainWidth, height: barHeight)
        opticalRim.frame = glass.bounds
        syncCapsuleRadius(for: glass, height: barHeight)

        if minimized {
            applyMinimizedDockFrames()
        } else {
            applyExpandedDockFrames(barHeight: barHeight)
        }
        selectionRim.frame = selectionGlass.bounds
    }

    private func applyMinimizedDockFrames() {
        stack.frame = safeInset(glass.frame, dx: 12, dy: 3)
        for button in buttons {
            let isSelected = button.tag == selected
            let shouldHide = !isSelected
            if button.isHidden != shouldHide {
                button.isHidden = shouldHide
            }
            button.alpha = isSelected ? 1.0 : 0.0
            button.isUserInteractionEnabled = isSelected
            dockTabViews[button.tag]?.bottomConstraint.constant = -4.5
        }
        selectionGlass.alpha = 0
        recordGlass.alpha = 0
    }

    private func applyExpandedDockFrames(barHeight: CGFloat) {
        let insetX: CGFloat = bounds.width >= 380 ? 4.0 : 3.0
        stack.frame = safeInset(glass.frame, dx: insetX, dy: 3.5)
        let labelBottom: CGFloat = barHeight >= 60 ? 6.5 : 5.0
        recordBottomConstraint?.constant = -labelBottom
        recordOrbSize = barHeight >= 60 ? 33.0 : 30.0
        for button in buttons {
            button.isHidden = false
            button.alpha = 1.0
            button.isUserInteractionEnabled = true
            dockTabViews[button.tag]?.bottomConstraint.constant = -labelBottom
            dockTabViews[button.tag]?.titleLabel.font = scaledDockFont(active: button.tag == selected)
        }
        recordCaption.font = scaledDockFont(active: selected == 1)
        stack.layoutIfNeeded()
        recordButton.layoutIfNeeded()
        let iconCenter = recordIconView.convert(
            CGPoint(x: recordIconView.bounds.midX, y: recordIconView.bounds.midY),
            to: glassContainer.contentView
        )
        let orbBounds = CGRect(x: 0, y: 0, width: recordOrbSize, height: recordOrbSize)
        recordGlass.bounds = orbBounds
        recordGlass.center = iconCenter
        recordRim.frame = orbBounds
        syncCapsuleRadius(for: recordGlass, height: recordOrbSize)
        recordGlass.alpha = 1.0
    }

    func applySelectionFrame(_ frame: CGRect, alpha: CGFloat? = nil) {
        selectionGlass.bounds = CGRect(origin: .zero, size: frame.size)
        selectionGlass.center = CGPoint(x: frame.midX, y: frame.midY)
        selectionRim.frame = selectionGlass.bounds
        syncCapsuleRadius(for: selectionGlass, height: frame.height)
        if let alpha {
            selectionGlass.alpha = alpha
        }
    }

    func animateDockMinimizeChange() {
        minimizeAnimator?.stopAnimation(true)
        minimizeAnimator = nil
        interruptSelectionAnimation()
        previewIndex = nil
        setLensLifted(false)
        guard allowsMotion, window != nil, bounds.width > 0 else {
            applyDockFrames()
            if !minimized {
                moveSelection(animated: false)
            }
            return
        }
        let animator = UIViewPropertyAnimator(duration: 0.36, dampingRatio: 0.80) { [weak self] in
            guard let self else {
                return
            }
            self.applyDockFrames()
            if !self.minimized, let frame = self.targetFrame(self.selected) {
                self.applySelectionFrame(frame, alpha: 1)
            }
        }
        minimizeAnimator = animator
        animator.addCompletion { [weak self, weak animator] _ in
            guard let self, self.minimizeAnimator === animator else {
                return
            }
            self.minimizeAnimator = nil
            self.selectionBounds = self.stack.frame
        }
        animator.startAnimation()
    }

    func layoutToolbarGroup() {
        let pillHeight = min(Self.toolbarPillHeight, max(34, bounds.height))
        let slotHeight = max(44.0, bounds.height)
        let y = (bounds.height - pillHeight) / 2
        let slotY = (bounds.height - slotHeight) / 2
        let isRtl = effectiveUserInterfaceLayoutDirection == .rightToLeft
        var cursorX: CGFloat = isRtl ? 0 : bounds.width
        if !buttons.isEmpty {
            let slotWidth = max(44.0, CGFloat(buttons.count) * 44.0)
            let slotX: CGFloat = isRtl ? 0 : max(0, cursorX - slotWidth)
            let groupWidth: CGFloat = buttons.count == 1 ? pillHeight : slotWidth
            let groupX = slotX + (slotWidth - groupWidth) / 2.0
            glass.frame = CGRect(x: groupX, y: y, width: groupWidth, height: pillHeight)
            opticalRim.frame = glass.bounds
            syncCapsuleRadius(for: glass, height: pillHeight)
            stack.frame = CGRect(x: slotX, y: slotY, width: slotWidth, height: slotHeight)
            let rtlNextX = slotX + slotWidth + Self.toolbarGroupSpacing
            cursorX = isRtl ? rtlNextX : slotX - Self.toolbarGroupSpacing
        }
        if hasLeadingPill {
            let available = isRtl ? max(0, bounds.width - cursorX) : max(0, cursorX)
            let width = min(leadingPillWidth, available)
            let leadX = isRtl ? cursorX : max(0, cursorX - width)
            leadingGlass.frame = CGRect(x: leadX, y: y, width: width, height: pillHeight)
            leadingRim.frame = leadingGlass.bounds
            syncCapsuleRadius(for: leadingGlass, height: pillHeight)
            leadingButton.frame = CGRect(x: leadX, y: slotY, width: width, height: slotHeight)
        }
    }

    var selectionIndices: [Int] {
        kind == "dock" ? Self.dockSlotIndices : Array(buttons.indices)
    }

    func targetFrame(_ index: Int) -> CGRect? {
        if kind == "dock" && (index == 1 || minimized) {
            return nil
        }
        guard let position = selectionIndices.firstIndex(of: index),
              stack.arrangedSubviews.indices.contains(position) else {
            return nil
        }
        let slot = stack.arrangedSubviews[position]
        return safePositiveInset(slot.convert(slot.bounds, to: glassContainer.contentView), dx: 1, dy: 0.5)
    }

    func interruptSelectionAnimation() {
        guard let animator = selectionAnimator else {
            return
        }
        let layerState = selectionGlass.layer.presentation()
        animator.stopAnimation(true)
        selectionAnimator = nil
        if let bounds = layerState?.bounds, let position = layerState?.position {
            selectionGlass.bounds = bounds
            selectionGlass.center = position
            selectionRim.frame = bounds
        }
        if let alpha = layerState?.opacity {
            selectionGlass.alpha = CGFloat(alpha)
        }
    }

    func hideSelection(animated: Bool) {
        interruptSelectionAnimation()
        if !animated || !allowsMotion || window == nil {
            selectionGlass.layer.removeAllAnimations()
            selectionGlass.alpha = 0
            return
        }
        let animator = UIViewPropertyAnimator(duration: 0.22, curve: .easeOut) { [weak self] in
            self?.selectionGlass.alpha = 0
        }
        selectionAnimator = animator
        animator.addCompletion { [weak self, weak animator] _ in
            guard let self, self.selectionAnimator === animator else {
                return
            }
            self.selectionAnimator = nil
        }
        animator.startAnimation()
    }

    func moveSelection(animated: Bool, targetIndex: Int? = nil) {
        let index = targetIndex ?? previewIndex ?? selected
        guard let frame = targetFrame(index), frame.width > 0 else {
            hideSelection(animated: animated)
            return
        }
        interruptSelectionAnimation()
        let savedTransform = selectionGlass.transform
        if !animated || !allowsMotion || window == nil || selectionGlass.bounds.isEmpty {
            selectionGlass.layer.removeAllAnimations()
            UIView.performWithoutAnimation {
                self.selectionGlass.transform = .identity
                self.applySelectionFrame(frame, alpha: 1)
                self.selectionGlass.transform = savedTransform
            }
            return
        }
        if selectionGlass.alpha <= 0.01 {
            UIView.performWithoutAnimation {
                self.selectionGlass.transform = .identity
                self.applySelectionFrame(frame)
                self.selectionGlass.transform = savedTransform
            }
        }
        let animator = UIViewPropertyAnimator(duration: 0.36, dampingRatio: 0.78) { [weak self] in
            self?.applySelectionFrame(frame, alpha: 1)
        }
        selectionAnimator = animator
        animator.addCompletion { [weak self, weak animator] _ in
            guard let self, self.selectionAnimator === animator else {
                return
            }
            self.selectionAnimator = nil
        }
        animator.startAnimation()
    }
}
