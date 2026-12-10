import AppKit

/// Renders the README's animated GIFs: two tutorial pages, and a close-up of the Ring Light
/// fading around the pointer. Needs ffmpeg (`brew install ffmpeg`), which picks a palette for each
/// GIF and dithers, so soft glows don't band. From the project folder:
///   swiftc -parse-as-library $(ls Sources/**/*.swift | grep -v App/main.swift) AppStore/Tools/make-gif.swift \
///     -o /tmp/make-gif && /tmp/make-gif
@main
enum MakeGIF {
    static let pages: [(scene: GuideScene, file: String)] = [(.hover, "hover"), (.guides, "guides")]
    static let pageScale: CGFloat = 1.6
    static let frameDelay = 0.05  // 20 frames a second

    static func main() {
        _ = NSApplication.shared
        GuideIllustration.portrait = NSImage(contentsOfFile: "Resources/Assets.xcassets/Portrait.imageset/portrait.jpg")
        let picture = GuideIllustration()
        picture.appearance = NSAppearance(named: .darkAqua)
        picture.viewDidChangeEffectiveAppearance()
        for (scene, file) in pages {
            write(file, seconds: scene.length) { time in
                picture.still(scene, at: time)
                return render(picture)
            }
        }
        let ringLight = RingLightCloseUp()
        write("ring-light", seconds: RingLightCloseUp.length) { ringLight.frame(at: $0) }
    }

    /// Renders the frames as PNGs in a temporary folder, then has ffmpeg turn them into a GIF.
    static func write(_ file: String, seconds: Double, frame: (Double) -> CGImage) {
        let frames = Int((seconds / frameDelay).rounded())
        let output = "AppStore/Screenshots/\(file).gif"
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("peek-gif-\(file)")
        try? FileManager.default.removeItem(at: folder)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for i in 0..<frames {
            let png = NSBitmapImageRep(cgImage: frame(Double(i) * frameDelay)).representation(using: .png, properties: [:])!
            try! png.write(to: folder.appendingPathComponent(String(format: "%03d.png", i)))
        }
        let ffmpeg = Process()
        ffmpeg.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        ffmpeg.arguments = ["ffmpeg", "-loglevel", "error", "-y", "-framerate", "\(Int(1 / frameDelay))",
                            "-i", folder.appendingPathComponent("%03d.png").path,
                            "-vf", "split[a][b];[a]palettegen=stats_mode=full[p];[b][p]paletteuse=dither=sierra2_4a",
                            "-loop", "0", output]
        try! ffmpeg.run()
        ffmpeg.waitUntilExit()
        try? FileManager.default.removeItem(at: folder)
        print("Wrote \(frames) frames to \(output).")
    }

    /// The drawn MacBook on the tutorial window's dark background.
    static func render(_ picture: GuideIllustration) -> CGImage {
        let size = CGSize(width: GuideLayout.size.width * pageScale, height: GuideLayout.size.height * pageScale)
        let ctx = rgbContext(size)
        ctx.setFillColor(CGColor(srgbRed: 0.14, green: 0.14, blue: 0.15, alpha: 1))
        ctx.fill(CGRect(origin: .zero, size: size))
        ctx.scaleBy(x: pageScale, y: pageScale)
        picture.layer?.render(in: ctx)
        return ctx.makeImage()!
    }

    static func rgbContext(_ size: CGSize, alpha: Bool = false) -> CGContext {
        CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                  bitmapInfo: (alpha ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue)!
    }
}

/// The top-right corner of a real-size screen with the Ring Light on, drawn with the light's own
/// style code. The pointer moves over desktop icons that sit under the light, and the light
/// fades away around it.
struct RingLightCloseUp {
    static let length = 5.0
    /// The screen below the menu bar, in points, like a 14-inch MacBook Pro.
    static let screen = CGSize(width: 1512, height: 949)
    static let menuBarHeight: CGFloat = 33
    /// The part of the screen in the GIF: its top-right corner, menu bar included.
    static let crop = CGRect(x: 1512 - 760, y: 949 + 33 - 475, width: 760, height: 475)

    let geometry = RingLightStyle.Geometry(brightness: 0.8)
    let color = RingLightStyle.color(warmth: 0.55)
    let glowMask: CGImage
    let holeMask: CGImage
    let desktop: CGImage

    init() {
        // The app uses these as layer masks; drawing here clips to them, which needs them as gray images.
        glowMask = Self.gray(RingLightStyle.glowMask(size: Self.screen, geometry: geometry, scale: 0.5)!)
        holeMask = Self.gray(RingLightStyle.holeMask(size: CGSize(width: Self.screen.width * 2, height: Self.screen.height * 2))!)
        desktop = Self.drawDesktop()
    }

    /// An alpha-only mask as a grayscale image with the same values, for `CGContext.clip(to:mask:)`.
    static func gray(_ mask: CGImage) -> CGImage {
        CGImage(width: mask.width, height: mask.height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: mask.bytesPerRow,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                provider: mask.dataProvider!, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
    }

    /// The pointer's path, in screen points (y up): onto the notification, down over the icons,
    /// and back out.
    static func pointer(at t: Double) -> CGPoint {
        let keys: [(Double, CGPoint)] = [
            (0, CGPoint(x: 1080, y: 600)), (1.0, CGPoint(x: 1300, y: 905)), (1.8, CGPoint(x: 1400, y: 900)),
            (2.6, CGPoint(x: 1452, y: 760)), (3.3, CGPoint(x: 1456, y: 640)), (4.3, CGPoint(x: 1080, y: 600)),
            (5.0, CGPoint(x: 1080, y: 600)),
        ]
        var i = 0
        while i < keys.count - 2 && t > keys[i + 1].0 { i += 1 }
        let (t0, a) = keys[i], (t1, b) = keys[i + 1]
        let k = smoothstep(CGFloat(min(max((t - t0) / (t1 - t0), 0), 1)))
        return CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k)
    }

    func frame(at t: Double) -> CGImage {
        let crop = Self.crop
        let ctx = MakeGIF.rgbContext(crop.size)
        ctx.translateBy(x: -crop.minX, y: -crop.minY)
        ctx.draw(desktop, in: CGRect(x: 0, y: 0, width: Self.screen.width, height: Self.screen.height + Self.menuBarHeight))

        // The light, below the menu bar, faded around the pointer, as `RingLight` draws it.
        let pointer = Self.pointer(at: t)
        let bounds = CGRect(origin: .zero, size: Self.screen)
        let hole = CGPoint(x: pointer.x + RingLightStyle.holeOffset.x, y: pointer.y + RingLightStyle.holeOffset.y)
        ctx.saveGState()
        ctx.clip(to: CGRect(x: hole.x - Self.screen.width, y: hole.y - Self.screen.height,
                            width: Self.screen.width * 2, height: Self.screen.height * 2), mask: holeMask)
        ctx.saveGState()
        ctx.clip(to: bounds, mask: glowMask)
        ctx.setFillColor(color.copy(alpha: geometry.glowOpacity)!)
        ctx.fill(bounds)
        ctx.restoreGState()
        ctx.addPath(geometry.path(in: Self.screen))
        ctx.setStrokeColor(RingLightStyle.hot(color))
        ctx.setLineWidth(geometry.width)
        ctx.setLineCap(.round)
        ctx.strokePath()
        ctx.restoreGState()

        // The pointer, its tip at `pointer`.
        let arrow = NSCursor.arrow
        let size = arrow.image.size, spot = arrow.hotSpot
        let graphics = NSGraphicsContext(cgContext: ctx, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics
        arrow.image.draw(in: CGRect(x: pointer.x - spot.x, y: pointer.y - (size.height - spot.y),
                                    width: size.width, height: size.height))
        NSGraphicsContext.restoreGraphicsState()
        return ctx.makeImage()!
    }

    /// A black desktop with a menu bar, a notification and desktop icons in the top-right corner,
    /// all under the light.
    static func drawDesktop() -> CGImage {
        let size = CGSize(width: screen.width, height: screen.height + menuBarHeight)
        let ctx = MakeGIF.rgbContext(size)
        ctx.setFillColor(CGColor(srgbRed: 0.03, green: 0.03, blue: 0.035, alpha: 1))
        ctx.fill(CGRect(origin: .zero, size: size))
        let graphics = NSGraphicsContext(cgContext: ctx, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics

        // Menu bar: a few status icons and the clock.
        let barY = screen.height + menuBarHeight / 2
        let symbols = ["camera.aperture", "wifi", "battery.75percent", "magnifyingglass"]
        var x: CGFloat = size.width - 150
        for name in symbols.reversed() {
            if let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: 14, weight: .regular)) {
                let tinted = Drawing.tinted(image, .white)
                let s = tinted.size
                tinted.draw(in: CGRect(x: x - s.width, y: barY - s.height / 2, width: s.width, height: s.height))
                x -= s.width + 18
            }
        }
        let clock = NSAttributedString(string: "Thu 9:41 AM", attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: NSColor.white])
        clock.draw(at: CGPoint(x: size.width - 138, y: barY - 8))

        // A notification in the top-right corner, right where the light runs.
        let banner = CGRect(x: screen.width - 16 - 344, y: screen.height - 12 - 66, width: 344, height: 66)
        ctx.addPath(CGPath(roundedRect: banner, cornerWidth: 16, cornerHeight: 16, transform: nil))
        ctx.setFillColor(CGColor(srgbRed: 0.2, green: 0.2, blue: 0.22, alpha: 1))
        ctx.fillPath()
        if let bubble = NSImage(systemSymbolName: "message.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 22, weight: .regular)) {
            let icon = CGRect(x: banner.minX + 12, y: banner.midY - 19, width: 38, height: 38)
            ctx.addPath(CGPath(roundedRect: icon, cornerWidth: 9, cornerHeight: 9, transform: nil))
            ctx.setFillColor(CGColor(srgbRed: 0.2, green: 0.8, blue: 0.35, alpha: 1))
            ctx.fillPath()
            let tinted = Drawing.tinted(bubble, .white)
            let s = tinted.size
            tinted.draw(in: CGRect(x: icon.midX - s.width / 2, y: icon.midY - s.height / 2, width: s.width, height: s.height))
        }
        NSAttributedString(string: "Sam", attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: NSColor.white,
        ]).draw(at: CGPoint(x: banner.minX + 62, y: banner.midY + 2))
        NSAttributedString(string: "Call in 5? Bring the slides", attributes: [
            .font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.white.withAlphaComponent(0.85),
        ]).draw(at: CGPoint(x: banner.minX + 62, y: banner.midY - 17))

        // Desktop icons, stacked down the right edge as macOS places them.
        let icons: [(symbol: String, color: NSColor, label: String)] = [
            ("folder.fill", NSColor(srgbRed: 0.35, green: 0.68, blue: 1, alpha: 1), "Projects"),
            ("doc.text.fill", .white, "Notes.txt"),
            ("photo.fill", NSColor(srgbRed: 0.98, green: 0.75, blue: 0.4, alpha: 1), "Peek 9.41.02 AM"),
        ]
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        for (i, icon) in icons.enumerated() {
            let center = CGPoint(x: screen.width - 62, y: screen.height - 150 - CGFloat(i) * 100)
            if let image = NSImage(systemSymbolName: icon.symbol, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: 44, weight: .regular)) {
                let tinted = Drawing.tinted(image, icon.color)
                let s = tinted.size
                tinted.draw(in: CGRect(x: center.x - s.width / 2, y: center.y - s.height / 2 + 8, width: s.width, height: s.height))
            }
            NSAttributedString(string: icon.label, attributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor.white,
                .paragraphStyle: style,
            ]).draw(in: CGRect(x: center.x - 55, y: center.y - 44, width: 110, height: 16))
        }
        NSGraphicsContext.restoreGraphicsState()
        return ctx.makeImage()!
    }
}
