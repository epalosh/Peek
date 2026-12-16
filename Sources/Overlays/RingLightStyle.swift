import AppKit

/// How the ring light looks: the band of light and its glow, its color, and the soft spot around
/// the cursor. Also used by the tools that render the App Store screenshots and README GIFs.
enum RingLightStyle {
    /// The band of light for a Brightness from 0 to 1, on a screen of `size`.
    ///
    /// Up to half way, it's a ring around the edge that grows from a thin tube to a thick band,
    /// in fine steps. Past half way, the band grows inward until the whole screen is lit.
    struct Geometry {
        var gap: CGFloat          // from the screen edge to the band
        var thickness: CGFloat    // the band, from its outer edge to its inner edge
        var glow: CGFloat         // how far the light spills inward from the band
        var outerRadius: CGFloat
        var innerRadius: CGFloat

        /// Where the ring ends and filling the screen begins.
        static let ringPart: CGFloat = 0.5

        init(brightness s: CGFloat, screen size: CGSize) {
            let s = min(max(s, 0), 1)
            if s <= Self.ringPart {
                let k = s / Self.ringPart
                gap = 14
                thickness = 6 + 54 * pow(k, 1.4)
                glow = 20 + 100 * k
                outerRadius = 22 + min(thickness, 22)
                innerRadius = 22
            } else {
                let k = (s - Self.ringPart) / (1 - Self.ringPart)
                let fill = min(size.width, size.height) / 2 + 1  // thick enough to cover the whole screen
                gap = 14 * (1 - k)
                thickness = 60 + (fill - 60) * pow(k, 1.6)
                glow = 120
                outerRadius = 44 * (1 - k)
                innerRadius = 22 + 80 * k
            }
        }

        /// The band: the screen inset by `gap`, minus its middle. Fill it even-odd.
        func band(in size: CGSize) -> CGPath {
            let path = CGMutablePath()
            let outer = CGRect(origin: .zero, size: size).insetBy(dx: gap, dy: gap)
            path.addPath(Self.rounded(outer, outerRadius))
            let inner = outer.insetBy(dx: thickness, dy: thickness)
            if inner.width > 0, inner.height > 0 {
                path.addPath(Self.rounded(inner, innerRadius))
            }
            return path
        }

        private static func rounded(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
            let r = max(0, min(radius, rect.width / 2, rect.height / 2))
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

    /// The band itself: the light's color pushed most of the way to white, like a lit neon tube.
    static func hot(_ color: CGColor) -> CGColor {
        let c = color.components ?? [1, 1, 1, 1]
        func mix(_ v: CGFloat) -> CGFloat { v + (1 - v) * 0.6 }
        return CGColor(srgbRed: mix(c[0]), green: mix(c[1]), blue: mix(c[2]), alpha: 1)
    }

    // MARK: - Glow

    /// Bright right at the band, falling off smoothly into the screen. Two layers of glow:
    /// a tight one that makes the band look lit, and a wide, soft one that spills light.
    static func glowMask(size: CGSize, geometry g: Geometry, scale: CGFloat) -> CGImage? {
        guard let ctx = alphaContext(width: size.width * scale, height: size.height * scale) else { return nil }
        ctx.scaleBy(x: scale, y: scale)
        let band = g.band(in: size)
        // Draw the band far off the canvas; only its blurred shadow lands on it.
        let away = size.width * 3
        let layers: [(blur: CGFloat, alpha: CGFloat)] = [
            (g.glow * 2, 0.9),                     // wide spill
            (min(g.thickness, 30) * 1.5, 1.0),     // tight halo around the band
        ]
        for layer in layers {
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: -away * scale, height: 0), blur: layer.blur * scale,
                          color: CGColor(gray: 0, alpha: layer.alpha))
            ctx.translateBy(x: away, y: 0)
            ctx.addPath(band)
            ctx.fillPath(using: .evenOdd)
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
