import AppKit

/// Renders the App Store screenshots (2880 × 1800) from the tutorial's illustrations,
/// each with a headline. From the project folder:
///   swiftc -parse-as-library $(ls Sources/**/*.swift | grep -v App/main.swift) AppStore/Tools/make-screenshots.swift \
///     -o /tmp/make-screenshots && /tmp/make-screenshots
@main
enum MakeScreenshots {
    static let size = CGSize(width: 2880, height: 1800)
    static let shots: [(file: String, headline: String, scene: GuideScene, time: Double)] = [
        ("1-mirror", "A mirror behind your notch.", .welcome, 2),
        ("2-hover", "Hover the notch. See yourself.", .hover, 2.2),
        ("3-move", "Drag it anywhere. Resize from the corners.", .move, 3.3),
        ("4-snapshot", "Snap a photo with one click, or ⌘⇧6.", .snapshot, 1.6),
        ("5-ring-light", "Light your face with a ring light.", .ringLight, 3.6),
        ("6-guide", "Head for the card and it waits for you.", .guides, 0.8),
    ]

    static func main() throws {
        _ = NSApplication.shared
        let folder = URL(fileURLWithPath: "AppStore/Screenshots", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        GuideIllustration.portrait = NSImage(contentsOfFile: "Resources/Assets.xcassets/Portrait.imageset/portrait.jpg")
        let picture = GuideIllustration()
        picture.appearance = NSAppearance(named: .darkAqua)
        picture.viewDidChangeEffectiveAppearance()
        for shot in shots {
            picture.still(shot.scene, at: shot.time)
            let data = NSBitmapImageRep(cgImage: render(picture, headline: shot.headline))
                .representation(using: .png, properties: [:])!
            try data.write(to: folder.appendingPathComponent(shot.file + ".png"))
        }
        print("Wrote \(shots.count) screenshots to AppStore/Screenshots.")
    }

    static func render(_ picture: GuideIllustration, headline: String) -> CGImage {
        let ctx = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        // Background: deep graphite with a faint warm glow from the top, like Ring Light.
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let base = CGGradient(colorsSpace: space, colors: [CGColor(srgbRed: 0.13, green: 0.13, blue: 0.16, alpha: 1),
                                                           CGColor(srgbRed: 0.05, green: 0.05, blue: 0.07, alpha: 1)] as CFArray,
                              locations: nil)!
        ctx.drawLinearGradient(base, start: CGPoint(x: 0, y: size.height), end: .zero, options: [])
        let glow = CGGradient(colorsSpace: space, colors: [CGColor(srgbRed: 1, green: 0.7, blue: 0.4, alpha: 0.16),
                                                           CGColor(srgbRed: 1, green: 0.7, blue: 0.4, alpha: 0)] as CFArray,
                              locations: nil)!
        ctx.drawRadialGradient(glow, startCenter: CGPoint(x: size.width / 2, y: size.height + 200), startRadius: 0,
                               endCenter: CGPoint(x: size.width / 2, y: size.height + 200), endRadius: 1500, options: [])

        // The headline.
        let graphics = NSGraphicsContext(cgContext: ctx, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let text = NSAttributedString(string: headline, attributes: [
            .font: NSFont.systemFont(ofSize: 104, weight: .bold),
            .foregroundColor: NSColor.white,
            .paragraphStyle: style,
            .kern: -0.4,
        ])
        text.draw(in: CGRect(x: 120, y: size.height - 290, width: size.width - 240, height: 150))
        NSGraphicsContext.restoreGraphicsState()

        // The picture: the drawn MacBook, scaled up from the tutorial.
        let scale: CGFloat = 5
        let pictureSize = CGSize(width: GuideLayout.size.width * scale, height: GuideLayout.size.height * scale)
        ctx.saveGState()
        ctx.translateBy(x: (size.width - pictureSize.width) / 2, y: -40)
        ctx.scaleBy(x: scale, y: scale)
        picture.layer?.render(in: ctx)
        ctx.restoreGState()
        return ctx.makeImage()!
    }
}
