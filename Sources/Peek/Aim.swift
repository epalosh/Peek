import AppKit

/// The "safe triangle" from menu design: after the cursor leaves the hover area, the card stays
/// open as long as the cursor is inside the shape spanned by where it left the hover area
/// and the card's corners. Moving toward the card keeps you inside; veering away closes it.
enum Aim {
    /// How forgiving the tip of the triangle is, in points.
    static let apexSlack: CGFloat = 8
    static let cardSlack: CGFloat = 4

    /// The convex outline around the exit point and the card. The card end follows the card's
    /// rounded corners, so the drawn guide matches its shape.
    static func region(apex: NSPoint, card: NSRect) -> [NSPoint] {
        let c = card.insetBy(dx: -cardSlack, dy: -cardSlack)
        let radius = min(CardShape.cornerRadius + cardSlack, c.width / 2, c.height / 2)
        return convexHull(roundedRect(c, radius: radius) + circle(apex, radius: apexSlack))
    }

    /// Straight-line distance from a point to the nearest edge of a rectangle (0 inside it).
    static func distance(from p: NSPoint, to r: NSRect) -> CGFloat {
        let dx = max(r.minX - p.x, 0, p.x - r.maxX)
        let dy = max(r.minY - p.y, 0, p.y - r.maxY)
        return hypot(dx, dy)
    }

    static func contains(_ hull: [NSPoint], _ p: NSPoint) -> Bool {
        guard hull.count >= 3 else { return false }
        for i in hull.indices where cross(hull[i], hull[(i + 1) % hull.count], p) < 0 {
            return false
        }
        return true
    }

    /// Points along a rounded rectangle's corners (the straight edges come from joining them).
    private static func roundedRect(_ r: NSRect, radius: CGFloat) -> [NSPoint] {
        let centers = [(NSPoint(x: r.minX + radius, y: r.minY + radius), CGFloat.pi),
                       (NSPoint(x: r.maxX - radius, y: r.minY + radius), CGFloat.pi * 1.5),
                       (NSPoint(x: r.maxX - radius, y: r.maxY - radius), 0),
                       (NSPoint(x: r.minX + radius, y: r.maxY - radius), CGFloat.pi * 0.5)]
        let steps = 10
        return centers.flatMap { center, start in
            (0...steps).map { i in
                let angle = start + CGFloat(i) / CGFloat(steps) * .pi / 2
                return NSPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
            }
        }
    }

    private static func circle(_ c: NSPoint, radius: CGFloat) -> [NSPoint] {
        (0..<16).map { i in
            let angle = CGFloat(i) / 16 * 2 * .pi
            return NSPoint(x: c.x + radius * cos(angle), y: c.y + radius * sin(angle))
        }
    }

    private static func cross(_ o: NSPoint, _ a: NSPoint, _ b: NSPoint) -> CGFloat {
        (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
    }

    /// Andrew's monotone chain; returns the outline counter-clockwise.
    private static func convexHull(_ points: [NSPoint]) -> [NSPoint] {
        let p = points.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
        guard p.count > 2 else { return p }
        var lower: [NSPoint] = [], upper: [NSPoint] = []
        for q in p {
            while lower.count >= 2 && cross(lower[lower.count - 2], lower[lower.count - 1], q) <= 0 { lower.removeLast() }
            lower.append(q)
        }
        for q in p.reversed() {
            while upper.count >= 2 && cross(upper[upper.count - 2], upper[upper.count - 1], q) <= 0 { upper.removeLast() }
            upper.append(q)
        }
        return Array(lower.dropLast() + upper.dropLast())
    }
}
