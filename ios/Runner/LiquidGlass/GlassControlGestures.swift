import UIKit

@available(iOS 26.0, *)
extension GlassControlView {
    private func resolvedSelectionHaptic() -> UISelectionFeedbackGenerator {
        if let existing = selectionHaptic {
            return existing
        }
        let generator = UISelectionFeedbackGenerator(view: self)
        selectionHaptic = generator
        return generator
    }

    private func resolvedImpactHaptic() -> UIImpactFeedbackGenerator {
        if let existing = impactHaptic {
            return existing
        }
        let style: UIImpactFeedbackGenerator.FeedbackStyle = isDestructiveAction ? .heavy : .medium
        let generator = UIImpactFeedbackGenerator(style: style, view: self)
        impactHaptic = generator
        return generator
    }

    private func resolvedRigidHaptic() -> UIImpactFeedbackGenerator {
        if let existing = rigidHaptic {
            return existing
        }
        let generator = UIImpactFeedbackGenerator(style: .rigid, view: self)
        rigidHaptic = generator
        return generator
    }

    private func resolvedLightTapHaptic() -> UIImpactFeedbackGenerator {
        if let existing = lightTapHaptic {
            return existing
        }
        let generator = UIImpactFeedbackGenerator(style: .light, view: self)
        lightTapHaptic = generator
        return generator
    }

    @objc func dragSelection(_ gesture: UIPanGestureRecognizer) {
        guard (kind == "dock" && !minimized) || kind == "segmented" else {
            return
        }
        let availableIndices = selectionIndices
        guard !availableIndices.isEmpty else {
            return
        }
        let width = stack.bounds.width / CGFloat(availableIndices.count)
        guard width > 0 else {
            return
        }
        let x = gesture.location(in: stack).x
        let isRtl = effectiveUserInterfaceLayoutDirection == .rightToLeft
        let effectiveX = isRtl ? (stack.bounds.width - x) : x
        let position = max(0, min(availableIndices.count - 1, Int(floor(effectiveX / width))))
        let next = availableIndices[position]
        switch gesture.state {
        case .began:
            lastDragX = x
            let generator = resolvedSelectionHaptic()
            generator.prepare()
            previewIndex = next
            if next != selected {
                generator.selectionChanged()
                generator.prepare()
            }
            setLensLifted(true)
            handleDragChanged(gesture, x: x, next: next)
        case .changed:
            handleDragChanged(gesture, x: x, next: next)
        case .ended:
            finishDrag(commitIndex: next)
        case .cancelled, .failed:
            finishDrag(commitIndex: nil)
        default:
            break
        }
    }

    private func handleDragChanged(_ gesture: UIPanGestureRecognizer, x: CGFloat, next: Int) {
        let delta = abs(x - lastDragX)
        lastDragX = x
        let stretch = min(1.06, 1.0 + delta / 180.0)
        if previewIndex != next {
            previewIndex = next
            let generator = resolvedSelectionHaptic()
            generator.selectionChanged()
            generator.prepare()
        }
        setLensLifted(true, stretchX: stretch)
        guard let frame = targetFrame(next, includeRecord: true) else {
            moveSelection(animated: false, targetIndex: next)
            return
        }
        interruptSelectionAnimation()
        guard allowsMotion else {
            applySelectionFrame(frame, alpha: 1)
            return
        }
        let localX = gesture.location(in: glassContainer.contentView).x
        let left = stack.frame.minX + frame.width / 2
        let right = max(left, stack.frame.maxX - frame.width / 2)
        let clampedFrame = CGRect(
            x: min(right, max(left, localX)) - frame.width / 2,
            y: frame.minY,
            width: frame.width,
            height: frame.height
        )
        applySelectionFrame(clampedFrame, alpha: 1)
    }

    private func finishDrag(commitIndex: Int?) {
        previewIndex = nil
        setLensLifted(false)
        guard let next = commitIndex else {
            moveSelection(animated: true)
            return
        }
        moveSelection(animated: true, targetIndex: next)
        if selected != next {
            onTap?(next)
        }
    }

    func addDockTabPressFeedback(_ button: UIButton) {
        button.addTarget(self, action: #selector(dockTabDown(_:)), for: .touchDown)
        button.addTarget(
            self,
            action: #selector(dockTabUp(_:)),
            for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit]
        )
    }

    @objc private func dockTabDown(_ sender: UIButton) {
        resolvedSelectionHaptic().prepare()
        resolvedRigidHaptic().impactOccurred(intensity: 0.38)
        if kind == "dock" && minimized {
            animateGelScale(for: glass, pressed: true, scale: 0.94)
            return
        }
        if sender.tag == selected {
            setLensLifted(true)
        } else {
            animateGelScale(for: sender, pressed: true, scale: 0.94)
        }
    }

    @objc private func dockTabUp(_ sender: UIButton) {
        if kind == "dock" && minimized {
            if glass.transform != .identity {
                animateGelScale(for: glass, pressed: false)
            }
            return
        }
        if previewIndex == nil {
            setLensLifted(false)
        }
        if sender.transform != .identity {
            animateGelScale(for: sender, pressed: false)
        }
    }

    func addPressFeedback(_ button: UIButton) {
        button.addTarget(self, action: #selector(pressDown(_:)), for: [.touchDown, .touchDragEnter])
        button.addTarget(
            self,
            action: #selector(pressUp(_:)),
            for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit]
        )
    }

    private func targetViewsForGel(_ sender: UIButton) -> [UIView] {
        if sender === recordButton {
            return [recordGlass, recordIconView]
        }
        if sender === leadingButton {
            return [leadingGlass, leadingButton]
        }
        if kind == "button" || kind == "action" {
            return [glass, sender]
        }
        return [sender]
    }

    func animateGelScale(for view: UIView, pressed: Bool, scale: CGFloat = 0.94) {
        guard allowsMotion else {
            view.transform = .identity
            return
        }
        if pressed {
            UIView.animate(
                withDuration: 0.065,
                delay: 0,
                options: [.curveEaseOut, .beginFromCurrentState, .allowUserInteraction]
            ) {
                view.transform = CGAffineTransform(scaleX: scale, y: scale)
            }
        } else {
            UIView.animate(
                withDuration: 0.28,
                delay: 0,
                usingSpringWithDamping: 0.55,
                initialSpringVelocity: 0.85,
                options: [.beginFromCurrentState, .allowUserInteraction]
            ) {
                view.transform = .identity
            }
        }
    }

    @objc private func pressDown(_ sender: UIButton) {
        pressReleaseWorkItem?.cancel()
        pressReleaseWorkItem = nil
        pressDownTimestamp = CACurrentMediaTime()

        if kind == "action" || sender === recordButton {
            resolvedRigidHaptic().impactOccurred(intensity: 0.55)
            resolvedImpactHaptic().prepare()
        } else {
            resolvedRigidHaptic().impactOccurred(intensity: 0.42)
            resolvedLightTapHaptic().prepare()
        }

        let scale: CGFloat
        if kind == "action" {
            scale = 0.935
        } else if sender === recordButton {
            scale = 1.08
        } else if kind == "button" || kind == "toolbar_group" {
            scale = 0.91
        } else {
            scale = 0.94
        }
        for view in targetViewsForGel(sender) {
            animateGelScale(for: view, pressed: true, scale: scale)
        }
    }

    @objc private func pressUp(_ sender: UIButton) {
        let targets = targetViewsForGel(sender)
        let elapsed = CACurrentMediaTime() - pressDownTimestamp
        let minDip: CFTimeInterval = 0.065
        let releaseBlock = { [weak self] in
            guard let self else { return }
            for view in targets where view.transform != .identity {
                self.animateGelScale(for: view, pressed: false)
            }
        }
        if allowsMotion && elapsed < minDip {
            pressReleaseWorkItem?.cancel()
            let work = DispatchWorkItem(block: releaseBlock)
            pressReleaseWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + (minDip - elapsed), execute: work)
            return
        }
        releaseBlock()
    }

    @objc func tapped(_ sender: UIButton) {
        if kind == "dock" && minimized {
            resolvedLightTapHaptic().impactOccurred(intensity: 0.75)
            onTap?(-1)
            return
        }
        if kind == "segmented" && sender.tag == selected {
            return
        }
        if kind == "action" {
            resolvedImpactHaptic().impactOccurred(intensity: 0.95)
            onTap?(sender.tag)
            return
        }
        if kind == "button" || kind == "toolbar_group" {
            resolvedLightTapHaptic().impactOccurred(intensity: 0.85)
            onTap?(sender.tag)
            return
        }
        if kind != "dock" || sender.tag != selected {
            resolvedSelectionHaptic().selectionChanged()
            resolvedLightTapHaptic().impactOccurred(intensity: 0.55)
        }
        onTap?(sender.tag)
    }
}

@available(iOS 26.0, *)
extension GlassControlView: UIGestureRecognizerDelegate {
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if let pan = gestureRecognizer as? UIPanGestureRecognizer {
            if kind == "dock" && minimized {
                return false
            }
            let velocity = pan.velocity(in: self)
            let direction = velocity == .zero ? pan.translation(in: self) : velocity
            return abs(direction.x) >= abs(direction.y)
        }
        return super.gestureRecognizerShouldBegin(gestureRecognizer)
    }
}
