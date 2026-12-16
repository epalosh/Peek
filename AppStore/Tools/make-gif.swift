import AppKit

/// Renders the README's animated GIFs at 1920 × 1080: Peek's real interface from `Scene` on the
/// drawn MacBook, on a black stage like the App Store screenshots. Needs ffmpeg (`brew install
/// ffmpeg`), which picks a palette for each GIF and dithers, so soft glows don't band.
/// From the project folder:
///   swiftc -parse-as-library $(ls Sources/**/*.swift | grep -v App/main.swift) AppStore/Tools/Scene.swift \
///     AppStore/Tools/make-gif.swift -o /tmp/make-gif && /tmp/make-gif
@main
enum MakeGIF {
    static let pixels = CGSize(width: 1920, height: 1080)
    static let frameDelay = 0.05            // 20 frames a second
    /// Where the laptop's screen sits in the frame; the rest of the laptop goes around it.
    static let screen: CGRect = {
        let w: CGFloat = 1400, h = w * Scene.screen.height / Scene.screen.width
        return CGRect(x: (1920 - w) / 2, y: 1080 - 46 - w * 0.016 - h, width: w, height: h)
    }()

    static func main() {
        _ = NSApplication.shared
        write("hover", seconds: 4.6, scene: hover)
        write("guides", seconds: 5.0, scene: guides)
        write("ring-light", seconds: 5.0, scene: ringLight)
        write("hover-area", seconds: 6.4, scene: hoverArea)
    }

    // MARK: - Scenes

    /// Hover the notch, the card opens; move onto it, the controls show; move away, it closes.
    static func hover(_ t: Double) -> Scene {
        let card = Scene.homeCard
        let notch = CGPoint(x: Scene.notch.midX + 6, y: Scene.notch.midY)
        let onCard = CGPoint(x: card.midX + 70, y: card.midY - 10)
        let rest = CGPoint(x: 900, y: 560)
        var s = Scene()
        s.cursor = Motion.track(t, [(0, rest), (0.9, notch), (1.4, notch), (1.9, onCard), (2.6, onCard),
                                    (3.3, CGPoint(x: 1130, y: 520)), (4.6, rest)])
        s.cursorAlpha = Motion.ramp(t, 0, 0.25) * (1 - Motion.ramp(t, 4.3, 4.6))
        let open = Motion.ramp(t, 1.0, 1.25), shut = Motion.ramp(t, 2.95, 3.1)
        s.card = card
        s.cardAlpha = open * (1 - shut)
        s.cardScale = shut > 0 ? 1 - 0.03 * shut : 0.94 + 0.06 * open
        s.hover = Motion.ramp(t, 1.7, 1.9) * (1 - Motion.ramp(t, 2.85, 2.95))
        return s
    }

    /// With guide lines on: leave the notch toward the card and it stays; leave it heading
    /// elsewhere and it closes.
    static func guides(_ t: Double) -> Scene {
        let card = CGRect(x: 330, y: 470, width: 320, height: 200)
        let exitA = CGPoint(x: Scene.notch.midX - 20, y: Scene.notch.minY + 12)
        let exitB = CGPoint(x: Scene.notch.midX + 30, y: Scene.notch.minY + 12)
        let inCard = CGPoint(x: card.midX + 40, y: card.midY)
        var s = Scene()
        s.wallpaperDim = 0.8  // so the faint guide lines stand out
        s.cursor = Motion.track(t, [(0, exitA), (0.5, exitA), (1.3, inCard), (1.9, inCard), (2.5, exitB), (2.8, exitB),
                                    (3.5, CGPoint(x: 1010, y: 700)), (4.4, exitA), (5.0, exitA)])
        let shut = Motion.ramp(t, 3.15, 3.3), reopen = Motion.ramp(t, 4.45, 4.7)
        s.card = card
        s.cardAlpha = t < 4 ? 1 - shut : reopen
        let apex = t < 1.6 ? exitA : t < 4 ? exitB : exitA
        let alpha: CGFloat = t < 1.6 ? 1 - Motion.ramp(t, 1.2, 1.3)
            : t < 4 ? Motion.ramp(t, 1.95, 2.05) * (1 - shut) : reopen
        s.guide = (apex, alpha)
        return s
    }

    /// The ring light around the corner; the pointer moves over the notification and icons
    /// under it, and the light fades around it.
    static func ringLight(_ t: Double) -> Scene {
        var s = Scene()
        s.desktopItems = true
        s.ring = (0.25, 1)
        s.cursor = Motion.track(t, [(0, CGPoint(x: 1080, y: 600)), (1.0, CGPoint(x: 1300, y: 905)),
                                    (1.8, CGPoint(x: 1400, y: 900)), (2.6, CGPoint(x: 1452, y: 760)),
                                    (3.3, CGPoint(x: 1456, y: 640)), (4.3, CGPoint(x: 1080, y: 600)),
                                    (5.0, CGPoint(x: 1080, y: 600))])
        return s
    }

    /// Adjust Hover Area: grab the box in the middle, drag it to the right edge, where it snaps;
    /// save; then hovering that spot opens the card beside it.
    static func hoverArea(_ t: Double) -> Scene {
        let screen = CGRect(origin: .zero, size: Scene.screen)
        let depth = HoverArea.depth, length = HoverArea.length
        let start = CGRect(x: screen.midX - length / 2, y: screen.midY - depth / 2, width: length, height: depth)
        let grab = CGPoint(x: start.midX + 30, y: start.midY)
        let drop = CGPoint(x: 1420, y: 600)
        let target = HoverArea.snapped(center: drop, in: screen)
        let landing = HoverArea.rect(edge: target.edge, position: target.position, in: screen)
        let save = CGPoint(x: screen.midX + 155, y: screen.midY - 154)
        var s = Scene()
        s.cursor = Motion.track(t, [(0, CGPoint(x: 1000, y: 260)), (0.6, grab), (0.8, grab), (2.2, drop), (2.6, drop),
                                    (3.4, save), (3.8, save), (4.5, CGPoint(x: landing.midX - 4, y: landing.midY)),
                                    (6.0, CGPoint(x: landing.midX - 4, y: landing.midY)), (6.4, CGPoint(x: 1000, y: 260))])
        s.cursorAlpha = Motion.ramp(t, 0, 0.2) * (1 - Motion.ramp(t, 6.1, 6.4))
        // The box: in the middle, then following the pointer (shaped for the edge it's headed to),
        // then snapping into place.
        var box = start
        if t >= 0.8 {
            let k = Motion.ramp(t, 0.8, 2.2)
            let c = CGPoint(x: start.midX + (drop.x - grab.x) * k, y: start.midY + (drop.y - grab.y) * k)
            let headed = HoverArea.snapped(center: c, in: screen)
            let size = headed.isHorizontal ? CGSize(width: length, height: depth) : CGSize(width: depth, height: length)
            box = CGRect(x: c.x - size.width / 2, y: c.y - size.height / 2, width: size.width, height: size.height)
            let settle = Motion.ramp(t, 2.2, 2.45)
            box = CGRect(x: box.minX + (landing.minX - box.minX) * settle, y: box.minY + (landing.minY - box.minY) * settle,
                         width: box.width, height: box.height)
        }
        let landingNow = t < 0.8 ? HoverArea.rect(edge: .top, position: 0.5, in: screen).offsetBy(dx: 0, dy: 0) : landing
        s.editor = (box, t < 0.8 ? Scene.notch : landingNow)
        s.editorAlpha = 1 - Motion.ramp(t, 3.85, 4.15)
        // After saving, hovering the new spot opens the card beside it.
        let open = Motion.ramp(t, 4.6, 4.85) * (1 - Motion.ramp(t, 6.0, 6.2))
        if open > 0 {
            let w: CGFloat = 400, h = w * CardShape.aspect
            s.card = CGRect(x: landing.minX - 8 - w, y: landing.midY - h / 2, width: w, height: h)
            s.cardAlpha = open
            s.cardScale = 0.94 + 0.06 * open
        }
        return s
    }

    // MARK: - Output

    /// Black, with a soft light falling from above.
    static func stage(_ ctx: CGContext) {
        ctx.setFillColor(CGColor(gray: 0, alpha: 1))
        ctx.fill(CGRect(origin: .zero, size: pixels))
        let light = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                               colors: [CGColor(gray: 1, alpha: 0.1), CGColor(gray: 1, alpha: 0)] as CFArray, locations: [0, 1])!
        let top = CGPoint(x: pixels.width / 2, y: pixels.height + 200)
        ctx.drawRadialGradient(light, startCenter: top, startRadius: 0, endCenter: top, endRadius: 1300, options: [])
    }

    /// Renders each frame to a PNG in a temporary folder, then has ffmpeg make the GIF.
    static func write(_ file: String, seconds: Double, scene: (Double) -> Scene) {
        let frames = Int((seconds / frameDelay).rounded())
        let output = "AppStore/Screenshots/\(file).gif"
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("peek-gif-\(file)")
        try? FileManager.default.removeItem(at: folder)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for i in 0..<frames {
            let ctx = CGContext(data: nil, width: Int(pixels.width), height: Int(pixels.height), bitsPerComponent: 8,
                                bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
            stage(ctx)
            let frame = scene(Double(i) * frameDelay)
            Device.draw(ctx, screen: screen) { frame.draw(in: $0) }
            let png = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
            try! png.write(to: folder.appendingPathComponent(String(format: "%03d.png", i)))
        }
        let ffmpeg = Process()
        ffmpeg.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        ffmpeg.arguments = ["ffmpeg", "-loglevel", "error", "-y", "-framerate", "\(Int(1 / frameDelay))",
                            "-i", folder.appendingPathComponent("%03d.png").path,
                            "-vf", "split[a][b];[a]palettegen=stats_mode=full[p];[b][p]paletteuse=dither=sierra2_4a:diff_mode=rectangle",
                            "-loop", "0", output]
        try! ffmpeg.run()
        ffmpeg.waitUntilExit()
        try? FileManager.default.removeItem(at: folder)
        print("Wrote \(frames) frames to \(output).")
    }
}
