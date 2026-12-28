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
        let style: UIImpactFeedbackGenerator.FeedbackStyle = isDestructiveAction ? .medium : .light
        let generator = UIImpactFeedbackGenerator(style: style, view: self)
        impactHaptic = generator
        return generator
    }

    private func usesNativeInteractiveGlass(for sender: UIButton) -> Bool {
        !prefersOpaqueSurface && sender !== recordButton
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
        if kind == "dock" && minimized {
            if prefersOpaqueSurface {
                animateGelScale(for: glass, pressed: true, scale: 1.05)
            }
            return
        }
        if sender.tag == selected {
            setLensLifted(true)
        } else if !usesNativeInteractiveGlass(for: sender) {
            animateGelScale(for: sender, pressed: true, scale: 1.06)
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

    func animateGelScale(for view: UIView, pressed: Bool, scale: CGFloat = 1.06) {
        guard allowsMotion else {
            view.transform = .identity
            return
        }
        if pressed {
            UIView.animate(
                withDuration: 0.08,
                delay: 0,
                options: [.curveEaseOut, .beginFromCurrentState, .allowUserInteraction]
            ) {
                view.transform = CGAffineTransform(scaleX: scale, y: scale)
            }
        } else {
            UIView.animate(
                withDuration: 0.26,
                delay: 0,
                usingSpringWithDamping: 0.68,
                initialSpringVelocity: 0.45,
                options: [.beginFromCurrentState, .allowUserInteraction]
            ) {
                view.transform = .identity
            }
        }
    }

    @objc private func pressDown(_ sender: UIButton) {
        if kind == "action" {
            resolvedImpactHaptic().prepare()
        } else {
            resolvedSelectionHaptic().prepare()
        }
        let scale: CGFloat
        if kind == "action" {
            scale = 0.95
        } else if kind == "button" {
            scale = 0.93
        } else if sender === recordButton {
            scale = 1.08
        } else {
            guard !usesNativeInteractiveGlass(for: sender) else {
                return
            }
            scale = 1.06
        }
        for view in targetViewsForGel(sender) {
            animateGelScale(for: view, pressed: true, scale: scale)
        }
    }

    @objc private func pressUp(_ sender: UIButton) {
        for view in targetViewsForGel(sender) where view.transform != .identity {
            animateGelScale(for: view, pressed: false)
        }
    }

    @objc func tapped(_ sender: UIButton) {
        if kind == "dock" && minimized {
            resolvedSelectionHaptic().selectionChanged()
            onTap?(-1)
            return
        }
        if kind == "segmented" && sender.tag == selected {
            return
        }
        if kind == "action" {
            resolvedImpactHaptic().impactOccurred()
            onTap?(sender.tag)
            return
        }
        if kind == "button" {
            resolvedSelectionHaptic().selectionChanged()
            onTap?(sender.tag)
            return
        }
        if kind != "dock" || sender.tag != selected {
            resolvedSelectionHaptic().selectionChanged()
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
