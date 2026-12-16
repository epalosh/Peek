import AppKit

/// Draws the path from the hover area to the card faintly on screen (Settings → Show Guide Lines),
/// so you can see how the card decides to stay open. Never takes clicks.
final class GuideLinesOverlay {
    private let panel = OverlayPanel(level: .peekGuideLines, ignoresMouse: true)
    private let shape = CAShapeLayer()
    private let tip = CAShapeLayer()

    var isOn: Bool {
        get { Settings.showGuideLines }
        set {
            Settings.showGuideLines = newValue
            if !newValue { hide() }
        }
    }

    init() {
        let view = OverlayPanel.layerView()
        panel.contentView = view
        // One fixed look: faint white dashes, no color changes.
        shape.lineWidth = 1
        shape.lineDashPattern = [5, 4]
        shape.lineJoin = .round
        shape.strokeColor = NSColor.white.withAlphaComponent(0.5).cgColor
        shape.fillColor = NSColor.white.withAlphaComponent(0.04).cgColor
        view.layer?.addSublayer(shape)
        tip.path = CGPath(ellipseIn: CGRect(x: -3, y: -3, width: 6, height: 6), transform: nil)
        tip.fillColor = NSColor.white.withAlphaComponent(0.8).cgColor
        view.layer?.addSublayer(tip)
    }

    /// Draw `hull` (screen coordinates), with a dot where the cursor left the hover area.
    func show(_ hull: [NSPoint], apex: NSPoint, on screen: NSScreen) {
        guard isOn, hull.count >= 3 else { return hide() }
        if panel.frame != screen.frame { panel.setFrame(screen.frame, display: false) }
        let origin = screen.frame.origin
        let path = CGMutablePath()
        path.addLines(between: hull.map { CGPoint(x: $0.x - origin.x, y: $0.y - origin.y) })
        path.closeSubpath()

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shape.path = path
        tip.position = CGPoint(x: apex.x - origin.x, y: apex.y - origin.y)
        CATransaction.commit()
        if !panel.isVisible { panel.showOnActiveSpace() }
    }

    func hide() {
        if panel.isVisible { panel.orderOut(nil) }
    }
}
