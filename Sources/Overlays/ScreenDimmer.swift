import AppKit

/// Darkens every screen, so the ring light is the main light on your face. It sits under the ring
/// light and the card, and over everything else except the menu bar. Never takes clicks, and is
/// left out of screen sharing.
final class ScreenDimmer {
    /// 0 is off, 1 is as dark as it goes.
    var amount: CGFloat = 0 {
        didSet { if isShown { show(animated: false) } }
    }
    /// At full, the screens keep a little light so you can still find your way around.
    private static let darkest: CGFloat = 0.85

    private var panels: [OverlayPanel] = []
    private var isShown = false

    func show(animated: Bool = true) {
        isShown = true
        guard amount > 0 else { return fadeAll(to: 0) }
        let screens = NSScreen.screens
        while panels.count < screens.count {
            let panel = OverlayPanel(level: .peekDim, ignoresMouse: true)
            let view = OverlayPanel.layerView()
            view.layer?.backgroundColor = NSColor.black.cgColor
            panel.contentView = view
            panel.alphaValue = 0
            panels.append(panel)
        }
        for (panel, screen) in zip(panels, screens) {
            if panel.frame != screen.frame { panel.setFrame(screen.frame, display: false) }
            if !panel.isVisible { panel.showOnActiveSpace() }
            panel.fade(to: amount * Self.darkest, duration: animated ? 0.25 : 0.05)
        }
        for panel in panels.dropFirst(screens.count) {
            panel.fade(to: 0, duration: 0.2) { [panel] in panel.orderOut(nil) }
        }
    }

    func hide() {
        isShown = false
        fadeAll(to: 0)
    }

    private func fadeAll(to alpha: CGFloat) {
        for panel in panels where panel.isVisible {
            panel.fade(to: alpha, duration: 0.2) { [panel] in panel.orderOut(nil) }
        }
    }
}
