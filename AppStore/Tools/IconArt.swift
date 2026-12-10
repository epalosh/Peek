import AppKit

/// Peek's app icon, drawn in code on Apple's 1024-point macOS icon grid.
enum IconArt {
    enum Style: CaseIterable { case notchMirror, apertureGlow, lens }

    static let canvas: CGFloat = 1024
    /// The icon's body on Apple's grid: 824 × 824, centered, leaving room for the shadow.
    static let body = CGRect(x: 100, y: 100, width: 824, height: 824)

    static func image(_ style: Style, pixels: Int) -> CGImage {
        let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: CGFloat(pixels) / canvas, y: CGFloat(pixels) / canvas)
        ctx.interpolationQuality = .high
        draw(style, in: ctx)
        return ctx.makeImage()!
    }

    /// A squircle (superellipse), the shape of macOS icons.
    static func squircle(_ r: CGRect, n: CGFloat = 5) -> CGPath {
        let path = CGMutablePath()
        let a = r.width / 2, b = r.height / 2, c = CGPoint(x: r.midX, y: r.midY)
        for i in 0...360 {
            let t = CGFloat(i) / 360 * 2 * .pi
            let ct = cos(t), st = sin(t)
            let x = c.x + a * copysign(pow(abs(ct), 2 / n), ct)
            let y = c.y + b * copysign(pow(abs(st), 2 / n), st)
            i == 0 ? path.move(to: CGPoint(x: x, y: y)) : path.addLine(to: CGPoint(x: x, y: y))
        }
        path.closeSubpath()
        return path
    }

    static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    static func linear(_ ctx: CGContext, _ colors: [CGColor], from: CGPoint, to: CGPoint) {
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: nil)!
        ctx.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    static func draw(_ style: Style, in ctx: CGContext) {
        let shape = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)
        // Drop shadow under the body, as on every macOS icon.
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: rgb(0, 0, 0, 0.35))
        ctx.addPath(shape)
        ctx.setFillColor(rgb(0, 0, 0))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip()
        switch style {
        case .notchMirror: notchMirror(ctx)
        case .apertureGlow: apertureGlow(ctx)
        case .lens: lens(ctx)
        }
        ctx.restoreGState()

        // A hairline edge highlight.
        ctx.addPath(shape)
        ctx.setStrokeColor(rgb(1, 1, 1, 0.12))
        ctx.setLineWidth(3)
        ctx.strokePath()
    }

    // MARK: - Styles

    /// A dark screen with the notch at the top and the mirror card resting below it,
    /// lit by a warm glow around the edge, like Fill Light.
    static func notchMirror(_ ctx: CGContext) {
        linear(ctx, [rgb(0.17, 0.18, 0.22), rgb(0.07, 0.07, 0.09)], from: CGPoint(x: 0, y: body.maxY), to: CGPoint(x: 0, y: body.minY))
        // Warm edge light, like Fill Light.
        let tubeRect = body.insetBy(dx: 52, dy: 52)
        let tube = CGPath(roundedRect: tubeRect, cornerWidth: 135, cornerHeight: 135, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 46, color: rgb(1, 0.7, 0.4, 0.9))
        ctx.addPath(tube)
        ctx.setStrokeColor(rgb(1, 0.87, 0.72))
        ctx.setLineWidth(12)
        ctx.strokePath()
        ctx.restoreGState()
        // The notch, hanging from the top edge.
        let notch = CGRect(x: body.midX - 110, y: body.maxY - 70, width: 220, height: 140)
        ctx.addPath(CGPath(roundedRect: notch, cornerWidth: 30, cornerHeight: 30, transform: nil))
        ctx.setFillColor(rgb(0, 0, 0))
        ctx.fillPath()
        // The mirror card, resting just below it.
        let card = CGRect(x: body.midX - 270, y: body.maxY - 70 - 34 - 338, width: 540, height: 338)
        let cardPath = CGPath(roundedRect: card, cornerWidth: 48, cornerHeight: 48, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -16), blur: 40, color: rgb(0, 0, 0, 0.6))
        ctx.addPath(cardPath)
        ctx.setFillColor(rgb(0.3, 0.33, 0.4))
        ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(cardPath)
        ctx.clip()
        linear(ctx, [rgb(0.44, 0.49, 0.6), rgb(0.24, 0.27, 0.34)], from: CGPoint(x: 0, y: card.maxY), to: CGPoint(x: 0, y: card.minY))
        // A person, lit warm.
        let head: CGFloat = 136
        ctx.setFillColor(rgb(0.95, 0.86, 0.78))
        ctx.fillEllipse(in: CGRect(x: card.midX - head / 2, y: card.minY + 128, width: head, height: head))
        ctx.setFillColor(rgb(0.84, 0.74, 0.66))
        ctx.fillEllipse(in: CGRect(x: card.midX - 175, y: card.minY - 130, width: 350, height: 236))
        // Glass reflection.
        ctx.setFillColor(rgb(1, 1, 1, 0.08))
        let streak = CGMutablePath()
        streak.move(to: CGPoint(x: card.minX + 70, y: card.maxY))
        streak.addLine(to: CGPoint(x: card.minX + 220, y: card.maxY))
        streak.addLine(to: CGPoint(x: card.minX + 50, y: card.minY))
        streak.addLine(to: CGPoint(x: card.minX - 100, y: card.minY))
        streak.closeSubpath()
        ctx.addPath(streak)
        ctx.fillPath()
        ctx.restoreGState()
        ctx.addPath(cardPath)
        ctx.setStrokeColor(rgb(1, 1, 1, 0.22))
        ctx.setLineWidth(3)
        ctx.strokePath()
    }

    /// Peek's aperture mark glowing warm on graphite.
    static func apertureGlow(_ ctx: CGContext) {
        linear(ctx, [rgb(0.2, 0.21, 0.25), rgb(0.06, 0.06, 0.08)], from: CGPoint(x: 0, y: body.maxY), to: CGPoint(x: 0, y: body.minY))
        let c = CGPoint(x: body.midX, y: body.midY)
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 50, color: rgb(1, 0.7, 0.4, 0.85))
        aperture(ctx, center: c, radius: 250, width: 26, color: rgb(1, 0.88, 0.74))
        ctx.restoreGState()
    }

    /// A glassy blue-violet lens with the aperture inside, on silver.
    static func lens(_ ctx: CGContext) {
        linear(ctx, [rgb(0.95, 0.95, 0.97), rgb(0.78, 0.79, 0.83)], from: CGPoint(x: 0, y: body.maxY), to: CGPoint(x: 0, y: body.minY))
        let c = CGPoint(x: body.midX, y: body.midY)
        let r: CGFloat = 300
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 30, color: rgb(0, 0, 0, 0.3))
        ctx.setFillColor(rgb(0.12, 0.12, 0.16))
        ctx.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: c.x - r + 28, y: c.y - r + 28, width: 2 * r - 56, height: 2 * r - 56))
        ctx.clip()
        linear(ctx, [rgb(0.35, 0.45, 0.95), rgb(0.55, 0.3, 0.75)], from: CGPoint(x: c.x - r, y: c.y + r), to: CGPoint(x: c.x + r, y: c.y - r))
        aperture(ctx, center: c, radius: 210, width: 18, color: rgb(1, 1, 1, 0.85))
        ctx.setFillColor(rgb(1, 1, 1, 0.25))
        ctx.fillEllipse(in: CGRect(x: c.x - 170, y: c.y + 90, width: 150, height: 90))
        ctx.restoreGState()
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
}
