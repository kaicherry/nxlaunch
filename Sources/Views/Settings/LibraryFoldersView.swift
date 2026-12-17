import AppKit
import QuartzCore

/// Controller-, keyboard-, and mouse-navigable overlay listing every configured games directory.
/// Adding opens the folder picker (append); confirming a directory row removes it.
final class LibraryFoldersView: NSView {
    var onAddFolder: (() -> Void)?
    var onRemoveFolder: ((Int) -> Void)?
    var onClose: (() -> Void)?

    private struct Row {
        let title: String
        let subtitle: String?
        let symbol: String
        let isPrimary: Bool
        let directoryIndex: Int?
    }

    private let card = NSView()
    private let titleLabel = NSTextField(labelWithString: "Library Folders")
    private let closeButton = NSButton()
    private let scrollView = NSScrollView()
    private let listContainer = FlippedView()
    private let listStack = NSStackView()
    private let statusLabel = NSTextField(labelWithString: "")
    private let hintsStack = NSStackView()

    private var rows: [Row] = []
    private var rowViews: [FolderPickerRowView] = []
    private var selectedIndex = 0
    private var controllerStatus = ControllerStatus(connected: false, batteryText: nil, glyphs: ControllerGlyphs())
    private var lastMouseLocation: NSPoint?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        lastMouseLocation = NSEvent.mouseLocation
    }

    private func setup() {
        wantsLayer = true
        layer?.backgroundColor = NSColor(white: 0, alpha: 0.78).cgColor
        isHidden = true

        card.wantsLayer = true
        card.layer?.backgroundColor = NSColor(srgbRed: 0.105, green: 0.105, blue: 0.118, alpha: 1.0).cgColor
        card.layer?.cornerRadius = 24
        card.layer?.cornerCurve = .continuous
        card.layer?.borderWidth = 1
        card.layer?.borderColor = NSColor(white: 1.0, alpha: 0.12).cgColor
        card.translatesAutoresizingMaskIntoConstraints = false
        addSubview(card)

        titleLabel.font = .systemFont(ofSize: 24, weight: .semibold)
        titleLabel.textColor = .white
        titleLabel.alignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        closeButton.bezelStyle = .regularSquare
        closeButton.isBordered = false
        closeButton.title = ""
        closeButton.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: "Close")
        closeButton.contentTintColor = NSColor(white: 1.0, alpha: 0.45)
        closeButton.symbolConfiguration = .init(pointSize: 20, weight: .medium)
        closeButton.target = self
        closeButton.action = #selector(handleCancel)
        closeButton.translatesAutoresizingMaskIntoConstraints = false

        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        listContainer.translatesAutoresizingMaskIntoConstraints = false
        listStack.orientation = .vertical
        listStack.spacing = 6
        listStack.alignment = .leading
        listStack.translatesAutoresizingMaskIntoConstraints = false
        listContainer.addSubview(listStack)
        scrollView.documentView = listContainer

        statusLabel.font = .systemFont(ofSize: 14, weight: .medium)
        statusLabel.textColor = NSColor(white: 1.0, alpha: 0.55)
        statusLabel.alignment = .center
        statusLabel.isHidden = true
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        hintsStack.orientation = .horizontal
        hintsStack.spacing = 18
        hintsStack.alignment = .centerY
        hintsStack.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(titleLabel)
        card.addSubview(closeButton)
        card.addSubview(scrollView)
        card.addSubview(statusLabel)
        card.addSubview(hintsStack)

        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: centerXAnchor),
            card.centerYAnchor.constraint(equalTo: centerYAnchor),
            card.widthAnchor.constraint(equalToConstant: 640),

            titleLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 22),
            titleLabel.centerXAnchor.constraint(equalTo: card.centerXAnchor),

            closeButton.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -24),
            closeButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            closeButton.widthAnchor.constraint(equalToConstant: 28),
            closeButton.heightAnchor.constraint(equalToConstant: 28),

            scrollView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 18),
            scrollView.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 28),
            scrollView.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -28),
            scrollView.heightAnchor.constraint(equalToConstant: 320),

            listContainer.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor),
            listStack.topAnchor.constraint(equalTo: listContainer.topAnchor),
            listStack.leadingAnchor.constraint(equalTo: listContainer.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: listContainer.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: listContainer.bottomAnchor),

            statusLabel.centerXAnchor.constraint(equalTo: scrollView.centerXAnchor),
            statusLabel.centerYAnchor.constraint(equalTo: scrollView.centerYAnchor),

            hintsStack.topAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: 18),
            hintsStack.centerXAnchor.constraint(equalTo: card.centerXAnchor),
            hintsStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),
        ])
    }

    // MARK: - Presentation

    func present(config: LauncherConfig, controllerStatus: ControllerStatus) {
        self.controllerStatus = controllerStatus
        lastMouseLocation = NSEvent.mouseLocation
        rebuildRows(from: config)
        updateHints()

        alphaValue = 0
        isHidden = false
        layoutSubtreeIfNeeded()

        let size = card.bounds.size
        let startScale: CGFloat = 0.94
        let startTransform = CGAffineTransform(
            translationX: size.width * (1 - startScale) / 2,
            y: size.height * (1 - startScale) / 2
        ).scaledBy(x: startScale, y: startScale)
        if let cardLayer = card.layer {
            cardLayer.setAffineTransform(.identity)
            let anim = CABasicAnimation(keyPath: "transform")
            anim.fromValue = NSValue(caTransform3D: CATransform3DMakeAffineTransform(startTransform))
            anim.toValue = NSValue(caTransform3D: CATransform3DIdentity)
            anim.duration = 0.20
            anim.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
            anim.fillMode = .backwards
            cardLayer.add(anim, forKey: "transform")
        }

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.18
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animator().alphaValue = 1
        }
    }

    func dismiss() {
        guard !isHidden else { return }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.15
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            animator().alphaValue = 0
        } completionHandler: { [weak self] in
            guard let self, alphaValue == 0 else { return }
            isHidden = true
        }
    }

    /// Rebuilds the list after the directory set changed while the overlay is visible.
    func refresh(config: LauncherConfig) {
        rebuildRows(from: config)
        updateHints()
    }

    func updateControllerStatus(_ status: ControllerStatus) {
        controllerStatus = status
        updateHints()
    }

    // MARK: - Input

    func moveSelection(_ delta: Int) {
        guard !rowViews.isEmpty else { return }
        let next = selectedIndex + delta
        guard next >= 0, next < rowViews.count else {
            SoundFX.play(.blocked)
            Haptics.play(.bump)
            return
        }
        selectedIndex = next
        SoundFX.play(.hover)
        Haptics.play(.tick)
        refreshRowSelection()
        updateHints()
    }

    func confirmCurrentRow() {
        guard rows.indices.contains(selectedIndex) else { return }
        let row = rows[selectedIndex]
        SoundFX.play(.select)
        Haptics.play(.tick)
        if row.directoryIndex == nil {
            onAddFolder?()
        } else if let directoryIndex = row.directoryIndex {
            onRemoveFolder?(directoryIndex)
        }
    }

    @objc func handleCancel() {
        SoundFX.play(.cancel)
        Haptics.play(.tick)
        onClose?()
    }

    // MARK: - Rows

    private func rebuildRows(from config: LauncherConfig) {
        var built: [Row] = [
            Row(
                title: "Add Folder…", subtitle: nil, symbol: "plus.circle.fill",
                isPrimary: true, directoryIndex: nil
            ),
        ]
        for (index, raw) in config.gamesDir.enumerated() {
            built.append(
                Row(
                    title: SettingsConfigController.displayLabel(for: raw),
                    subtitle: LauncherConfig.resolvedPath(for: raw),
                    symbol: "folder.fill", isPrimary: false, directoryIndex: index
                )
            )
        }
        rows = built
        selectedIndex = min(selectedIndex, rows.count - 1)

        for arrangedSubview in listStack.arrangedSubviews {
            listStack.removeArrangedSubview(arrangedSubview)
            arrangedSubview.removeFromSuperview()
        }
        rowViews.removeAll()

        for (idx, row) in rows.enumerated() {
            let rowView = FolderPickerRowView(
                title: row.title,
                subtitle: row.subtitle,
                symbol: row.symbol,
                isPrimary: row.isPrimary
            )
            rowView.onSelect = { [weak self] in
                guard let self else { return }
                let currentMouse = NSEvent.mouseLocation
                if let last = lastMouseLocation,
                   hypot(currentMouse.x - last.x, currentMouse.y - last.y) <= 1.0
                {
                    return
                }
                lastMouseLocation = currentMouse
                guard selectedIndex != idx else { return }
                selectedIndex = idx
                SoundFX.play(.hover)
                refreshRowSelection()
                updateHints()
            }
            rowView.onActivate = { [weak self] in
                guard let self else { return }
                selectedIndex = idx
                confirmCurrentRow()
            }
            listStack.addArrangedSubview(rowView)
            rowView.widthAnchor.constraint(equalTo: listStack.widthAnchor).isActive = true
            rowViews.append(rowView)
        }

        statusLabel.isHidden = !config.gamesDir.isEmpty
        refreshRowSelection()
    }

    private func refreshRowSelection() {
        guard rowViews.indices.contains(selectedIndex) else { return }
        for (idx, rowView) in rowViews.enumerated() {
            rowView.setSelected(idx == selectedIndex)
        }
        let rowView = rowViews[selectedIndex]
        let rowFrame = rowView.convert(rowView.bounds, to: listContainer)
        let viewH = scrollView.contentView.bounds.height
        let clipped = scrollView.contentView.bounds
        if rowFrame.minY < clipped.minY {
            scrollView.contentView.scroll(to: NSPoint(x: 0, y: rowFrame.minY - 8))
            scrollView.reflectScrolledClipView(scrollView.contentView)
        } else if rowFrame.maxY > clipped.maxY {
            let offset = rowFrame.maxY - viewH + 8
            scrollView.contentView.scroll(to: NSPoint(x: 0, y: max(0, offset)))
            scrollView.reflectScrolledClipView(scrollView.contentView)
        }
    }

    private func updateHints() {
        let confirmLabel = rows.indices.contains(selectedIndex) && rows[selectedIndex].directoryIndex != nil
            ? "Remove" : "Add Folder"
        let hints = [
            HintStackBuilder.item(symbol: "dpad", label: "Navigate", key: "Arrows"),
            HintStackBuilder.item(
                symbol: controllerStatus.glyphs.a, label: confirmLabel, key: "Return",
                action: { [weak self] in self?.confirmCurrentRow() }
            ),
            HintStackBuilder.item(
                symbol: controllerStatus.glyphs.b, label: "Close", key: "Esc",
                action: { [weak self] in self?.handleCancel() }
            ),
        ]
        HintStackBuilder.populateHintStack(
            hintsStack,
            hints: hints,
            isControllerConnected: controllerStatus.connected,
            fontSize: 15,
            glyphSize: 19
        )
    }
}
