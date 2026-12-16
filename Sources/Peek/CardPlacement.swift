import AppKit

/// Where the card goes, how big it may be, and remembering where you left it.
/// Wherever you leave the card becomes its spot from then on, until Reset Card Position.
enum CardPlacement {
    static let defaultWidth: CGFloat = 320
    static let minWidth: CGFloat = 160
    static let maxWidth: CGFloat = 1000
    /// The default card sits this far from the hover area.
    static let topGap: CGFloat = 8

    /// Where the card opens on `screen`: your spot, or resting just inside the hover area
    /// (by default at the top center, just below the notch).
    static func frame(on screen: NSScreen) -> NSRect {
        let f = screen.frame
        if let spot = Settings.cardSpot {
            let width = clampWidth(spot.width, on: screen)
            let height = width * CardShape.aspect
            let midX = f.midX + spot.offsetFromCenter
            let top = f.maxY - spot.distanceFromTop
            return keepOnScreen(NSRect(x: midX - width / 2, y: top - height, width: width, height: height), screen)
        }
        let width = defaultWidth, height = width * CardShape.aspect
        if let area = Settings.hoverArea {
            return keepOnScreen(beside(area.rect(on: screen), edge: area.edge, width: width, height: height), screen)
        }
        let top = screen.safeAreaInsets.top > 0
            ? f.maxY - screen.safeAreaInsets.top - topGap  // just below the notch
            : screen.visibleFrame.maxY - topGap            // just below the menu bar
        return NSRect(x: f.midX - width / 2, y: top - height, width: width, height: height)
    }

    /// Just inside the screen from a hover area, centered on it.
    private static func beside(_ zone: NSRect, edge: HoverArea.Edge, width: CGFloat, height: CGFloat) -> NSRect {
        switch edge {
        case .top: return NSRect(x: zone.midX - width / 2, y: zone.minY - topGap - height, width: width, height: height)
        case .bottom: return NSRect(x: zone.midX - width / 2, y: zone.maxY + topGap, width: width, height: height)
        case .left: return NSRect(x: zone.maxX + topGap, y: zone.midY - height / 2, width: width, height: height)
        case .right: return NSRect(x: zone.minX - topGap - width, y: zone.midY - height / 2, width: width, height: height)
        }
    }

    /// Remember `card` as the spot, relative to the screen's top center.
    static func save(_ card: NSRect, on screen: NSScreen) {
        let f = screen.frame
        Settings.cardSpot = CardSpot(width: card.width, offsetFromCenter: card.midX - f.midX,
                                     distanceFromTop: f.maxY - card.maxY)
    }

    static func reset() {
        Settings.cardSpot = nil
    }

    /// Corner drag: the opposite corner (`anchor`) stays put and the card keeps its shape.
    static func resized(anchor: NSPoint, mouse: NSPoint, on screen: NSScreen) -> NSRect {
        let wanted = max(abs(mouse.x - anchor.x), abs(mouse.y - anchor.y) / CardShape.aspect)
        let width = clampWidth(wanted, on: screen)
        let height = width * CardShape.aspect
        let x = mouse.x >= anchor.x ? anchor.x : anchor.x - width
        let y = mouse.y >= anchor.y ? anchor.y : anchor.y - height
        return NSRect(x: x, y: y, width: width, height: height)
    }

    /// Scroll or pinch: grows or shrinks around the top center.
    static func scaled(_ card: NSRect, by factor: CGFloat, on screen: NSScreen) -> NSRect {
        let width = clampWidth(card.width * factor, on: screen)
        let height = width * CardShape.aspect
        return NSRect(x: card.midX - width / 2, y: card.maxY - height, width: width, height: height)
    }

    private static func clampWidth(_ width: CGFloat, on screen: NSScreen) -> CGFloat {
        let fit = min(screen.frame.width * 0.9, screen.frame.height * 0.9 / CardShape.aspect)
        return max(minWidth, min(width, maxWidth, fit))
    }

    private static func keepOnScreen(_ r: NSRect, _ screen: NSScreen) -> NSRect {
        let f = screen.frame
        var r = r
        r.origin.x = min(max(r.minX, f.minX), f.maxX - r.width)
        r.origin.y = min(max(r.minY, f.minY), f.maxY - r.height)
        return r
    }
}
