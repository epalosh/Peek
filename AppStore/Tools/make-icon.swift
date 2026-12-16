import AppKit

/// Draws Peek's app icon, a white aperture on black, at every size the asset catalog needs,
/// and the website's copy. From the project folder:
///   swiftc -parse-as-library AppStore/Tools/make-icon.swift -o /tmp/make-icon && /tmp/make-icon
@main
enum MakeIcon {
    static let canvas: CGFloat = 1024
    /// The icon's body on Apple's 1024-point grid: 824 × 824, centered.
    static let body = CGRect(x: 100, y: 100, width: 824, height: 824)

    static func main() throws {
        let folder = URL(fileURLWithPath: "Resources/Assets.xcassets/AppIcon.appiconset")
        for size in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
                try png(image(pixels: size * scale)).write(to: folder.appendingPathComponent(name))
            }
        }
        try png(image(pixels: 256)).write(to: URL(fileURLWithPath: "docs/icon.png"))
        print("Wrote the app icon.")
    }

    static func image(pixels: Int) -> CGImage {
        let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: CGFloat(pixels) / canvas, y: CGFloat(pixels) / canvas)
        ctx.interpolationQuality = .high
        draw(in: ctx)
        return ctx.makeImage()!
    }

    static func draw(in ctx: CGContext) {
        // Flat: a black rounded square with the aperture in clean white. No glow, shadow or shine.
        ctx.addPath(CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil))
        ctx.setFillColor(rgb(0, 0, 0))
        ctx.fillPath()
        aperture(ctx, center: CGPoint(x: body.midX, y: body.midY), radius: 250, width: 30, color: rgb(1, 1, 1))
    }

    /// The classic six-blade aperture: a circle, with each blade edge running from the inner
    /// hexagon out to the rim.
    static func aperture(_ ctx: CGContext, center c: CGPoint, radius r: CGFloat, width: CGFloat, color: CGColor) {
        let path = CGMutablePath()
        path.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
        let inner = r * 0.42
        for k in 0..<6 {
            let a = CGFloat(k) * .pi / 3 + .pi / 2
            let p = CGPoint(x: c.x + inner * cos(a), y: c.y + inner * sin(a))
            let d = CGPoint(x: cos(a + .pi * 2 / 3), y: sin(a + .pi * 2 / 3))  // along the next blade edge
            // Extend from p in direction d until it meets the rim.
            let fx = p.x - c.x, fy = p.y - c.y
            let bq = 2 * (fx * d.x + fy * d.y), cq = fx * fx + fy * fy - r * r
            let t = (-bq + sqrt(bq * bq - 4 * cq)) / 2
            path.move(to: p)
            path.addLine(to: CGPoint(x: p.x + d.x * t, y: p.y + d.y * t))
        }
        ctx.addPath(path)
        ctx.setStrokeColor(color)
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.strokePath()
    }

    static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    static func png(_ image: CGImage) -> Data {
        NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
    }
}
