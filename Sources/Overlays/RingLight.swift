import AppKit

/// Light for your face from the screen itself (the Ring Light section of the menu). At low
/// brightness it's a band of light around the inside edge of the screen, below the menu bar;
/// turned all the way up, the whole screen glows. It can dim every other screen and the rest of this one, so it's the
/// main light on you, and on displays with extra brightness headroom it shines brighter than
/// white. It shows while the card is open and while you adjust it from the menu, fades away
/// around the cursor so you can see what's behind it, never takes clicks, and is left out of
/// screen sharing.
final class RingLight {
    private let panel = OverlayPanel(level: .peekRingLight, ignoresMouse: true)
    private let light = CALayer()        // holds the glow and the band; masked around the cursor
    private let glow = LightFill()       // the light spilling off the band
    private let glowShape = CALayer()    // the glow's mask: soft, brightest at the band
    private let band = LightFill()       // the band itself, near white
    private let bandShape = CAShapeLayer()
    /// Opaque except for a soft round hole in its middle, and big enough to cover the whole light
    /// wherever the hole is. Following the cursor only moves it, which is cheap and smooth, and as
    /// one piece it has no seams.
    private let cursorMask = CALayer()
    private lazy var cursorTicker = FrameTicker { [weak self] in self?.followCursor() }
    private let dimmer = ScreenDimmer()

    private var isVisible = false
    private var screen: NSScreen?
    private var glowDrawnFor = ""   // the size and brightness the glow mask was drawn for
    private var maskDrawnFor = ""   // the size the cursor mask was drawn for
    private var lastCursor: CGPoint?

    var isOn: Bool {
        get { Settings.ringLightOn }
        set { Settings.ringLightOn = newValue }
    }

    var warmth: Double {
        get { Settings.ringLightWarmth }
        set {
            Settings.ringLightWarmth = newValue
            restyle()
        }
    }

    /// 0 to 1: from a thin ring to the whole screen lit. See `RingLightStyle.Geometry`.
    var brightness: Double {
        get { Settings.ringLightBrightness }
        set {
            Settings.ringLightBrightness = newValue
            restyle()
        }
    }

    /// 0 to 1: how much to darken everything but the light.
    var dim: Double {
        get { Settings.ringLightDim }
        set {
            Settings.ringLightDim = newValue
            dimmer.amount = CGFloat(newValue)
        }
    }

    init() {
        let view = OverlayPanel.layerView()
        panel.contentView = view
        glowShape.contentsGravity = .resize
        glow.mask = glowShape
        bandShape.fillRule = .evenOdd
        band.mask = bandShape
        cursorMask.contentsGravity = .resize
        light.addSublayer(glow)
        light.addSublayer(band)
        light.mask = cursorMask
        view.layer?.addSublayer(light)
        dimmer.amount = CGFloat(dim)
    }

    func show(on screen: NSScreen) {
        self.screen = screen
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
            panel.showOnActiveSpace()
        }
        panel.fade(to: 1, duration: 0.25)
        dimmer.show()
    }

    func hide() {
        guard isVisible else { return }
        isVisible = false
        cursorTicker.stop()
        panel.fade(to: 0, duration: 0.2) { [weak self] in self?.panel.orderOut(nil) }
        dimmer.hide()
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
        let g = RingLightStyle.Geometry(brightness: CGFloat(brightness), screen: size)
        let color = RingLightStyle.color(warmth: CGFloat(warmth))
        let boost = LightFill.boost(on: screen)
        let key = "\(size.width)x\(size.height)@\(brightness)"

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let bounds = CGRect(origin: .zero, size: size)
        for layer in [light, glow, glowShape, band, bandShape] { layer.frame = bounds }
        if key != glowDrawnFor {
            glowDrawnFor = key
            glowShape.contents = RingLightStyle.glowMask(size: size, geometry: g, scale: 0.5)
            bandShape.path = g.band(in: size)
        }
        glow.fill(color, boost: boost)
        band.fill(RingLightStyle.hot(color), boost: boost)
        CATransaction.commit()
    }

    /// Keep the see-through spot under the cursor.
    private func followCursor() {
        let mouse = NSEvent.mouseLocation
        let offset = RingLightStyle.holeOffset
        let size = light.bounds.size
        // Off this screen (on a display above it, say) the hole stays just past the edge: far
        // enough out that none of it shows, and close enough that the mask still covers the light.
        let reach = RingLightStyle.holeSoft
        let p = CGPoint(x: min(max(mouse.x - panel.frame.minX + offset.x, -reach), size.width + reach),
                        y: min(max(mouse.y - panel.frame.minY + offset.y, -reach), size.height + reach))
        guard p != lastCursor else { return }
        lastCursor = p
        let key = "\(size.width)x\(size.height)"
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if key != maskDrawnFor {
            maskDrawnFor = key
            // Centered on the hole, it reaches the far side of the light from anywhere the hole can be.
            cursorMask.bounds = CGRect(x: 0, y: 0, width: (size.width + reach) * 2, height: (size.height + reach) * 2)
            cursorMask.contents = RingLightStyle.holeMask(size: cursorMask.bounds.size)
        }
        cursorMask.position = p
        CATransaction.commit()
    }
}
