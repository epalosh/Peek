import AppKit

/// Small drawing helpers shared by the card and the guides.
enum Drawing {
    /// The image in a single color, keeping its shape.
    static func tinted(_ image: NSImage, _ color: NSColor) -> NSImage {
        NSImage(size: image.size, flipped: false) { rect in
            image.draw(in: rect)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
    }

    /// An SF Symbol drawn black with a white outline, the way the system cursors look,
    /// centered on a square canvas.
    static func outlinedSymbol(_ name: String, pointSize: CGFloat, canvas: CGFloat) -> NSImage? {
        guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: pointSize, weight: .bold)) else { return nil }
        let white = tinted(symbol, .white), black = tinted(symbol, .black)
        return NSImage(size: NSSize(width: canvas, height: canvas), flipped: false) { rect in
            let s = symbol.size
            let r = NSRect(x: (rect.width - s.width) / 2, y: (rect.height - s.height) / 2, width: s.width, height: s.height)
            for dx in [-1.0, 0, 1] { for dy in [-1.0, 0, 1] { white.draw(in: r.offsetBy(dx: dx, dy: dy)) } }
            black.draw(in: r)
            return true
        }
    }

    /// The pin icon (Tabler Icons' "pin", MIT license) fit into a square `box`, y up.
    /// Filled closes the body so it can be filled in; otherwise it's an outline.
    static func pinPath(in box: CGRect, filled: Bool) -> CGPath {
        // The icon's lines on a 24 × 24 grid, y pointing down as in the original SVG.
        let body: [CGPoint] = [(15, 4.5), (11, 8.5), (7, 10), (5.5, 11.5), (12.5, 18.5), (14, 17), (15.5, 13), (19.5, 9)]
            .map { CGPoint(x: $0.0, y: $0.1) }
        let scale = min(box.width, box.height) / 24
        let t = CGAffineTransform(translationX: box.minX, y: box.maxY).scaledBy(x: scale, y: -scale)
        let path = CGMutablePath()
        path.addLines(between: body, transform: t)
        if filled { path.closeSubpath() }
        path.move(to: CGPoint(x: 9, y: 15), transform: t)       // the needle
        path.addLine(to: CGPoint(x: 4.5, y: 19.5), transform: t)
        path.move(to: CGPoint(x: 14.5, y: 4), transform: t)     // the head
        path.addLine(to: CGPoint(x: 20, y: 9.5), transform: t)
        return path
    }
}

/// Eases 0…1 into 0…1, slow at both ends.
func smoothstep(_ x: CGFloat) -> CGFloat {
    let x = min(max(x, 0), 1)
    return x * x * (3 - 2 * x)
}
