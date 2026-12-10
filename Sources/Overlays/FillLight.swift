import AppKit

/// A neon tube of light traced around the inside edge of the screen, below the menu bar,
/// that lights your face like a ring light (Settings → Fill Light). It shows while the card is
/// open and while you adjust it from the menu. It fades away around the cursor so you can see
/// what's behind it, never takes clicks, and is left out of screen sharing.
final class FillLight {
    private let panel = OverlayPanel(level: .peekFillLight, ignoresMouse: true)
    private let light = CALayer()       // holds the glow and the tube; masked around the cursor
    private let glow = CALayer()        // the light spilling off the tube, in the light's color
    private let glowShape = CALayer()   // the glow's mask: soft, brightest at the tube
    private let tube = CAShapeLayer()   // the tube itself: a crisp, hot, near-white line
    /// Twice the screen's size, opaque except for a soft round hole in its middle. Following the
    /// cursor only moves it, which is cheap and smooth, and as one piece it has no seams.
    private let cursorMask = CALayer()
    private lazy var cursorTicker = FrameTicker { [weak self] in self?.followCursor() }

    private var isVisible = false
    private var glowDrawnFor = ""   // the size and width the glow mask was drawn for
    private var maskDrawnFor = ""   // the size the cursor mask was drawn for
    private var lastCursor: CGPoint?

    var isOn: Bool {
        get { Settings.fillLightOn }
        set { Settings.fillLightOn = newValue }
    }

    var warmth: Double {
        get { Settings.fillLightWarmth }
        set {
            Settings.fillLightWarmth = newValue
            restyle()
        }
    }

    var brightness: Double {
        get { Settings.fillLightBrightness }
        set {
            Settings.fillLightBrightness = newValue
            restyle()
        }
    }

    init() {
        let view = OverlayPanel.layerView()
        panel.contentView = view
        glowShape.contentsGravity = .resize
        glow.mask = glowShape
        tube.fillColor = nil
        tube.lineCap = .round
        tube.lineJoin = .round
        cursorMask.contentsGravity = .resize
        light.addSublayer(glow)
        light.addSublayer(tube)
        light.mask = cursorMask
        view.layer?.addSublayer(light)
    }

    func show(on screen: NSScreen) {
        let frame = Self.frame(for: screen)
        if panel.frame != frame {
            panel.setFrame(frame, display: false)
            restyle()
            lastCursor = nil  // redraw the hole for the new size
        }
        guard !isVisible else { return }
        isVisible = true
        restyle()
        followCursor()
        if let view = panel.contentView { cursorTicker.start(in: view) }
        if !panel.isVisible {
            panel.alphaValue = 0
            panel.orderFrontRegardless()
        }
        panel.fade(to: 1, duration: 0.25)
    }

    func hide() {
        guard isVisible else { return }
        isVisible = false
        cursorTicker.stop()
        panel.fade(to: 0, duration: 0.2) { [weak self] in self?.panel.orderOut(nil) }
    }

    /// The screen minus the menu bar.
    private static func frame(for screen: NSScreen) -> NSRect {
        var frame = screen.frame
        frame.size.height -= max(screen.frame.maxY - screen.visibleFrame.maxY, 0)
        return frame
    }

    // MARK: - Drawing

    /// Restyle for the current size, warmth and brightness. Cheap enough for every slider tick:
    /// warmth only recolors, and the glow mask is small (it's soft, so a quarter of the pixels is plenty).
    private func restyle() {
        let size = panel.frame.size
        guard size.width > 0 else { return }
        let g = FillLightStyle.Geometry(brightness: CGFloat(brightness))
        let color = FillLightStyle.color(warmth: CGFloat(warmth))
        let key = "\(size.width)x\(size.height)@\(g.width)"

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let bounds = CGRect(origin: .zero, size: size)
        light.frame = bounds
        glow.frame = bounds
        glowShape.frame = bounds
        tube.frame = bounds
        if key != glowDrawnFor {
            glowDrawnFor = key
            glowShape.contents = FillLightStyle.glowMask(size: size, geometry: g, scale: 0.5)
        }
        glow.backgroundColor = color
        glow.opacity = Float(g.glowOpacity)
        tube.path = g.path(in: size)
        tube.lineWidth = g.width
        tube.strokeColor = FillLightStyle.hot(color)
        CATransaction.commit()
    }

    /// Keep the see-through spot under the cursor.
    private func followCursor() {
        let mouse = NSEvent.mouseLocation
        let offset = FillLightStyle.holeOffset
        let p = CGPoint(x: mouse.x - panel.frame.minX + offset.x, y: mouse.y - panel.frame.minY + offset.y)
        guard p != lastCursor else { return }
        lastCursor = p
        let size = light.bounds.size
        let key = "\(size.width)x\(size.height)"
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if key != maskDrawnFor {
            maskDrawnFor = key
            cursorMask.bounds = CGRect(x: 0, y: 0, width: size.width * 2, height: size.height * 2)
            cursorMask.contents = FillLightStyle.holeMask(size: cursorMask.bounds.size)
        }
        cursorMask.position = p
        CATransaction.commit()
    }
}
