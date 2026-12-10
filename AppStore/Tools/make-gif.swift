import AppKit
import UniformTypeIdentifiers

/// Renders the tutorial's hover page, one full loop, as an animated GIF for the README.
/// From the project folder:
///   swiftc -parse-as-library $(ls Sources/**/*.swift | grep -v App/main.swift) AppStore/Tools/make-gif.swift \
///     -o /tmp/make-gif && /tmp/make-gif
@main
enum MakeGIF {
    static let scene = GuideScene.hover
    static let scale: CGFloat = 1.6
    static let frameDelay = 0.05  // 20 frames a second
    static let output = "AppStore/Screenshots/hover.gif"

    static func main() {
        _ = NSApplication.shared
        GuideIllustration.portrait = NSImage(contentsOfFile: "Resources/Assets.xcassets/Portrait.imageset/portrait.jpg")
        let picture = GuideIllustration()
        picture.appearance = NSAppearance(named: .darkAqua)
        picture.viewDidChangeEffectiveAppearance()
        picture.blackScreen = true

        let frames = Int((scene.length / frameDelay).rounded())
        let url = URL(fileURLWithPath: output)
        let gif = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, frames, nil)!
        CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        let frameProperties = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: frameDelay]] as CFDictionary
        for i in 0..<frames {
            picture.still(scene, at: Double(i) * frameDelay)
            CGImageDestinationAddImage(gif, render(picture), frameProperties)
        }
        CGImageDestinationFinalize(gif)
        print("Wrote \(frames) frames to \(output).")
    }

    /// The drawn MacBook on the tutorial window's dark background.
    static func render(_ picture: GuideIllustration) -> CGImage {
        let size = CGSize(width: GuideLayout.size.width * scale, height: GuideLayout.size.height * scale)
        let ctx = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.setFillColor(CGColor(srgbRed: 0.14, green: 0.14, blue: 0.15, alpha: 1))
        ctx.fill(CGRect(origin: .zero, size: size))
        ctx.scaleBy(x: scale, y: scale)
        picture.layer?.render(in: ctx)
        return ctx.makeImage()!
    }
}
