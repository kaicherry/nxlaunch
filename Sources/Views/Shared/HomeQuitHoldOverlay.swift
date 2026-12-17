import AppKit

/// The hold-to-quit indicator: a borderless, non-activating badge that floats above the running game while Home is held.
final class HomeQuitHoldOverlay {
    private static let badgeWidth: CGFloat = 528
    private static let badgeHeight: CGFloat = 128
    private static let ringDiameter: CGFloat = 60
    private static let ringLineWidth: CGFloat = 7

    private let panel: NSPanel
    private let trackLayer = CAShapeLayer()
    private let progressLayer = CAShapeLayer()
    private let titleLabel = NSTextField(labelWithString: "")
    private let subtitleLabel = NSTextField(labelWithString: "")

    init() {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: Self.badgeWidth, height: Self.badgeHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false // the launcher is inactive while a game has focus; the badge must still show
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.ignoresMouseEvents = true // an indicator never eats a click meant for the game

        let content = NSView(frame: panel.contentView?.bounds ?? .zero)
        content.wantsLayer = true
        content.layer?.backgroundColor = Theme.background.withAlphaComponent(0.88).cgColor
        content.layer?.cornerRadius = 28
        content.layer?.borderColor = Theme.subtleBorder.cgColor
        content.layer?.borderWidth = 1
        panel.contentView = content

        let ringRect = NSRect(
            x: 34,
            y: (Self.badgeHeight - Self.ringDiameter) / 2,
            width: Self.ringDiameter,
            height: Self.ringDiameter
        )
        let trackPath = NSBezierPath(ovalIn: ringRect.insetBy(dx: Self.ringLineWidth / 2, dy: Self.ringLineWidth / 2))
        trackLayer.path = trackPath.cgPath
        trackLayer.fillColor = NSColor.clear.cgColor
        trackLayer.strokeColor = Theme.subtleBorder.cgColor
        trackLayer.lineWidth = Self.ringLineWidth
        content.layer?.addSublayer(trackLayer)

        progressLayer.path = trackPath.cgPath
        progressLayer.fillColor = NSColor.clear.cgColor
        progressLayer.strokeColor = Theme.alertRed.cgColor
        progressLayer.lineWidth = Self.ringLineWidth
        progressLayer.strokeEnd = 0
        progressLayer.lineCap = .round
        content.layer?.addSublayer(progressLayer)

        titleLabel.frame = NSRect(x: 122, y: 68, width: Self.badgeWidth - 150, height: 36)
        titleLabel.font = .systemFont(ofSize: 28, weight: .semibold)
        titleLabel.textColor = Theme.cream
        content.addSubview(titleLabel)

        subtitleLabel.frame = NSRect(x: 122, y: 30, width: Self.badgeWidth - 150, height: 30)
        subtitleLabel.font = .systemFont(ofSize: 22)
        subtitleLabel.textColor = Theme.mutedText
        subtitleLabel.lineBreakMode = .byTruncatingTail
        content.addSubview(subtitleLabel)
    }

    func show(gameTitle: String, holdSeconds: Double) {
        titleLabel.stringValue = "Hold to quit"
        subtitleLabel.stringValue = gameTitle
        progressLayer.strokeEnd = 0
        progressLayer.removeAnimation(forKey: "fill")
        let fill = CABasicAnimation(keyPath: "strokeEnd")
        fill.fromValue = 0
        fill.toValue = 1
        fill.duration = holdSeconds
        fill.isRemovedOnCompletion = false
        fill.fillMode = .forwards
        progressLayer.strokeEnd = 1
        progressLayer.add(fill, forKey: "fill")
        positionOnScreen()
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
    }

    private func positionOnScreen() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let frame = screen.frame
        let origin = NSPoint(
            x: frame.midX - Self.badgeWidth / 2,
            y: frame.maxY - frame.height * 0.18 - Self.badgeHeight
        )
        panel.setFrameOrigin(origin)
    }
}
