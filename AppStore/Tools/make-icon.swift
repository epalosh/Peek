import AppKit

/// Draws Peek's app icon, the aperture glowing warm on graphite, at every size the asset
/// catalog needs. From the project folder:
///   swiftc -parse-as-library AppStore/Tools/make-icon.swift -o /tmp/make-icon && /tmp/make-icon
@main
enum MakeIcon {
    static let canvas: CGFloat = 1024
    /// The icon's body on Apple's 1024-point grid: 824 × 824, centered, leaving room for the shadow.
    static let body = CGRect(x: 100, y: 100, width: 824, height: 824)

    static func main() throws {
        let folder = URL(fileURLWithPath: "Resources/Assets.xcassets/AppIcon.appiconset")
        for size in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
                try png(image(pixels: size * scale)).write(to: folder.appendingPathComponent(name))
            }
        }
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
        let shape = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)
        // Drop shadow under the body, as on every macOS icon.
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: rgb(0, 0, 0, 0.35))
        ctx.addPath(shape)
        ctx.setFillColor(rgb(0, 0, 0))
        ctx.fillPath()
        ctx.restoreGState()

        // Graphite, with the aperture glowing warm in the middle.
        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip()
        let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                  colors: [rgb(0.2, 0.21, 0.25), rgb(0.06, 0.06, 0.08)] as CFArray, locations: nil)!
        ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: body.maxY), end: CGPoint(x: 0, y: body.minY),
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.setShadow(offset: .zero, blur: 50, color: rgb(1, 0.7, 0.4, 0.85))
        aperture(ctx, center: CGPoint(x: body.midX, y: body.midY), radius: 250, width: 26, color: rgb(1, 0.88, 0.74))
        ctx.restoreGState()

        // A hairline edge highlight.
        ctx.addPath(shape)
        ctx.setStrokeColor(rgb(1, 1, 1, 0.12))
        ctx.setLineWidth(3)
        ctx.strokePath()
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
