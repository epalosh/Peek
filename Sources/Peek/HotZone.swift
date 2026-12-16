import AppKit

/// A hover area you've moved somewhere other than the notch: an edge of the screen, and where
/// along it. The same spot is used on every screen.
struct HoverArea: Equatable {
    enum Edge: String { case top, bottom, left, right }

    var edge: Edge
    /// The area's center along the edge, 0 to 1: left to right on the top and bottom edges,
    /// bottom to top on the sides.
    var position: CGFloat

    /// Along the edge.
    static let length: CGFloat = 200
    /// Into the screen: as deep as the menu bar, on every edge.
    static var depth: CGFloat { NSStatusBar.system.thickness }

    var isHorizontal: Bool { edge == .top || edge == .bottom }

    /// The area on `screen`, against its edge.
    func rect(on screen: NSScreen) -> NSRect {
        Self.rect(edge: edge, position: position, in: screen.frame)
    }

    static func rect(edge: Edge, position: CGFloat, in f: NSRect) -> NSRect {
        switch edge {
        case .top, .bottom:
            let x = f.minX + f.width * position - length / 2
            return NSRect(x: x, y: edge == .top ? f.maxY - depth : f.minY, width: length, height: depth)
        case .left, .right:
            let y = f.minY + f.height * position - length / 2
            return NSRect(x: edge == .left ? f.minX : f.maxX - depth, y: y, width: depth, height: length)
        }
    }

    /// The edge nearest `center`, at the spot along it closest to `center`, kept whole on screen.
    static func snapped(center c: NSPoint, in f: NSRect) -> HoverArea {
        let distances: [(Edge, CGFloat)] = [(.top, f.maxY - c.y), (.bottom, c.y - f.minY),
                                            (.left, c.x - f.minX), (.right, f.maxX - c.x)]
        let edge = distances.min { $0.1 < $1.1 }!.0
        let along = edge == .top || edge == .bottom ? (c.x - f.minX) / f.width : (c.y - f.minY) / f.height
        let span = edge == .top || edge == .bottom ? f.width : f.height
        let half = length / 2 / span
        return HoverArea(edge: edge, position: min(max(along, half), 1 - half))
    }
}

extension NSScreen {
    /// Where hovering opens the card: the spot you chose, or else the notch on a MacBook and the
    /// top center of the menu bar elsewhere.
    var peekHotZone: NSRect {
        if let area = Settings.hoverArea {
            // 2 points past the edge, so the very last pixel row counts too.
            return area.rect(on: self).insetBy(dx: area.isHorizontal ? 0 : -2, dy: area.isHorizontal ? -2 : 0)
        }
        return defaultHotZone
    }

    /// The notch, or the top center of the menu bar on screens without one.
    var defaultHotZone: NSRect {
        let notchHeight = safeAreaInsets.top
        if notchHeight > 0, let left = auxiliaryTopLeftArea, let right = auxiliaryTopRightArea {
            let width = frame.width - left.width - right.width
            // +2 so the very top pixel row counts too.
            return NSRect(x: frame.midX - width / 2, y: frame.maxY - notchHeight, width: width, height: notchHeight + 2)
        }
        let width: CGFloat = 200
        let height = NSStatusBar.system.thickness
        return NSRect(x: frame.midX - width / 2, y: frame.maxY - height, width: width, height: height + 2)
    }

    /// The screen whose hot zone contains the point, if any.
    static func withHotZone(containing point: NSPoint) -> NSScreen? {
        screens.first { $0.peekHotZone.contains(point) }
    }
}
