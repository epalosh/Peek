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
