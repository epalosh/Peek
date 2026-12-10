import AppKit

/// How the fill light looks: the tube's size and glow, its color, and the soft spot around the cursor.
/// Shared with the tutorial, which draws a small copy of the light.
enum FillLightStyle {
    /// The tube's size and glow for a brightness from 0 to 1.
    struct Geometry {
        let gap: CGFloat = 14     // between the screen edge and the tube
        var width: CGFloat        // the tube's thickness
        var glow: CGFloat         // how far the light spreads from the tube
        var glowOpacity: CGFloat
        var cornerRadius: CGFloat { 22 + width / 2 }

        init(brightness b: CGFloat) {
            width = 9 + 15 * b
            glow = 24 + 56 * b
            glowOpacity = 0.75 + 0.25 * b
        }

        /// The centerline of the tube.
        func path(in size: CGSize) -> CGPath {
            let inset = gap + width / 2
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset)
            let r = min(cornerRadius, rect.width / 2, rect.height / 2)
            return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
        }
    }

    // MARK: - Color

    /// Cool blue-white → neutral white → warm amber.
    static func color(warmth t: CGFloat) -> CGColor {
        let cool: (CGFloat, CGFloat, CGFloat) = (0.72, 0.84, 1.0)
        let white: (CGFloat, CGFloat, CGFloat) = (1, 1, 1)
        let warm: (CGFloat, CGFloat, CGFloat) = (1.0, 0.68, 0.38)
        let (a, b, k) = t < 0.5 ? (cool, white, t * 2) : (white, warm, (t - 0.5) * 2)
        return CGColor(srgbRed: a.0 + (b.0 - a.0) * k, green: a.1 + (b.1 - a.1) * k,
                       blue: a.2 + (b.2 - a.2) * k, alpha: 1)
    }

    /// The tube's core: the light's color pushed most of the way to white, like a lit neon tube.
    static func hot(_ color: CGColor) -> CGColor {
        let c = color.components ?? [1, 1, 1, 1]
        func mix(_ v: CGFloat) -> CGFloat { v + (1 - v) * 0.6 }
        return CGColor(srgbRed: mix(c[0]), green: mix(c[1]), blue: mix(c[2]), alpha: 1)
    }

    // MARK: - Glow

    /// Bright right at the tube, falling off smoothly on both sides. Two layers of glow:
    /// a tight, strong one that makes the tube look lit, and a wide, soft one that spills light.
    static func glowMask(size: CGSize, geometry g: Geometry, scale: CGFloat) -> CGImage? {
        guard let ctx = alphaContext(width: size.width * scale, height: size.height * scale) else { return nil }
        ctx.scaleBy(x: scale, y: scale)
        let path = g.path(in: size)
        // Draw the tube far off the canvas; only its blurred shadow lands on it.
        let away = size.width * 3
        let layers: [(width: CGFloat, blur: CGFloat, alpha: CGFloat)] = [
            (g.width * 2, g.glow * 2, 0.9),       // wide spill
            (g.width * 1.3, g.width * 1.5, 1.0),  // tight halo around the tube
        ]
        for layer in layers {
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: -away * scale, height: 0), blur: layer.blur * scale,
                          color: CGColor(gray: 0, alpha: layer.alpha))
            ctx.translateBy(x: away, y: 0)
            ctx.addPath(path)
            ctx.setLineWidth(layer.width)
            ctx.strokePath()
            ctx.restoreGState()
        }
        return ctx.makeImage()
    }

    // MARK: - The spot around the cursor

    static let holeClear: CGFloat = 26  // fully see-through inside this radius
    static let holeSoft: CGFloat = 150  // fully lit again past this radius
    /// The spot sits a little down and right of the pointer's tip, so the whole arrow is inside it.
    static let holeOffset = CGPoint(x: 5, y: -8)

    /// Opaque, with a round hole in the middle whose edge fades smoothly from `holeClear` to `holeSoft`.
    /// Drawn at a quarter of the pixels: the fade is soft, so it scales up without visible steps.
    static func holeMask(size: CGSize) -> CGImage? {
        let scale: CGFloat = 0.5
        guard let ctx = alphaContext(width: size.width * scale, height: size.height * scale) else { return nil }
        // An eased fade (smoothstep, sampled), so the edge shows no ring.
        let start = holeClear / holeSoft
        var locations: [CGFloat] = [0], colors = [CGColor(gray: 0, alpha: 0)]
        for i in 0...24 {
            let k = CGFloat(i) / 24
            locations.append(start + (1 - start) * k)
            colors.append(CGColor(gray: 0, alpha: smoothstep(k)))
        }
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceGray(),
                                        colors: colors as CFArray, locations: locations) else { return nil }
        let c = CGPoint(x: CGFloat(ctx.width) / 2, y: CGFloat(ctx.height) / 2)
        ctx.drawRadialGradient(gradient, startCenter: c, startRadius: 0, endCenter: c, endRadius: holeSoft * scale,
                               options: [.drawsAfterEndLocation])
        return ctx.makeImage()
    }

    /// A transparency-only bitmap, for masks.
    private static func alphaContext(width: CGFloat, height: CGFloat) -> CGContext? {
        let w = Int(width.rounded()), h = Int(height.rounded())
        guard w > 0, h > 0 else { return nil }
        return CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                         space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
    }
}
