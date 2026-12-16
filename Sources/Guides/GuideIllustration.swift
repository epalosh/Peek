import AppKit

/// A MacBook drawn with layers, and a cursor acting out one of Peek's features on a loop.
/// `GuideScene` says where everything is at each moment; this view draws it, every frame.
/// Matches light and dark mode.
final class GuideIllustration: NSView {
    private let groundShadow = CAShapeLayer()
    private let base = CAShapeLayer()
    private let lip = CAShapeLayer()
    private let bezel = CAShapeLayer()
    private let screen = CALayer()
    private let wallpaper = CAGradientLayer()
    private let menuBar = CALayer()
    private let menuBarItems = CAShapeLayer()
    private let peekIconLayer = CALayer()
    private let notch = CAShapeLayer()
    private let neon = CAShapeLayer()

    private let card = CALayer()          // carries the shadow and the open/close scale
    private let cardContent = CALayer()   // clips the picture to the rounded card
    private let photo = CALayer()
    private let flash = CALayer()
    private let pin = CAShapeLayer()
    private let shutterRing = CAShapeLayer()
    private let shutterDisc = CAShapeLayer()

    private let thumbnail = CALayer()
    private let thumbnailPhoto = CALayer()

    private let menuLayer = CALayer()
    private var menuTexts: [CATextLayer] = []    // drawn in the menu's text color
    private var menuSeparators: [CALayer] = []
    private let peekSwitch = CAShapeLayer()      // Enable, on
    private let ringSwitchOff = CAShapeLayer()   // Ring Light's switch track, off...
    private let ringSwitchOn = CAShapeLayer()    // ...and on, faded in over it
    private let ringKnob = CAShapeLayer()
    private let sliders = CALayer()              // Warmth, Brightness and Dim Screen, greyed out while Ring Light is off
    private var sliderTracks: [CALayer] = []

    private let guideShape = CAShapeLayer()
    private let guideTip = CAShapeLayer()
    private let arrow = CAShapeLayer()
    private let resizeCursor = CALayer()

    private var scene: GuideScene = .welcome
    private var startedAt: CFTimeInterval = 0
    private lazy var ticker = FrameTicker { [weak self] in self?.tick() }

    init() {
        super.init(frame: CGRect(origin: .zero, size: GuideLayout.size))
        wantsLayer = true
        build()
        applyColors()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var intrinsicContentSize: NSSize { GuideLayout.size }

    // MARK: Playback

    func play(_ scene: GuideScene, animated: Bool) {
        if animated {
            let fade = CATransition()
            fade.type = .fade
            fade.duration = 0.25
            layer?.add(fade, forKey: "scene")
        }
        self.scene = scene
        startedAt = CACurrentMediaTime()
        apply(scene.pose(at: 0))
        ticker.start(in: self)
    }

    /// Show one still moment of a scene, without playing.
    func still(_ scene: GuideScene, at time: Double) {
        self.scene = scene
        apply(scene.pose(at: time))
    }

    func stop() {
        ticker.stop()
    }

    private func tick() {
        apply(scene.pose(at: CACurrentMediaTime() - startedAt))
    }

    // MARK: Drawing

    private func apply(_ p: GuidePose) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)

        // Card
        card.bounds = CGRect(origin: .zero, size: p.card.size)
        card.position = CGPoint(x: p.card.midX, y: p.card.maxY)
        card.opacity = Float(p.cardAlpha)
        card.transform = CATransform3DMakeScale(p.cardScale, p.cardScale, 1)
        layoutCard(p)

        // Thumbnail slides in from the right edge.
        let thumbSize = CGSize(width: 54, height: 54 * CardShape.aspect)
        let thumbX = GuideLayout.display.width - 8 - thumbSize.width + (1 - p.thumbnail) * (thumbSize.width + 12)
        thumbnail.frame = CGRect(x: thumbX, y: 8, width: thumbSize.width, height: thumbSize.height)
        thumbnail.opacity = p.thumbnail > 0 ? 1 : 0

        // Menu
        menuLayer.opacity = Float(p.menu)
        menuLayer.transform = CATransform3DMakeTranslation(0, (1 - p.menu) * 3, 0)
        ringSwitchOn.opacity = Float(p.ringOn)
        ringKnob.transform = CATransform3DMakeTranslation(p.ringOn * Self.switchTravel, 0, 0)
        sliders.opacity = Float(0.4 + 0.6 * p.ringOn)

        // Guide lines: the same shape Peek draws on screen.
        if p.guide > 0 {
            let hull = Aim.region(apex: p.guideApex, card: p.card)
            let path = CGMutablePath()
            path.addLines(between: hull)
            path.closeSubpath()
            guideShape.path = path
            guideTip.position = p.guideApex
        }
        guideShape.opacity = Float(p.guide * p.cardAlpha)
        guideTip.opacity = guideShape.opacity

        // Ring light
        neon.opacity = Float(p.neon)

        // Cursor
        arrow.position = p.cursor
        resizeCursor.position = p.cursor
        let showArrow = !p.resizing
        arrow.opacity = Float(p.cursorAlpha * (showArrow ? 1 : 0))
        resizeCursor.opacity = Float(p.cursorAlpha * (showArrow ? 0 : 1))
        let press: CGFloat = p.pressed ? 0.85 : 1
        arrow.transform = CATransform3DMakeScale(press, press, 1)
        resizeCursor.transform = CATransform3DMakeScale(press, press, 1)

        CATransaction.commit()
    }

    private func layoutCard(_ p: GuidePose) {
        let s = p.card.size
        cardContent.frame = CGRect(origin: .zero, size: s)
        photo.frame = cardContent.bounds
        flash.frame = cardContent.bounds
        flash.opacity = Float(p.flash * 0.9)

        // Pin, top-right: an outline on hover, as on the real card.
        let pinBox = CGRect(x: s.width - 15, y: s.height - 15, width: 10, height: 10)
        pin.path = Drawing.pinPath(in: pinBox, filled: false)
        pin.fillColor = nil
        pin.opacity = Float(p.hover)

        // Shutter, bottom-right, on hover.
        let shutterBox = CGRect(x: s.width - 15, y: 4, width: 11, height: 11)
        shutterRing.path = CGPath(ellipseIn: shutterBox.insetBy(dx: 0.5, dy: 0.5), transform: nil)
        let disc = shutterBox.insetBy(dx: p.shutterPressed ? 2.9 : 2.2, dy: p.shutterPressed ? 2.9 : 2.2)
        shutterDisc.path = CGPath(ellipseIn: disc, transform: nil)
        shutterRing.opacity = Float(p.hover)
        shutterDisc.opacity = Float(p.hover)
    }

    /// The ring light's color in the drawings.
    private static let lightColor = RingLightStyle.color(warmth: 0.8)

    private func build() {
        buildLaptop()
        buildRingLight()
        buildGuideLines()
        buildCard()
        buildThumbnail()
        buildMenuBar()
        buildMenu()
        screen.addSublayer(menuLayer)
        buildCursors()
    }

    /// The MacBook: its shadow, base, bezel, and screen with the wallpaper.
    private func buildLaptop() {
        guard let root = layer else { return }
        let d = GuideLayout.displayFrame

        groundShadow.path = CGPath(ellipseIn: CGRect(x: 40, y: 12, width: 400, height: 14), transform: nil)
        groundShadow.fillColor = NSColor.black.cgColor
        groundShadow.opacity = 0.18
        groundShadow.shadowColor = NSColor.black.cgColor
        groundShadow.shadowRadius = 6
        groundShadow.shadowOpacity = 1
        groundShadow.shadowOffset = .zero

        let b = GuideLayout.base
        let basePath = CGMutablePath()
        basePath.move(to: CGPoint(x: b.minX, y: b.maxY))
        basePath.addLine(to: CGPoint(x: b.maxX, y: b.maxY))
        basePath.addLine(to: CGPoint(x: b.maxX - 2, y: b.minY + 5))
        basePath.addQuadCurve(to: CGPoint(x: b.maxX - 10, y: b.minY), control: CGPoint(x: b.maxX - 3, y: b.minY))
        basePath.addLine(to: CGPoint(x: b.minX + 10, y: b.minY))
        basePath.addQuadCurve(to: CGPoint(x: b.minX + 2, y: b.minY + 5), control: CGPoint(x: b.minX + 3, y: b.minY))
        basePath.closeSubpath()
        base.path = basePath
        lip.path = CGPath(roundedRect: CGRect(x: b.midX - 34, y: b.maxY - 4, width: 68, height: 4),
                          cornerWidth: 2, cornerHeight: 2, transform: nil)
        bezel.path = CGPath(roundedRect: GuideLayout.bezel, cornerWidth: 14, cornerHeight: 14, transform: nil)

        screen.frame = d
        screen.cornerRadius = 7
        screen.masksToBounds = true
        wallpaper.frame = screen.bounds
        wallpaper.startPoint = CGPoint(x: 0, y: 1)
        wallpaper.endPoint = CGPoint(x: 1, y: 0)
        screen.addSublayer(wallpaper)
        for l in [groundShadow, base, lip, bezel, screen] as [CALayer] { root.addSublayer(l) }
    }

    /// The ring light: a glowing line just inside the screen's edge.
    private func buildRingLight() {
        neon.path = CGPath(roundedRect: screen.bounds.insetBy(dx: 5.5, dy: 5.5), cornerWidth: 8, cornerHeight: 8, transform: nil)
        neon.fillColor = nil
        neon.lineWidth = 4.5
        neon.shadowOffset = .zero
        neon.shadowRadius = 9
        neon.shadowOpacity = 1
        neon.strokeColor = RingLightStyle.color(warmth: 0.68)
        neon.shadowColor = Self.lightColor
        neon.opacity = 0
        screen.addSublayer(neon)
    }

    /// Guide lines: faint white dashes, like the real ones.
    private func buildGuideLines() {
        guideShape.lineWidth = 1
        guideShape.lineDashPattern = [3, 2.5]
        guideShape.lineJoin = .round
        guideShape.strokeColor = NSColor.white.withAlphaComponent(0.85).cgColor
        guideShape.fillColor = NSColor.white.withAlphaComponent(0.12).cgColor
        guideShape.shadowColor = NSColor.black.cgColor
        guideShape.shadowOpacity = 0.25
        guideShape.shadowRadius = 1
        guideShape.shadowOffset = .zero
        guideShape.opacity = 0
        guideTip.path = CGPath(ellipseIn: CGRect(x: -2, y: -2, width: 4, height: 4), transform: nil)
        guideTip.fillColor = NSColor.white.cgColor
        guideTip.opacity = 0
        screen.addSublayer(guideShape)
        screen.addSublayer(guideTip)
    }

    /// The person in the mirror: a photo in the app's assets. The screenshot tool, which has
    /// no app bundle, sets this from the file instead.
    static var portrait: NSImage? = NSImage(named: "Portrait")

    private static func showPortrait(in layer: CALayer) {
        layer.contents = portrait?.cgImage(forProposedRect: nil, context: nil, hints: nil)
        layer.contentsGravity = .resizeAspectFill
        layer.backgroundColor = NSColor(srgbRed: 0.2, green: 0.22, blue: 0.27, alpha: 1).cgColor
    }

    /// The card: a picture of a person, with the pin, shutter and flash.
    private func buildCard() {
        card.anchorPoint = CGPoint(x: 0.5, y: 1)
        card.shadowColor = NSColor.black.cgColor
        card.shadowOpacity = 0.35
        card.shadowRadius = 5
        card.shadowOffset = CGSize(width: 0, height: -2)
        cardContent.cornerRadius = 7
        cardContent.cornerCurve = .continuous
        cardContent.masksToBounds = true
        cardContent.borderWidth = 0.5
        cardContent.borderColor = NSColor.white.withAlphaComponent(0.25).cgColor
        Self.showPortrait(in: photo)
        flash.backgroundColor = NSColor.white.cgColor
        flash.opacity = 0
        for l in [photo, flash] { cardContent.addSublayer(l) }
        for shape in [pin, shutterRing, shutterDisc] {
            shape.shadowColor = NSColor.black.cgColor
            shape.shadowOpacity = 0.5
            shape.shadowRadius = 1
            shape.shadowOffset = .zero
            cardContent.addSublayer(shape)
        }
        pin.strokeColor = NSColor.white.cgColor
        pin.lineWidth = 0.9
        pin.lineCap = .round
        pin.lineJoin = .round
        shutterRing.fillColor = nil
        shutterRing.strokeColor = NSColor.white.cgColor
        shutterRing.lineWidth = 1
        shutterDisc.fillColor = NSColor.white.withAlphaComponent(0.92).cgColor
        card.addSublayer(cardContent)
        screen.addSublayer(card)
    }

    /// The floating thumbnail after a snapshot.
    private func buildThumbnail() {
        thumbnail.cornerRadius = 3
        thumbnail.masksToBounds = true
        thumbnail.borderWidth = 0.5
        thumbnail.borderColor = NSColor.white.withAlphaComponent(0.5).cgColor
        thumbnailPhoto.frame = CGRect(x: 0, y: 0, width: 54, height: 54 * CardShape.aspect)
        Self.showPortrait(in: thumbnailPhoto)
        thumbnail.addSublayer(thumbnailPhoto)
        thumbnail.opacity = 0
        screen.addSublayer(thumbnail)
    }

    /// The menu bar, the notch and the Peek icon.
    private func buildMenuBar() {
        menuBar.frame = CGRect(x: 0, y: GuideLayout.display.height - GuideLayout.menuBarHeight,
                               width: GuideLayout.display.width, height: GuideLayout.menuBarHeight)
        screen.addSublayer(menuBar)
        let items = CGMutablePath()
        let y = GuideLayout.display.height - GuideLayout.menuBarHeight / 2
        items.addEllipse(in: CGRect(x: 8, y: y - 2.5, width: 5, height: 5))  // Apple menu
        for (x, w) in [(20.0, 18.0), (44.0, 12.0), (62.0, 12.0), (80.0, 16.0)] {
            items.addRoundedRect(in: CGRect(x: x, y: y - 1.5, width: w, height: 3), cornerWidth: 1.5, cornerHeight: 1.5)
        }
        for (x, w) in [(270.0, 8.0), (312.0, 8.0), (326.0, 8.0), (340.0, 22.0)] {
            items.addRoundedRect(in: CGRect(x: x, y: y - 2, width: w, height: 4), cornerWidth: 1.5, cornerHeight: 1.5)
        }
        menuBarItems.path = items
        screen.addSublayer(menuBarItems)
        peekIconLayer.frame = CGRect(x: GuideLayout.peekIcon.x - 4, y: GuideLayout.peekIcon.y - 4, width: 8, height: 8)
        peekIconLayer.contentsGravity = .resizeAspect
        screen.addSublayer(peekIconLayer)

        let n = CGRect(x: GuideLayout.display.width / 2 - 23, y: GuideLayout.notchBottom, width: 46, height: GuideLayout.menuBarHeight + 1)
        let notchPath = CGMutablePath()
        notchPath.move(to: CGPoint(x: n.minX, y: n.maxY))
        notchPath.addLine(to: CGPoint(x: n.minX, y: n.minY + 4))
        notchPath.addQuadCurve(to: CGPoint(x: n.minX + 4, y: n.minY), control: CGPoint(x: n.minX, y: n.minY))
        notchPath.addLine(to: CGPoint(x: n.maxX - 4, y: n.minY))
        notchPath.addQuadCurve(to: CGPoint(x: n.maxX, y: n.minY + 4), control: CGPoint(x: n.maxX, y: n.minY))
        notchPath.addLine(to: CGPoint(x: n.maxX, y: n.maxY))
        notchPath.closeSubpath()
        notch.path = notchPath
        notch.fillColor = NSColor.black.cgColor
        screen.addSublayer(notch)
    }

    /// The arrow and the resize cursor.
    private func buildCursors() {
        let a = CGMutablePath()
        let pts: [CGPoint] = [(0, 0), (0, -15), (3.6, -11.6), (6.2, -17.2), (8.4, -16.2), (5.9, -10.8), (10.6, -10.8)]
            .map { CGPoint(x: $0.0 * 0.8, y: $0.1 * 0.8) }
        a.addLines(between: pts)
        a.closeSubpath()
        arrow.path = a
        arrow.fillColor = NSColor.black.cgColor
        arrow.strokeColor = NSColor.white.cgColor
        arrow.lineWidth = 1
        arrow.lineJoin = .round
        arrow.shadowColor = NSColor.black.cgColor
        arrow.shadowOpacity = 0.3
        arrow.shadowRadius = 1
        arrow.shadowOffset = CGSize(width: 0, height: -0.5)
        arrow.bounds = .zero
        resizeCursor.bounds = CGRect(x: 0, y: 0, width: 14, height: 14)
        resizeCursor.contents = Drawing.outlinedSymbol("arrow.up.left.and.arrow.down.right", pointSize: 9, canvas: 14)
        resizeCursor.contentsScale = 2
        resizeCursor.opacity = 0
        screen.addSublayer(resizeCursor)
        screen.addSublayer(arrow)
    }

    /// How far a menu switch's knob slides from off to on.
    private static let switchTravel: CGFloat = 6

    /// Peek's menu as it really is, scaled down. Rows are 10 tall; `top` is from the menu's top.
    private func buildMenu() {
        menuLayer.frame = GuideLayout.menuFrame
        let width = menuLayer.frame.width, height = menuLayer.frame.height
        menuLayer.cornerRadius = 6
        menuLayer.shadowColor = NSColor.black.cgColor
        menuLayer.shadowOpacity = 0.3
        menuLayer.shadowRadius = 5
        menuLayer.shadowOffset = CGSize(width: 0, height: -2)
        menuLayer.borderWidth = 0.5
        menuLayer.opacity = 0
        sliders.frame = menuLayer.bounds
        let indent: CGFloat = 11

        @discardableResult
        func text(_ string: String, x: CGFloat = indent, top: CGFloat, size: CGFloat = 6.5, bold: Bool = false,
                  dim: Float = 1, right: Bool = false, in parent: CALayer? = nil) -> CATextLayer {
            let t = CATextLayer()
            t.string = string
            t.font = NSFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular)
            t.fontSize = size
            t.contentsScale = 2
            t.opacity = dim
            t.alignmentMode = right ? .right : .left
            t.frame = CGRect(x: x, y: height - top - 10 - (6.5 - size) / 2, width: width - x - 7, height: 10)
            (parent ?? menuLayer).addSublayer(t)
            menuTexts.append(t)
            return t
        }
        func separator(top: CGFloat) {
            let line = CALayer()
            line.frame = CGRect(x: 7, y: height - top, width: width - 14, height: 0.5)
            menuLayer.addSublayer(line)
            menuSeparators.append(line)
        }
        /// A switch at the right end of a row. Returns the knob's frame when off.
        func switchTrack(_ layer: CAShapeLayer, top: CGFloat, size: CGSize) -> CGRect {
            let pill = CGRect(x: width - 7 - size.width, y: height - top - 5 - size.height / 2,
                              width: size.width, height: size.height)
            layer.path = CGPath(roundedRect: pill, cornerWidth: size.height / 2, cornerHeight: size.height / 2, transform: nil)
            menuLayer.addSublayer(layer)
            let side = size.height - 1.2
            return CGRect(x: pill.minX + 0.6, y: pill.minY + 0.6, width: side, height: side)
        }
        func knob(_ layer: CAShapeLayer, in frame: CGRect) {
            layer.path = CGPath(ellipseIn: frame, transform: nil)
            layer.fillColor = NSColor.white.cgColor
            layer.shadowColor = NSColor.black.cgColor
            layer.shadowOpacity = 0.25
            layer.shadowRadius = 0.5
            layer.shadowOffset = CGSize(width: 0, height: -0.3)
            menuLayer.addSublayer(layer)
        }
        func slider(_ label: String, top: CGFloat, value: CGFloat) {
            text(label, top: top, size: 5.5, dim: 0.6, in: sliders)
            let track = CALayer()
            let x0: CGFloat = 49, x1 = width - 8, y = height - top - 5
            track.frame = CGRect(x: x0, y: y - 0.75, width: x1 - x0, height: 1.5)
            track.cornerRadius = 0.75
            sliders.addSublayer(track)
            sliderTracks.append(track)
            let dot = CAShapeLayer()
            let cx = x0 + (x1 - x0) * value
            dot.path = CGPath(ellipseIn: CGRect(x: cx - 2.6, y: y - 2.6, width: 5.2, height: 5.2), transform: nil)
            dot.fillColor = NSColor.white.cgColor
            dot.shadowColor = NSColor.black.cgColor
            dot.shadowOpacity = 0.3
            dot.shadowRadius = 0.5
            dot.shadowOffset = .zero
            sliders.addSublayer(dot)
        }

        text("Enable", x: 7, top: 4, bold: true)
        let peekKnob = switchTrack(peekSwitch, top: 4, size: CGSize(width: 14, height: 8))
        knob(CAShapeLayer(), in: peekKnob.offsetBy(dx: Self.switchTravel, dy: 0))

        text("Ring Light", x: 7, top: GuideLayout.ringRowTop, bold: true)
        let ringKnobFrame = switchTrack(ringSwitchOff, top: GuideLayout.ringRowTop, size: CGSize(width: 14, height: 8))
        _ = switchTrack(ringSwitchOn, top: GuideLayout.ringRowTop, size: CGSize(width: 14, height: 8))
        knob(ringKnob, in: ringKnobFrame)
        slider("Warmth", top: 26, value: 0.55)
        slider("Brightness", top: 36, value: 0.25)
        slider("Dim Screen", top: 46, value: 0)
        menuLayer.addSublayer(sliders)
        separator(top: 58)

        text("Settings", top: 60.5, size: 5.5, bold: true, dim: 0.55)
        text("Pin", top: 70.5)
        text("Show Guide Lines", top: 80.5)
        text("Enable at Login", top: 90.5)
        text("Reset Card Position", top: 100.5)
        text("Adjust Hover Area…", top: 110.5)
        separator(top: 122)

        text("Tutorial", top: 124.5)
        text("Show Snapshots Folder", top: 134.5)
        separator(top: 146)

        text("Lifetime peeks: 1,284", top: 148.5, dim: 0.45)
        separator(top: 160)
        text("Quit", top: 162.5)
        text("⌘Q", top: 162.5, dim: 0.5, right: true)
    }

    // MARK: Light and dark

    private var isDark: Bool { effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua }
    private var menuTextColor: CGColor = NSColor.black.cgColor

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyColors()
    }

    private func applyColors() {
        let dark = isDark
        func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
            CGColor(srgbRed: r, green: g, blue: b, alpha: a)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // A black screen in both modes, so the menu bar on it is always light on dark.
        wallpaper.colors = [rgb(0.03, 0.03, 0.035), rgb(0.03, 0.03, 0.035)]
        base.fillColor = dark ? rgb(0.3, 0.31, 0.33) : rgb(0.82, 0.83, 0.85)
        lip.fillColor = dark ? rgb(0.2, 0.2, 0.22) : rgb(0.66, 0.67, 0.7)
        bezel.fillColor = rgb(0.06, 0.06, 0.07)
        bezel.strokeColor = dark ? rgb(0.35, 0.36, 0.38) : rgb(0.7, 0.71, 0.74)
        bezel.lineWidth = 1.5
        menuBar.backgroundColor = rgb(0, 0, 0, 0.3)
        menuBarItems.fillColor = rgb(1, 1, 1, 0.85)
        peekIconLayer.contents = NSImage(systemSymbolName: "camera.aperture", accessibilityDescription: nil)
            .map { Drawing.tinted($0, .white) }
        menuLayer.backgroundColor = dark ? rgb(0.17, 0.17, 0.19, 0.97) : rgb(0.97, 0.97, 0.98, 0.97)
        menuLayer.borderColor = dark ? rgb(1, 1, 1, 0.12) : rgb(0, 0, 0, 0.1)
        menuTextColor = dark ? rgb(1, 1, 1, 0.9) : rgb(0, 0, 0, 0.85)
        for t in menuTexts { t.foregroundColor = menuTextColor }
        for line in menuSeparators { line.backgroundColor = dark ? rgb(1, 1, 1, 0.15) : rgb(0, 0, 0, 0.12) }
        for track in sliderTracks { track.backgroundColor = dark ? rgb(1, 1, 1, 0.2) : rgb(0, 0, 0, 0.12) }
        peekSwitch.fillColor = NSColor.controlAccentColor.cgColor
        ringSwitchOn.fillColor = NSColor.controlAccentColor.cgColor
        ringSwitchOff.fillColor = dark ? rgb(1, 1, 1, 0.16) : rgb(0, 0, 0, 0.1)
        CATransaction.commit()
    }
}
