import AppKit

/// Renders the Mac App Store screenshots (2880 × 1800) from `Scene`: Peek's real interface on a
/// drawn MacBook, on a black stage with a headline. From the project folder:
///   swiftc -parse-as-library $(ls Sources/**/*.swift | grep -v App/main.swift) AppStore/Tools/Scene.swift \
///     AppStore/Tools/make-screenshots.swift -o /tmp/make-screenshots && /tmp/make-screenshots
@main
enum MakeScreenshots {
    static let size = CGSize(width: 2880, height: 1800)

    static func main() throws {
        _ = NSApplication.shared
        let folder = URL(fileURLWithPath: "AppStore/Screenshots", isDirectory: true)
        let home = Scene.homeCard
        let shots: [(String, String, String, (CGContext) -> Void)] = [
            ("1-mirror", "A mirror, right behind your notch.", "Hover the notch to see yourself. Move away and it's gone.", { ctx in
                laptop(ctx, Scene(cursor: CGPoint(x: Scene.notch.midX + 8, y: Scene.notch.midY + 2), card: home))
            }),
            ("2-move", "Put it anywhere. Size it your way.", "Drag the card anywhere and resize it from any corner.", { ctx in
                // Moved and made bigger; the outline is where it started, at its starting size.
                let card = CGRect(x: 230, y: 250, width: 600, height: 375)
                laptop(ctx, Scene(card: card, hover: 1, ghosts: [home], resizeHint: true))
            }),
            ("3-snapshot", "Snap a photo in one click.", "", { ctx in
                keycapLine(ctx)
                laptop(ctx, Scene(cursor: CGPoint(x: home.maxX - 22, y: home.minY + 22), card: home, hover: 1, flash: 0.45, thumbnail: true))
            }),
            ("4-hover-area", "Open it from any edge.", "", { ctx in
                let landing = HoverArea.rect(edge: .right, position: 0.62, in: CGRect(origin: .zero, size: Scene.screen))
                let box = CGRect(x: 1340, y: landing.minY + 30, width: landing.width, height: landing.height)
                laptop(ctx, Scene(cursor: CGPoint(x: box.midX + 4, y: box.midY - 6), editor: (box, landing)))
            }),
            ("5-ring-light", "Light your face with a ring light.", "", { ctx in
                laptop(ctx, Scene(card: home, ring: (0.45, 1)))
            }),
        ]
        for (file, headline, subhead, picture) in shots {
            let ctx = canvas()
            stage(ctx)
            text(ctx, headline, size: 112, weight: .semibold, color: gray(0.97), centerX: size.width / 2, y: size.height - 215, kern: -1.6)
            if !subhead.isEmpty {
                text(ctx, subhead, size: 46, weight: .regular, color: gray(0.62), centerX: size.width / 2, y: size.height - 318)
            }
            picture(ctx)
            let data = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
            try data.write(to: folder.appendingPathComponent(file + ".png"))
        }
        print("Wrote \(shots.count) screenshots to AppStore/Screenshots.")
    }

    // MARK: - Layouts

    /// The whole laptop, below the headline.
    static func laptop(_ ctx: CGContext, _ scene: Scene) {
        let width: CGFloat = 1840
        let screen = CGRect(x: size.width / 2 - width / 2, y: 140, width: width, height: width * Scene.screen.height / Scene.screen.width)
        Device.draw(ctx, screen: screen) { scene.draw(in: $0) }
    }

    /// A close-up of part of the screen, in a large rounded frame.
    static func closeUp(_ ctx: CGContext, _ scene: Scene, region: CGRect) {
        let width: CGFloat = 2240, height = width * region.height / region.width
        let frame = CGRect(x: size.width / 2 - width / 2, y: 110, width: width, height: height)
        let shape = CGPath(roundedRect: frame, cornerWidth: 56, cornerHeight: 56, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -24), blur: 90, color: gray(0, 0.9))
        ctx.addPath(shape)
        ctx.setFillColor(gray(0.02))
        ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip()
        ctx.translateBy(x: frame.minX, y: frame.minY)
        ctx.scaleBy(x: width / region.width, y: height / region.height)
        ctx.translateBy(x: -region.minX, y: -region.minY)
        scene.draw(in: ctx)
        ctx.restoreGState()
        ctx.addPath(shape)
        ctx.setStrokeColor(gray(1, 0.14))
        ctx.setLineWidth(3)
        ctx.strokePath()
    }

    /// "Or press ⌘ ⇧ 6 from anywhere." with the keys drawn as keycaps.
    static func keycapLine(_ ctx: CGContext) {
        let y = size.height - 345  // a little lower than other subheads: the keys are taller than text
        let font = NSFont.systemFont(ofSize: 46, weight: .regular)
        let before = "Or press", after = "from anywhere."
        let keys = ["⌘", "⇧", "6"]
        let cap: CGFloat = 76, gap: CGFloat = 14, space: CGFloat = 22
        let w1 = width(before, font), w2 = width(after, font)
        let total = w1 + space + CGFloat(keys.count) * cap + CGFloat(keys.count - 1) * gap + space + w2
        var x = size.width / 2 - total / 2
        text(ctx, before, size: 46, weight: .regular, color: gray(0.62), x: x, y: y)
        x += w1 + space
        for key in keys {
            let r = CGRect(x: x, y: y - cap / 2, width: cap, height: cap)
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -3), blur: 0, color: gray(0.05))
            ctx.addPath(CGPath(roundedRect: r, cornerWidth: 14, cornerHeight: 14, transform: nil))
            ctx.setFillColor(gray(0.2))
            ctx.fillPath()
            ctx.restoreGState()
            ctx.addPath(CGPath(roundedRect: r.insetBy(dx: 1, dy: 1), cornerWidth: 13, cornerHeight: 13, transform: nil))
            ctx.setStrokeColor(gray(1, 0.16))
            ctx.setLineWidth(2)
            ctx.strokePath()
            text(ctx, key, size: 40, weight: .medium, color: gray(0.95), centerX: r.midX, y: r.midY, glyphCentered: true)
            x += cap + gap
        }
        text(ctx, after, size: 46, weight: .regular, color: gray(0.62), x: x - gap + space, y: y)
    }

    // MARK: - Drawing

    static func canvas() -> CGContext {
        CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    }

    /// Black, with a soft light falling from above.
    static func stage(_ ctx: CGContext) {
        ctx.setFillColor(gray(0))
        ctx.fill(CGRect(origin: .zero, size: size))
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let light = CGGradient(colorsSpace: space, colors: [gray(1, 0.11), gray(1, 0)] as CFArray, locations: [0, 1])!
        let top = CGPoint(x: size.width / 2, y: size.height + 300)
        ctx.drawRadialGradient(light, startCenter: top, startRadius: 0, endCenter: top, endRadius: 1900, options: [])
    }

    static func width(_ s: String, _ font: NSFont) -> CGFloat {
        (s as NSString).size(withAttributes: [.font: font]).width
    }

    /// Text centered on `centerX` (or starting at `x`), vertically centered on `y`.
    static func text(_ ctx: CGContext, _ string: String, size: CGFloat, weight: NSFont.Weight, color: CGColor,
                     centerX: CGFloat? = nil, x: CGFloat? = nil, y: CGFloat, kern: CGFloat = 0, glyphCentered: Bool = false) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        let font = NSFont.systemFont(ofSize: size, weight: weight)
        let s = NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: NSColor(cgColor: color)!, .kern: kern])
        if glyphCentered, let cx = centerX {
            // Center the ink itself, so symbols like ⌘ and ⇧ sit dead center in their keys.
            let ink = s.boundingRect(with: .zero, options: [.usesDeviceMetrics])
            s.draw(at: CGPoint(x: cx - ink.midX, y: y - ink.midY + font.descender))
        } else {
            let w = s.size().width
            s.draw(at: CGPoint(x: centerX.map { $0 - w / 2 } ?? x ?? 0, y: y - font.capHeight / 2 + font.descender))
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    static func gray(_ white: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: white, green: white, blue: white, alpha: alpha)
    }
}
