import UIKit

@available(iOS 26.0, *)
extension GlassControlView {
    func setupHierarchy(properties: [String: Any]) {
        syncContainerEffect()
        glassContainer.isUserInteractionEnabled = true
        glassContainer.clipsToBounds = false
        addSubview(glassContainer)

        glass.cornerConfiguration = .capsule()
        glass.clipsToBounds = false
        glass.contentView.addSubview(opticalRim)
        glassContainer.contentView.addSubview(glass)

        if kind == "dock" || kind == "segmented" {
            setupTrackControl(properties: properties)
            return
        }

        if kind == "toolbar_group" {
            setupToolbarGroup()
            return
        }

        let button: UIButton = kind == "button"
            ? ExpandedHitAreaButton(type: .system)
            : UIButton(type: .system)
        button.addTarget(self, action: #selector(tapped(_:)), for: .touchUpInside)
        addPressFeedback(button)
        glassContainer.contentView.addSubview(button)
        buttons = [button]
    }

    private func setupTrackControl(properties: [String: Any]) {
        selectionGlass.isUserInteractionEnabled = false
        selectionGlass.cornerConfiguration = .capsule()
        selectionGlass.contentView.addSubview(selectionRim)
        selectionRim.isHidden = true
        glassContainer.contentView.addSubview(selectionGlass)

        if kind == "dock" {
            recordGlass.effect = nil
            recordGlass.isUserInteractionEnabled = false
            recordGlass.isAccessibilityElement = false
            recordGlass.clipsToBounds = true
            recordGlass.contentView.addSubview(recordRim)
            glassContainer.contentView.addSubview(recordGlass)
        }

        stack.axis = .horizontal
        stack.alignment = .fill
        stack.distribution = .fillEqually
        glassContainer.contentView.addSubview(stack)

        if kind == "dock" {
            glassContainer.addInteraction(UILargeContentViewerInteraction())
            setupDockSlots()
        } else {
            let labels = GlassPropertyParser.stringList(
                in: properties,
                listKey: "labelList",
                joinedKey: "labels",
                fallback: ["One", "Two"]
            )
            rebuildSegmentButtons(count: labels.count)
        }

        let drag = UIPanGestureRecognizer(target: self, action: #selector(dragSelection(_:)))
        drag.cancelsTouchesInView = true
        drag.delegate = self
        glassContainer.addGestureRecognizer(drag)
    }

    private func setupDockSlots() {
        for index in Self.dockSlotIndices {
            let button = index == 1 ? recordButton : UIButton(type: .system)
            button.tag = index
            button.showsLargeContentViewer = true
            button.scalesLargeContentImage = true
            button.addTarget(self, action: #selector(tapped(_:)), for: .touchUpInside)

            if index == 1 {
                addPressFeedback(button)
                setupCenterRecordSlot(button: button)
            } else {
                addDockTabPressFeedback(button)
                setupStandardDockSlot(index: index, button: button)
            }
            stack.addArrangedSubview(button)
            buttons.append(button)
        }
    }

    private func setupCenterRecordSlot(button: UIButton) {
        recordIconView.contentMode = .center
        recordIconView.isUserInteractionEnabled = false
        recordIconView.isAccessibilityElement = false
        recordIconView.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(recordIconView)

        recordCaption.textAlignment = .center
        recordCaption.lineBreakMode = .byTruncatingTail
        recordCaption.adjustsFontSizeToFitWidth = true
        recordCaption.minimumScaleFactor = 0.80
        recordCaption.isUserInteractionEnabled = false
        recordCaption.isAccessibilityElement = false
        recordCaption.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(recordCaption)

        let bottomConstraint = recordCaption.bottomAnchor.constraint(
            equalTo: button.bottomAnchor,
            constant: -5.5
        )
        recordBottomConstraint = bottomConstraint
        NSLayoutConstraint.activate([
            recordIconView.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            recordIconView.widthAnchor.constraint(equalToConstant: 32),
            recordIconView.heightAnchor.constraint(equalToConstant: 32),
            recordIconView.bottomAnchor.constraint(equalTo: recordCaption.topAnchor, constant: -1.5),
            recordCaption.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            recordCaption.leadingAnchor.constraint(greaterThanOrEqualTo: button.leadingAnchor, constant: 1),
            recordCaption.trailingAnchor.constraint(lessThanOrEqualTo: button.trailingAnchor, constant: -1),
            bottomConstraint,
        ])
    }

    private func setupStandardDockSlot(index: Int, button: UIButton) {
        let iconView = UIImageView()
        iconView.contentMode = .scaleAspectFit
        iconView.isUserInteractionEnabled = false
        iconView.isAccessibilityElement = false
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.textAlignment = .center
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.80
        titleLabel.isUserInteractionEnabled = false
        titleLabel.isAccessibilityElement = false
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        button.addSubview(iconView)
        button.addSubview(titleLabel)
        let bottomConstraint = titleLabel.bottomAnchor.constraint(
            equalTo: button.bottomAnchor,
            constant: -6.5
        )
        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 21),
            iconView.heightAnchor.constraint(equalToConstant: 21),
            iconView.bottomAnchor.constraint(equalTo: titleLabel.topAnchor, constant: -2.0),
            titleLabel.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            titleLabel.leadingAnchor.constraint(greaterThanOrEqualTo: button.leadingAnchor, constant: 2),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: button.trailingAnchor, constant: -2),
            bottomConstraint,
        ])
        dockTabViews[index] = DockTabSlotViews(
            iconView: iconView,
            titleLabel: titleLabel,
            bottomConstraint: bottomConstraint
        )
    }

    private func setupToolbarGroup() {
        leadingGlass.cornerConfiguration = .capsule()
        leadingGlass.isUserInteractionEnabled = false
        leadingGlass.contentView.addSubview(leadingRim)
        glassContainer.contentView.addSubview(leadingGlass)

        leadingButton.tag = 0
        leadingButton.addTarget(self, action: #selector(tapped(_:)), for: .touchUpInside)
        addPressFeedback(leadingButton)

        leadingIconView.contentMode = .scaleAspectFit
        leadingIconView.isUserInteractionEnabled = false
        leadingIconView.isAccessibilityElement = false
        leadingIconView.translatesAutoresizingMaskIntoConstraints = false

        leadingTitleLabel.textAlignment = .center
        leadingTitleLabel.lineBreakMode = .byTruncatingTail
        leadingTitleLabel.isUserInteractionEnabled = false
        leadingTitleLabel.isAccessibilityElement = false
        leadingTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        let row = UIStackView(arrangedSubviews: [leadingIconView, leadingTitleLabel])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 4
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        leadingButton.addSubview(row)
        NSLayoutConstraint.activate([
            row.centerXAnchor.constraint(equalTo: leadingButton.centerXAnchor),
            row.centerYAnchor.constraint(equalTo: leadingButton.centerYAnchor),
            row.leadingAnchor.constraint(
                greaterThanOrEqualTo: leadingButton.leadingAnchor,
                constant: 10
            ),
            row.trailingAnchor.constraint(
                lessThanOrEqualTo: leadingButton.trailingAnchor,
                constant: -10
            ),
            leadingIconView.widthAnchor.constraint(equalToConstant: 14),
            leadingIconView.heightAnchor.constraint(equalToConstant: 14),
        ])
        glassContainer.contentView.addSubview(leadingButton)

        stack.axis = .horizontal
        stack.alignment = .fill
        stack.distribution = .fillEqually
        glassContainer.contentView.addSubview(stack)
    }

    func rebuildToolbarButtons(count: Int) {
        for subview in stack.arrangedSubviews {
            stack.removeArrangedSubview(subview)
            subview.removeFromSuperview()
        }
        buttons.removeAll()
        for index in 0..<max(0, count) {
            let button = ExpandedHitAreaButton(type: .system)
            button.tag = index + 1
            button.addTarget(self, action: #selector(tapped(_:)), for: .touchUpInside)
            addPressFeedback(button)
            stack.addArrangedSubview(button)
            buttons.append(button)
        }
    }

    func rebuildSegmentButtons(count: Int) {
        for subview in stack.arrangedSubviews {
            stack.removeArrangedSubview(subview)
            subview.removeFromSuperview()
        }
        buttons.removeAll()
        for index in 0..<max(0, count) {
            let button = UIButton(type: .system)
            button.tag = index
            button.addTarget(self, action: #selector(tapped(_:)), for: .touchUpInside)
            addDockTabPressFeedback(button)
            stack.addArrangedSubview(button)
            buttons.append(button)
        }
        selectionBounds = .zero
    }
}
