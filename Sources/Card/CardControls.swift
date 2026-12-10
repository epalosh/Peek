import AppKit

/// The pin icon, top-right: an outline while hovering, filled in while pinned. Drawn as a vector
/// so it stays sharp at any size. It never takes clicks itself; the card handles them.
final class PinView: NSView {
    var filled = false { didSet { update() } }
    private let shape = CAShapeLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        shape.strokeColor = NSColor.white.cgColor
        shape.lineCap = .round
        shape.lineJoin = .round
        // A soft shadow instead of a badge, so it reads on any picture.
        shape.shadowColor = NSColor.black.cgColor
        shape.shadowOpacity = 0.55
        shape.shadowRadius = 2.5
        shape.shadowOffset = CGSize(width: 0, height: -0.5)
        layer?.addSublayer(shape)
        update()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        update()
    }

    private func update() {
        let side = min(bounds.width, bounds.height)
        let box = CGRect(x: (bounds.width - side) / 2, y: (bounds.height - side) / 2, width: side, height: side)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shape.frame = bounds
        shape.path = Drawing.pinPath(in: box, filled: filled)
        shape.lineWidth = 2 * side / 24
        shape.fillColor = filled ? NSColor.white.cgColor : nil
        CATransaction.commit()
    }
}

/// The shutter button (bottom-right): a white ring around a white disc, like a camera app's.
/// The disc shrinks a little while pressed. It never takes clicks itself; the card handles them.
final class ShutterView: NSView {
    var pressed = false { didSet { update() } }
    private let ring = CAShapeLayer()
    private let disc = CAShapeLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        ring.fillColor = nil
        ring.strokeColor = NSColor.white.cgColor
        ring.lineWidth = 2.5
        disc.fillColor = NSColor.white.withAlphaComponent(0.92).cgColor
        for shape in [ring, disc] {
            shape.shadowColor = NSColor.black.cgColor
            shape.shadowOpacity = 0.45
            shape.shadowRadius = 2.5
            shape.shadowOffset = CGSize(width: 0, height: -0.5)
            layer?.addSublayer(shape)
        }
        alphaValue = 0
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        let r = bounds.insetBy(dx: 1.25, dy: 1.25)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ring.frame = bounds
        ring.path = CGPath(ellipseIn: r, transform: nil)
        disc.bounds = bounds
        disc.position = CGPoint(x: bounds.midX, y: bounds.midY)
        disc.path = CGPath(ellipseIn: bounds.insetBy(dx: 5, dy: 5), transform: nil)
        CATransaction.commit()
    }

    private func update() {
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.08)
        disc.transform = pressed ? CATransform3DMakeScale(0.82, 0.82, 1) : CATransform3DIdentity
        CATransaction.commit()
    }
}
