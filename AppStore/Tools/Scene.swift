import AppKit
import UniformTypeIdentifiers

/// Peek on a 14-inch MacBook Pro screen, drawn at real size in points with vector shapes and
/// text, so it's sharp at any resolution. The App Store screenshots and the README's GIFs are
/// made from it. The ring light uses the app's own style code, and the guide lines its own
/// `Aim` shape. Everything is in screen points, origin bottom-left.
struct Scene {
    static let screen = CGSize(width: 1512, height: 982)
    static let menuBar: CGFloat = 33
    static let notch = CGRect(x: 1512 / 2 - 93, y: 982 - 33, width: 186, height: 33)
    /// The menu bar's status items, right to left after the clock.
    static let statusSymbols = ["switch.2", "magnifyingglass", "battery.75percent", "wifi"]
    static let clock = "Tue Dec 16  9:41 AM"
    /// Peek's aperture icon in the menu bar, just left of the system's status items.
    static let peekIcon: CGPoint = {
        var right = screen.width - 16
        right -= (clock as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 13.5)]).width + 18
        for name in statusSymbols { right -= symbolSize(name, 14).width + 18 }
        return CGPoint(x: right - symbolSize("camera.aperture", 15).width / 2, y: screen.height - menuBar / 2)
    }()

    static func symbolSize(_ name: String, _ size: CGFloat) -> CGSize {
        NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: size, weight: .regular))?.size ?? .zero
    }
    /// The card's usual spot, just below the notch.
    static let homeCard: CGRect = {
        let w: CGFloat = 400, h = w * CardShape.aspect
        return CGRect(x: 1512 / 2 - w / 2, y: 982 - 33 - 10 - h, width: w, height: h)
    }()

    enum Cursor { case arrow, resize }

    var cursor: CGPoint?
    var cursorKind = Cursor.arrow
    var cursorAlpha: CGFloat = 1

    var card: CGRect? = nil
    var cardAlpha: CGFloat = 1
    var cardScale: CGFloat = 1
    var hover: CGFloat = 0        // pin outline and shutter showing
    var flash: CGFloat = 0
    var ghosts: [CGRect] = []     // faint outlines where the card was, for a sense of motion
    var resizeHint = false        // a diagonal two-headed arrow off the card's bottom-right corner

    var thumbnail = false
    var guide: (apex: CGPoint, alpha: CGFloat)?
    var ring: (width: CGFloat, alpha: CGFloat)?
    var menu = false
    var editor: (box: CGRect, landing: CGRect)?
    var editorAlpha: CGFloat = 1
    /// The top-right corner's notification and desktop icons, for the ring light close-up.
    var desktopItems = false
    /// Darkens the wallpaper (0 to 1), so faint things like the guide lines stand out.
    var wallpaperDim: CGFloat = 0

    // MARK: - Drawing

    /// Draw the whole screen. `ctx` is in screen points.
    func draw(in ctx: CGContext) {
        let bounds = CGRect(origin: .zero, size: Self.screen)
        // A macOS wallpaper, so the notch (true black) shows where it is.
        drawFilling(ctx, Self.wallpaper, in: bounds)
        if wallpaperDim > 0 {
            ctx.setFillColor(gray(0, wallpaperDim))
            ctx.fill(bounds)
        }
        if desktopItems { drawDesktopItems(ctx) }
        if let ring { drawRingLight(ctx, width: ring.width, alpha: ring.alpha) }
        drawMenuBar(ctx)
        if let guide, let card { drawGuide(ctx, apex: guide.apex, card: card, alpha: guide.alpha) }
        for ghost in ghosts { drawGhost(ctx, ghost) }
        if let card { drawCard(ctx, card) }
        if resizeHint, let card { drawResizeHint(ctx, card) }
        if thumbnail { drawThumbnail(ctx) }
        if menu { drawMenu(ctx) }
        if let editor, editorAlpha > 0 {
            ctx.saveGState()
            ctx.setAlpha(editorAlpha)
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            drawEditor(ctx, box: editor.box, landing: editor.landing)
            ctx.endTransparencyLayer()
            ctx.restoreGState()
        }
        if let cursor { drawCursor(ctx, at: cursor) }
    }

    // MARK: Menu bar

    private func drawMenuBar(_ ctx: CGContext) {
        let s = Self.screen, y = s.height - Self.menuBar / 2
        ctx.setFillColor(gray(0, 0.18))
        ctx.fill(CGRect(x: 0, y: s.height - Self.menuBar, width: s.width, height: Self.menuBar))
        withGraphics(ctx) {
            var x: CGFloat = 20
            x += symbol("apple.logo", size: 15, at: CGPoint(x: x, y: y), weight: .regular) + 20
            for (i, title) in ["Finder", "File", "Edit", "View", "Go", "Window", "Help"].enumerated() {
                x += text(title, size: 13.5, weight: i == 0 ? .bold : .regular, at: CGPoint(x: x, y: y)) + 20
            }
            // Status items, right to left.
            var right = s.width - 16
            right -= text(Self.clock, size: 13.5, weight: .regular, at: CGPoint(x: right, y: y), alignRight: true) + 18
            for name in Self.statusSymbols {
                right -= symbol(name, size: 14, at: CGPoint(x: right, y: y), alignRight: true) + 18
            }
            _ = symbol("camera.aperture", size: 15, at: CGPoint(x: Self.peekIcon.x, y: y), centered: true)
        }
        ctx.setFillColor(gray(0))
        ctx.addPath(CGPath(roundedRect: Self.notch.insetBy(dx: 0, dy: -12).offsetBy(dx: 0, dy: 12),
                           cornerWidth: 11, cornerHeight: 11, transform: nil))
        ctx.fillPath()
    }

    // MARK: Card

    private func drawCard(_ ctx: CGContext, _ rect: CGRect) {
        guard cardAlpha > 0 else { return }
        let r = scaled(rect, cardScale, anchorTop: true)
        let shape = CGPath(roundedRect: r, cornerWidth: CardShape.cornerRadius, cornerHeight: CardShape.cornerRadius, transform: nil)
        ctx.saveGState()
        ctx.setAlpha(cardAlpha)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 34, color: gray(0, 0.6))
        ctx.addPath(shape)
        ctx.setFillColor(gray(0.1))
        ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip()
        drawPhoto(ctx, in: r)
        if flash > 0 {
            ctx.setFillColor(gray(1, flash))
            ctx.fill(r)
        }
        ctx.restoreGState()
        ctx.addPath(shape)
        ctx.setStrokeColor(gray(1, 0.18))
        ctx.setLineWidth(1)
        ctx.strokePath()
        if hover > 0 { drawControls(ctx, card: r) }
        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }

    /// The pin (top-right) and shutter (bottom-right), as the card draws them.
    private func drawControls(_ ctx: CGContext, card r: CGRect) {
        ctx.saveGState()
        ctx.setAlpha(hover)
        ctx.setShadow(offset: CGSize(width: 0, height: -0.5), blur: 5, color: gray(0, 0.55))
        let pin = CGRect(x: r.maxX - 10 - 22, y: r.maxY - 10 - 22, width: 22, height: 22)
        ctx.addPath(Drawing.pinPath(in: pin, filled: false))
        ctx.setStrokeColor(gray(1))
        ctx.setLineWidth(2 * 22 / 24)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        let shutter = CGRect(x: r.maxX - 8 - 28, y: r.minY + 8, width: 28, height: 28)
        ctx.addEllipse(in: shutter.insetBy(dx: 1.25, dy: 1.25))
        ctx.setLineWidth(2.5)
        ctx.strokePath()
        ctx.addEllipse(in: shutter.insetBy(dx: 5, dy: 5))
        ctx.setFillColor(gray(1, 0.92))
        ctx.fillPath()
        ctx.restoreGState()
    }

    private func drawGhost(_ ctx: CGContext, _ r: CGRect) {
        ctx.addPath(CGPath(roundedRect: r, cornerWidth: CardShape.cornerRadius, cornerHeight: CardShape.cornerRadius, transform: nil))
        ctx.setStrokeColor(gray(1, 0.22))
        ctx.setLineWidth(1.5)
        ctx.setLineDash(phase: 0, lengths: [6, 5])
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])
    }

    /// A two-headed arrow on the diagonal past the card's bottom-right corner: drag here to resize.
    private func drawResizeHint(_ ctx: CGContext, _ r: CGRect) {
        let a = CGPoint(x: r.maxX + 22, y: r.minY - 22), b = CGPoint(x: r.maxX + 78, y: r.minY - 78)
        let head: CGFloat = 15
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -1), blur: 6, color: gray(0, 0.6))
        ctx.setStrokeColor(gray(1, 0.95))
        ctx.setLineWidth(5.5)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.move(to: a)
        ctx.addLine(to: b)
        let d = CGPoint(x: (b.x - a.x) / hypot(b.x - a.x, b.y - a.y), y: (b.y - a.y) / hypot(b.x - a.x, b.y - a.y))
        for (tip, dir) in [(a, CGPoint(x: -d.x, y: -d.y)), (b, d)] {
            for turn in [CGFloat.pi * 0.8, -CGFloat.pi * 0.8] {
                let c = cos(turn), s = sin(turn)
                ctx.move(to: tip)
                ctx.addLine(to: CGPoint(x: tip.x + (dir.x * c - dir.y * s) * head, y: tip.y + (dir.x * s + dir.y * c) * head))
            }
        }
        ctx.strokePath()
        ctx.restoreGState()
    }

    /// The snapshot thumbnail, bottom-right, like the system's screenshot thumbnail.
    private func drawThumbnail(_ ctx: CGContext) {
        let w: CGFloat = 180, h = w * CardShape.aspect
        let r = CGRect(x: Self.screen.width - w - 20, y: 20, width: w, height: h)
        let shape = CGPath(roundedRect: r, cornerWidth: 8, cornerHeight: 8, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 22, color: gray(0, 0.6))
        ctx.addPath(shape)
        ctx.setFillColor(gray(0.1))
        ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip()
        drawPhoto(ctx, in: r)
        ctx.restoreGState()
        ctx.addPath(shape)
        ctx.setStrokeColor(gray(1, 0.25))
        ctx.setLineWidth(1)
        ctx.strokePath()
    }

    // MARK: Guide lines

    private func drawGuide(_ ctx: CGContext, apex: CGPoint, card: CGRect, alpha: CGFloat) {
        guard alpha > 0 else { return }
        let hull = Aim.region(apex: apex, card: card)
        ctx.saveGState()
        ctx.setAlpha(alpha)
        let path = CGMutablePath()
        path.addLines(between: hull)
        path.closeSubpath()
        ctx.addPath(path)
        ctx.setFillColor(gray(1, 0.05))
        ctx.fillPath()
        ctx.addPath(path)
        ctx.setStrokeColor(gray(1, 0.55))
        ctx.setLineWidth(1.2)
        ctx.setLineJoin(.round)
        ctx.setLineDash(phase: 0, lengths: [5, 4])
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])
        ctx.addEllipse(in: CGRect(x: apex.x - 3.5, y: apex.y - 3.5, width: 7, height: 7))
        ctx.setFillColor(gray(1, 0.85))
        ctx.fillPath()
        ctx.restoreGState()
    }

    // MARK: Ring light

    private static var masks: [String: (glow: CGImage, hole: CGImage)] = [:]

    private func drawRingLight(_ ctx: CGContext, width: CGFloat, alpha: CGFloat) {
        guard alpha > 0 else { return }
        let size = CGSize(width: Self.screen.width, height: Self.screen.height - Self.menuBar)
        let bounds = CGRect(origin: .zero, size: size)
        let g = RingLightStyle.Geometry(width: width, screen: size)
        let key = "\(width)"
        if Self.masks[key] == nil {
            let reach = RingLightStyle.holeSoft
            let hole = RingLightStyle.holeMask(size: CGSize(width: (size.width + reach) * 2, height: (size.height + reach) * 2))!
            Self.masks[key] = (gray(RingLightStyle.glowMask(size: size, geometry: g, scale: 0.5)!), gray(hole))
        }
        let masks = Self.masks[key]!
        let color = RingLightStyle.color(warmth: 0.55)
        ctx.saveGState()
        ctx.setAlpha(alpha)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        if let cursor, cursorAlpha > 0 {
            let reach = RingLightStyle.holeSoft, o = RingLightStyle.holeOffset
            let p = CGPoint(x: min(max(cursor.x + o.x, -reach), size.width + reach),
                            y: min(max(cursor.y + o.y, -reach), size.height + reach))
            ctx.clip(to: CGRect(x: p.x - size.width - reach, y: p.y - size.height - reach,
                                width: (size.width + reach) * 2, height: (size.height + reach) * 2), mask: masks.hole)
        }
        ctx.saveGState()
        ctx.clip(to: bounds, mask: masks.glow)
        ctx.setFillColor(color)
        ctx.fill(bounds)
        ctx.restoreGState()
        ctx.addPath(g.band(in: size))
        ctx.setFillColor(RingLightStyle.hot(color))
        ctx.fillPath(using: .evenOdd)
        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }

    // MARK: Menu

    /// Peek's menu, dropped down from its icon, with the Ring Light on.
    static let menuFrame: CGRect = {
        let w: CGFloat = 262, h: CGFloat = 410
        return CGRect(x: peekIcon.x - 14, y: screen.height - menuBar - 4 - h, width: w, height: h)
    }()
    /// The Ring Light switch, for pointing at.
    static var ringSwitch: CGPoint { CGPoint(x: menuFrame.maxX - 30, y: menuFrame.maxY - 5 - 32 - 13) }

    private func drawMenu(_ ctx: CGContext) {
        let f = Self.menuFrame
        let shape = CGPath(roundedRect: f, cornerWidth: 10, cornerHeight: 10, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 40, color: gray(0, 0.55))
        ctx.addPath(shape)
        ctx.setFillColor(CGColor(srgbRed: 0.16, green: 0.16, blue: 0.17, alpha: 0.98))
        ctx.fillPath()
        ctx.restoreGState()
        ctx.addPath(shape)
        ctx.setStrokeColor(gray(1, 0.14))
        ctx.setLineWidth(1)
        ctx.strokePath()

        var top = f.maxY - 5
        func row(_ height: CGFloat) -> CGFloat {  // the row's vertical center
            defer { top -= height }
            return top - height / 2
        }
        func separator() {
            let y = row(11)
            ctx.setFillColor(gray(1, 0.14))
            ctx.fill(CGRect(x: f.minX + 12, y: y, width: f.width - 24, height: 1))
        }
        withGraphics(ctx) {
            let left = f.minX + 14, inset = f.minX + 24
            var y = row(32)
            _ = text("Enable", size: 13, weight: .semibold, at: CGPoint(x: left, y: y))
            menuSwitch(ctx, on: 1, center: CGPoint(x: f.maxX - 30, y: y))
            y = row(26)
            _ = text("Ring Light", size: 13, weight: .semibold, at: CGPoint(x: left, y: y))
            menuSwitch(ctx, on: 1, center: CGPoint(x: f.maxX - 30, y: y))
            for (title, value) in [("Warmth", 0.55), ("Brightness", 0.25), ("Dim Screen", 0.0)] as [(String, CGFloat)] {
                y = row(26)
                _ = text(title, size: 12, weight: .regular, at: CGPoint(x: inset, y: y), color: gray(1, 0.55))
                slider(ctx, from: f.minX + 104, to: f.maxX - 14, y: y, value: value)
            }
            separator()
            _ = text("Settings", size: 11, weight: .semibold, at: CGPoint(x: inset, y: row(22)), color: gray(1, 0.45))
            for title in ["Pin", "Show Guide Lines", "Enable at Login", "Reset Card Position", "Adjust Hover Area…"] {
                _ = text(title, size: 13, weight: .regular, at: CGPoint(x: inset, y: row(22)))
            }
            separator()
            for title in ["Tutorial", "Show Snapshots Folder"] {
                _ = text(title, size: 13, weight: .regular, at: CGPoint(x: inset, y: row(22)))
            }
            separator()
            _ = text("Lifetime peeks: 1,284", size: 13, weight: .regular, at: CGPoint(x: inset, y: row(22)), color: gray(1, 0.35))
            separator()
            y = row(22)
            _ = text("Quit", size: 13, weight: .regular, at: CGPoint(x: inset, y: y))
            _ = text("⌘Q", size: 13, weight: .regular, at: CGPoint(x: f.maxX - 16, y: y), color: gray(1, 0.45), alignRight: true)
        }
    }

    private func menuSwitch(_ ctx: CGContext, on: CGFloat, center c: CGPoint) {
        let track = CGRect(x: c.x - 16, y: c.y - 9, width: 32, height: 18)
        ctx.addPath(CGPath(roundedRect: track, cornerWidth: 9, cornerHeight: 9, transform: nil))
        ctx.setFillColor(NSColor.systemBlue.usingColorSpace(.sRGB)!.cgColor)
        ctx.fillPath()
        let side: CGFloat = 15
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -0.5), blur: 1.5, color: gray(0, 0.3))
        ctx.addEllipse(in: CGRect(x: track.maxX - 1.5 - side, y: c.y - side / 2, width: side, height: side))
        ctx.setFillColor(gray(1))
        ctx.fillPath()
        ctx.restoreGState()
    }

    private func slider(_ ctx: CGContext, from x0: CGFloat, to x1: CGFloat, y: CGFloat, value: CGFloat) {
        ctx.addPath(CGPath(roundedRect: CGRect(x: x0, y: y - 2, width: x1 - x0, height: 4), cornerWidth: 2, cornerHeight: 2, transform: nil))
        ctx.setFillColor(gray(1, 0.2))
        ctx.fillPath()
        let x = x0 + 7 + (x1 - x0 - 14) * value
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -0.5), blur: 2, color: gray(0, 0.4))
        ctx.addEllipse(in: CGRect(x: x - 7, y: y - 7, width: 14, height: 14))
        ctx.setFillColor(gray(0.96))
        ctx.fillPath()
        ctx.restoreGState()
    }

    // MARK: Hover area editor

    private func drawEditor(_ ctx: CGContext, box: CGRect, landing: CGRect) {
        let s = CGRect(origin: .zero, size: Self.screen)
        let blue = NSColor.systemBlue.usingColorSpace(.sRGB)!
        let band = CGMutablePath()
        band.addRect(s)
        band.addRect(s.insetBy(dx: 80, dy: 80))
        ctx.addPath(band)
        ctx.setFillColor(blue.withAlphaComponent(0.26).cgColor)
        ctx.fillPath(using: .evenOdd)
        ctx.saveGState()
        ctx.addPath(band)
        ctx.clip(using: .evenOdd)
        let grid = CGMutablePath()
        for x in stride(from: CGFloat(0), through: s.width, by: 20) { grid.move(to: CGPoint(x: x, y: 0)); grid.addLine(to: CGPoint(x: x, y: s.height)) }
        for y in stride(from: CGFloat(0), through: s.height, by: 20) { grid.move(to: CGPoint(x: 0, y: y)); grid.addLine(to: CGPoint(x: s.width, y: y)) }
        ctx.addPath(grid)
        ctx.setStrokeColor(blue.withAlphaComponent(0.3).cgColor)
        ctx.setLineWidth(0.5)
        ctx.strokePath()
        ctx.restoreGState()
        ctx.addRect(s.insetBy(dx: 80, dy: 80))
        ctx.setStrokeColor(blue.withAlphaComponent(0.45).cgColor)
        ctx.setLineWidth(1)
        ctx.strokePath()

        func dashed(_ r: CGRect, width: CGFloat, color: CGColor, fill: CGColor?) {
            let path = CGPath(roundedRect: r.insetBy(dx: 1, dy: 1), cornerWidth: 8, cornerHeight: 8, transform: nil)
            if let fill {
                ctx.saveGState()
                ctx.setShadow(offset: .zero, blur: 18, color: blue.withAlphaComponent(0.9).cgColor)
                ctx.addPath(path)
                ctx.setFillColor(fill)
                ctx.fillPath()
                ctx.restoreGState()
            }
            ctx.addPath(path)
            ctx.setStrokeColor(color)
            ctx.setLineWidth(width)
            ctx.setLineDash(phase: 0, lengths: [7, 4])
            ctx.strokePath()
            ctx.setLineDash(phase: 0, lengths: [])
        }
        dashed(landing, width: 2, color: blue.withAlphaComponent(0.6).cgColor, fill: nil)
        dashed(box, width: 3, color: blue.cgColor, fill: blue.withAlphaComponent(0.55).cgColor)

        // The instructions panel, below the middle of the screen.
        let hud = CGRect(x: s.midX - 200, y: s.midY - 60 - 122, width: 400, height: 122)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: gray(0, 0.5))
        ctx.addPath(CGPath(roundedRect: hud, cornerWidth: 14, cornerHeight: 14, transform: nil))
        ctx.setFillColor(CGColor(srgbRed: 0.17, green: 0.17, blue: 0.18, alpha: 0.96))
        ctx.fillPath()
        ctx.restoreGState()
        withGraphics(ctx) {
            _ = text("Adjust the hover area", size: 15, weight: .semibold, at: CGPoint(x: hud.minX + 18, y: hud.maxY - 26))
            _ = text("Drag the blue box to any edge of the screen.", size: 13, weight: .regular,
                     at: CGPoint(x: hud.minX + 18, y: hud.maxY - 50), color: gray(1, 0.55))
            let y = hud.minY + 28
            button(ctx, "Use Notch", left: hud.minX + 18, y: y, primary: false)
            let saveWidth = button(ctx, "Save", right: hud.maxX - 18, y: y, primary: true)
            _ = button(ctx, "Cancel", right: hud.maxX - 18 - saveWidth - 8, y: y, primary: false)
        }
    }

    @discardableResult
    private func button(_ ctx: CGContext, _ title: String, left: CGFloat? = nil, right: CGFloat? = nil,
                        y: CGFloat, primary: Bool) -> CGFloat {
        let font = NSFont.systemFont(ofSize: 13, weight: .regular)
        let width = (title as NSString).size(withAttributes: [.font: font]).width + 24
        let x = left ?? (right! - width)
        let r = CGRect(x: x, y: y - 11, width: width, height: 22)
        ctx.addPath(CGPath(roundedRect: r, cornerWidth: 6, cornerHeight: 6, transform: nil))
        ctx.setFillColor(primary ? NSColor.systemBlue.usingColorSpace(.sRGB)!.cgColor : gray(1, 0.16))
        ctx.fillPath()
        _ = text(title, size: 13, weight: .regular, at: CGPoint(x: r.midX, y: y), centered: true)
        return width
    }

    // MARK: Desktop items (ring light close-up)

    /// A Messages notification and three desktop icons, drawn with the system's own icons and
    /// the look of macOS notifications.
    private func drawDesktopItems(_ ctx: CGContext) {
        let s = Self.screen
        let top = s.height - Self.menuBar
        let banner = CGRect(x: s.width - 14 - 350, y: top - 10 - 68, width: 350, height: 68)
        let shape = CGPath(roundedRect: banner, cornerWidth: 18, cornerHeight: 18, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 22, color: gray(0, 0.45))
        ctx.addPath(shape)
        ctx.setFillColor(CGColor(srgbRed: 0.2, green: 0.2, blue: 0.21, alpha: 0.96))
        ctx.fillPath()
        ctx.restoreGState()
        ctx.addPath(shape)
        ctx.setStrokeColor(gray(1, 0.12))
        ctx.setLineWidth(0.75)
        ctx.strokePath()
        withGraphics(ctx) {
            let messages = NSWorkspace.shared.icon(forFile: "/System/Applications/Messages.app")
            messages.draw(in: CGRect(x: banner.minX + 10, y: banner.midY - 20, width: 40, height: 40))
            _ = text("Sam", size: 13, weight: .semibold, at: CGPoint(x: banner.minX + 60, y: banner.midY + 10))
            _ = text("Call in 5? Bring the slides", size: 13, weight: .regular,
                     at: CGPoint(x: banner.minX + 60, y: banner.midY - 9), color: gray(1, 0.85))
            _ = text("now", size: 12, weight: .regular, at: CGPoint(x: banner.maxX - 14, y: banner.midY + 10),
                     color: gray(1, 0.5), alignRight: true)

            let icons: [(NSImage, String)] = [
                (NSWorkspace.shared.icon(for: .folder), "Projects"),
                (NSWorkspace.shared.icon(for: .plainText), "Notes.txt"),
                (NSWorkspace.shared.icon(for: .png), "Peek Photo.png"),
            ]
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.8)
            shadow.shadowBlurRadius = 3
            shadow.shadowOffset = NSSize(width: 0, height: -1)
            for (i, item) in icons.enumerated() {
                let c = CGPoint(x: s.width - 58, y: top - 140 - CGFloat(i) * 104)
                item.0.draw(in: CGRect(x: c.x - 32, y: c.y - 24, width: 64, height: 64))
                let label = NSAttributedString(string: item.1, attributes: [
                    .font: NSFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor.white, .shadow: shadow,
                ])
                let w = label.size().width
                label.draw(at: CGPoint(x: c.x - w / 2, y: c.y - 44))
            }
        }
    }

    // MARK: Cursor

    private func drawCursor(_ ctx: CGContext, at p: CGPoint) {
        guard cursorAlpha > 0 else { return }
        ctx.saveGState()
        ctx.setAlpha(cursorAlpha)
        withGraphics(ctx) {
            switch cursorKind {
            case .arrow:
                let arrow = NSCursor.arrow
                let size = arrow.image.size, spot = arrow.hotSpot
                arrow.image.draw(in: CGRect(x: p.x - spot.x, y: p.y - (size.height - spot.y), width: size.width, height: size.height))
            case .resize:
                if let image = Drawing.outlinedSymbol("arrow.up.left.and.arrow.down.right", pointSize: 13, canvas: 22) {
                    image.draw(in: CGRect(x: p.x - 11, y: p.y - 11, width: 22, height: 22))
                }
            }
        }
        ctx.restoreGState()
    }

    // MARK: - Helpers

    static let photo: CGImage = {
        NSImage(contentsOfFile: "Resources/Assets.xcassets/Portrait.imageset/portrait.jpg")!
            .cgImage(forProposedRect: nil, context: nil, hints: nil)!
    }()

    /// macOS Catalina's wallpaper at sunset: the purple-and-pink dusk frame (the first of eight)
    /// of the "Catalina" dynamic wallpaper, full size (6016 × 6016). It's Apple's, so it isn't in
    /// the repo: get the dynamic wallpaper (pick it in System Settings › Wallpaper, or unzip its
    /// download from Apple's update server), save its first frame as AppStore/Wallpaper/Catalina.jpg.
    static let wallpaper: CGImage = {
        let path = "AppStore/Wallpaper/Catalina.jpg"
        guard let image = NSImage(contentsOfFile: path)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            fatalError("Missing \(path): see the comment on Scene.wallpaper.")
        }
        return image
    }()

    private func drawPhoto(_ ctx: CGContext, in r: CGRect) {
        drawFilling(ctx, Self.photo, in: r)
    }

    /// The image scaled to cover `r`, centered, cropping whatever overflows.
    private func drawFilling(_ ctx: CGContext, _ p: CGImage, in r: CGRect) {
        let fill = max(r.width / CGFloat(p.width), r.height / CGFloat(p.height))
        let w = CGFloat(p.width) * fill, h = CGFloat(p.height) * fill
        ctx.saveGState()
        ctx.clip(to: r)
        ctx.interpolationQuality = .high
        ctx.draw(p, in: CGRect(x: r.midX - w / 2, y: r.midY - h / 2, width: w, height: h))
        ctx.restoreGState()
    }

    private func scaled(_ r: CGRect, _ s: CGFloat, anchorTop: Bool) -> CGRect {
        guard s != 1 else { return r }
        let w = r.width * s, h = r.height * s
        return CGRect(x: r.midX - w / 2, y: anchorTop ? r.maxY - h : r.midY - h / 2, width: w, height: h)
    }

    private func withGraphics(_ ctx: CGContext, _ body: () -> Void) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        body()
        NSGraphicsContext.restoreGraphicsState()
    }

    /// Draws text with its capital letters vertically centered on `p.y`; returns its width.
    private func text(_ string: String, size: CGFloat, weight: NSFont.Weight, at p: CGPoint,
                      color: CGColor = CGColor(gray: 1, alpha: 0.95), alignRight: Bool = false, centered: Bool = false) -> CGFloat {
        let font = NSFont.systemFont(ofSize: size, weight: weight)
        let s = NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: NSColor(cgColor: color)!])
        let w = s.size().width
        let x = centered ? p.x - w / 2 : alignRight ? p.x - w : p.x
        // draw(at:) places the bottom of the descenders, not the baseline, at the point.
        s.draw(at: CGPoint(x: x, y: p.y - font.capHeight / 2 + font.descender))
        return w
    }

    /// Draws an SF Symbol with its visible shape (not its padding) centered on `p.y`; returns its width.
    private func symbol(_ name: String, size: CGFloat, at p: CGPoint, weight: NSFont.Weight = .regular,
                        alignRight: Bool = false, centered: Bool = false, color: NSColor = .white) -> CGFloat {
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: size, weight: weight)) else { return 0 }
        let tinted = Drawing.tinted(image, color)
        let s = tinted.size
        let glyph = Self.ink(of: tinted)
        let x = centered ? p.x - glyph.midX : alignRight ? p.x - s.width : p.x
        tinted.draw(in: CGRect(x: x, y: p.y - glyph.midY, width: s.width, height: s.height))
        return s.width
    }
}

extension Scene {
    /// Where an image's visible pixels are, in its own points, so it can be centered by its shape.
    static func ink(of image: NSImage) -> CGRect {
        let scale: CGFloat = 4
        let w = Int(image.size.width * scale), h = Int(image.size.height * scale)
        guard w > 0, h > 0, let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            return CGRect(origin: .zero, size: image.size)
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        image.draw(in: CGRect(x: 0, y: 0, width: w, height: h))
        NSGraphicsContext.restoreGraphicsState()
        let data = ctx.data!.assumingMemoryBound(to: UInt8.self)
        var minX = w, maxX = -1, minY = h, maxY = -1
        for row in 0..<h { for col in 0..<w where data[(row * w + col) * 4 + 3] > 40 {
            minX = min(minX, col); maxX = max(maxX, col)
            let y = h - 1 - row  // the bitmap's rows run top to bottom
            minY = min(minY, y); maxY = max(maxY, y)
        } }
        guard maxX >= 0 else { return CGRect(origin: .zero, size: image.size) }
        return CGRect(x: CGFloat(minX) / scale, y: CGFloat(minY) / scale,
                      width: CGFloat(maxX - minX + 1) / scale, height: CGFloat(maxY - minY + 1) / scale)
    }
}

private func gray(_ white: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: white, green: white, blue: white, alpha: alpha)
}

/// An alpha-only mask as a grayscale image with the same values, for `CGContext.clip(to:mask:)`.
private func gray(_ mask: CGImage) -> CGImage {
    CGImage(width: mask.width, height: mask.height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: mask.bytesPerRow,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: mask.dataProvider!, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
}

/// Timeline helpers for the GIFs.
enum Motion {
    /// 0 before `a`, 1 after `b`, eased in between.
    static func ramp(_ t: Double, _ a: Double, _ b: Double) -> CGFloat {
        smoothstep(CGFloat((t - a) / (b - a)))
    }

    /// Glides between keyframes (time, point), easing each leg.
    static func track(_ t: Double, _ keys: [(Double, CGPoint)]) -> CGPoint {
        guard let first = keys.first else { return .zero }
        if t <= first.0 { return first.1 }
        for (a, b) in zip(keys, keys.dropFirst()) where t <= b.0 {
            let k = smoothstep(CGFloat((t - a.0) / max(b.0 - a.0, 0.0001)))
            return CGPoint(x: a.1.x + (b.1.x - a.1.x) * k, y: a.1.y + (b.1.y - a.1.y) * k)
        }
        return keys.last!.1
    }
}

/// A 14-inch MacBook Pro in space black, drawn around a screen.
enum Device {
    /// The laptop's outline for a screen drawn in `screen` (pixels). Returns the full device bounds.
    static func draw(_ ctx: CGContext, screen: CGRect, content: (CGContext) -> Void) {
        let w = screen.width
        let bezelSide = w * 0.0135, bezelTop = w * 0.016, bezelBottom = w * 0.019
        let lid = CGRect(x: screen.minX - bezelSide, y: screen.minY - bezelBottom,
                         width: w + bezelSide * 2, height: screen.height + bezelTop + bezelBottom)
        let lidRadius = w * 0.028
        // Floor shadow.
        ctx.saveGState()
        let base = CGRect(x: lid.midX - lid.width * 0.565, y: lid.minY - w * 0.024, width: lid.width * 1.13, height: w * 0.024)
        ctx.setShadow(offset: CGSize(width: 0, height: -w * 0.012), blur: w * 0.04, color: gray(0, 0.9))
        ctx.addPath(CGPath(roundedRect: base, cornerWidth: base.height / 2, cornerHeight: base.height / 2, transform: nil))
        ctx.setFillColor(gray(0.1))
        ctx.fillPath()
        ctx.restoreGState()
        // Lid: a thin metal rim around the glass.
        let lidPath = CGPath(roundedRect: lid, cornerWidth: lidRadius, cornerHeight: lidRadius, transform: nil)
        ctx.saveGState()
        ctx.addPath(lidPath)
        ctx.clip()
        let rim = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                             colors: [gray(0.36), gray(0.16), gray(0.22)] as CFArray, locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(rim, start: CGPoint(x: 0, y: lid.maxY), end: CGPoint(x: 0, y: lid.minY), options: [])
        ctx.restoreGState()
        let glass = lid.insetBy(dx: w * 0.0022, dy: w * 0.0022)
        ctx.addPath(CGPath(roundedRect: glass, cornerWidth: lidRadius * 0.92, cornerHeight: lidRadius * 0.92, transform: nil))
        ctx.setFillColor(gray(0.02))
        ctx.fillPath()
        // The screen.
        ctx.saveGState()
        let screenRadius = w * 0.0105
        let screenPath = CGMutablePath()
        screenPath.addRoundedRect(in: screen, cornerWidth: screenRadius, cornerHeight: screenRadius)
        ctx.addPath(screenPath)
        ctx.clip()
        ctx.translateBy(x: screen.minX, y: screen.minY)
        ctx.scaleBy(x: screen.width / Scene.screen.width, y: screen.height / Scene.screen.height)
        content(ctx)
        ctx.restoreGState()
        // A faint sheen across the glass.
        ctx.saveGState()
        ctx.addPath(CGPath(roundedRect: glass, cornerWidth: lidRadius * 0.92, cornerHeight: lidRadius * 0.92, transform: nil))
        ctx.clip()
        let sheen = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                               colors: [gray(1, 0.11), gray(1, 0.03), gray(1, 0)] as CFArray, locations: [0, 0.45, 1])!
        ctx.drawLinearGradient(sheen, start: CGPoint(x: glass.minX, y: glass.maxY), end: CGPoint(x: glass.midX, y: glass.midY), options: [])
        ctx.restoreGState()
        // Base: the bottom case, wider than the lid, with the thumb scoop.
        let deck = CGRect(x: lid.midX - lid.width * 0.565, y: lid.minY - w * 0.022, width: lid.width * 1.13, height: w * 0.022)
        let deckPath = CGMutablePath()
        deckPath.addRoundedRect(in: deck, cornerWidth: deck.height * 0.5, cornerHeight: deck.height * 0.5)
        ctx.saveGState()
        ctx.addPath(deckPath)
        ctx.clip()
        let metal = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                               colors: [gray(0.42), gray(0.24), gray(0.12)] as CFArray, locations: [0, 0.35, 1])!
        ctx.drawLinearGradient(metal, start: CGPoint(x: 0, y: deck.maxY), end: CGPoint(x: 0, y: deck.minY), options: [])
        let scoop = CGRect(x: deck.midX - w * 0.075, y: deck.maxY - deck.height * 0.42, width: w * 0.15, height: deck.height * 0.84)
        ctx.addPath(CGPath(roundedRect: scoop, cornerWidth: deck.height * 0.4, cornerHeight: deck.height * 0.4, transform: nil))
        ctx.setFillColor(gray(0.14))
        ctx.fillPath()
        ctx.restoreGState()
        ctx.setFillColor(gray(0.08))
        ctx.fill(CGRect(x: lid.minX + lidRadius, y: lid.minY - 1, width: lid.width - lidRadius * 2, height: 2))
    }
}
