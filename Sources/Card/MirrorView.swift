import AppKit
import AVFoundation

/// The card's shape, shared by everything that draws or measures it.
enum CardShape {
    /// 16:10, like a laptop screen (height ÷ width).
    static let aspect: CGFloat = 10.0 / 16.0
    static let cornerRadius: CGFloat = 16
}

/// The mirror card: the camera picture with rounded corners.
/// Drag the middle to move it, drag a corner to resize it, scroll or pinch to resize it,
/// and click the pin in the top-right corner to keep it on screen.
final class MirrorView: NSView {
    let preview: AVCaptureVideoPreviewLayer
    /// Called while a corner is dragged: the fixed opposite corner and the mouse, in screen coordinates.
    var onCornerDrag: ((_ anchor: NSPoint, _ mouse: NSPoint) -> Void)?
    var onScrollResize: ((CGFloat) -> Void)?  // a size multiplier, e.g. 1.05
    /// Called when a move or resize finishes, to remember the new spot.
    var onInteractionEnded: (() -> Void)?
    /// A click (no drag) on the card, away from the pin, in screen coordinates.
    var onClick: ((NSPoint) -> Void)?
    var onPinClicked: (() -> Void)?
    var onShutterClicked: (() -> Void)?
    /// The menu to show on a right-click.
    var contextMenu: (() -> NSMenu?)?
    private(set) var isInteracting = false

    var isPinned = false { didSet { updateControls() } }
    private var isHovered = false { didSet { updateControls() } }

    private static let cornerHit: CGFloat = 22
    private static let pinSize: CGFloat = 22
    private static let pinInset: CGFloat = 10
    private static let shutterSize: CGFloat = 28
    private static let shutterInset: CGFloat = 8  // same distance from the corner as the pin, mirrored
    private enum Grab {
        case move(mouse: NSPoint, origin: NSPoint, moved: Bool)
        case corner(anchor: NSPoint)
        case pin
        case shutter
    }
    private var grab: Grab?

    /// Holds everything visible. Opening and closing scale this layer with Core Animation,
    /// which runs smoothly off the main thread, instead of resizing the window every frame.
    private let card = CALayer()
    private let placeholder = CALayer()  // blurred last frame, shown during warm-up
    private let pulse = CALayer()        // the Peek aperture, turning during warm-up when there is no last frame yet
    private let pinView = PinView()      // top-right: filled while pinned, outlined on hover
    private let shutterView = ShutterView()  // bottom-right, on hover: takes a snapshot
    private let flashLayer = CALayer()   // the white blink when a snapshot is taken
    private var tracking: NSTrackingArea?

    init(session: AVCaptureSession) {
        preview = AVCaptureVideoPreviewLayer(session: session)
        super.init(frame: .zero)
        wantsLayer = true
        card.backgroundColor = NSColor(white: 0.09, alpha: 1).cgColor
        card.cornerRadius = CardShape.cornerRadius
        card.cornerCurve = .continuous
        card.masksToBounds = true
        card.borderWidth = 1
        card.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
        card.anchorPoint = CGPoint(x: 0.5, y: 1)  // scale from the top-center
        layer?.addSublayer(card)

        placeholder.contentsGravity = .resizeAspectFill
        card.addSublayer(placeholder)

        preview.videoGravity = .resizeAspectFill
        preview.opacity = 0
        card.addSublayer(preview)

        // The same aperture as the menu bar icon, slowly turning like a lens opening.
        if let aperture = NSImage(systemSymbolName: "camera.aperture", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 26, weight: .light)) {
            pulse.contents = Drawing.tinted(aperture, .white)
            pulse.bounds = CGRect(origin: .zero, size: aperture.size)
        }
        pulse.contentsGravity = .resizeAspect
        pulse.contentsScale = 2
        pulse.opacity = 0.75
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.fromValue = 0
        spin.toValue = -2 * Double.pi  // clockwise
        spin.duration = 2.4
        spin.repeatCount = .infinity
        spin.isRemovedOnCompletion = false
        pulse.add(spin, forKey: "spin")
        card.addSublayer(pulse)

        flashLayer.backgroundColor = NSColor.white.cgColor
        flashLayer.opacity = 0
        card.addSublayer(flashLayer)

        addSubview(pinView)
        addSubview(shutterView)
        updateControls()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    // MARK: - Picture

    /// Flip the picture like a real mirror. The connection exists only once the camera is set up.
    func applyMirroring() {
        guard let connection = preview.connection, connection.isVideoMirroringSupported else { return }
        connection.automaticallyAdjustsVideoMirroring = false
        connection.isVideoMirrored = true
    }

    func setPlaceholder(_ image: CGImage?) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        placeholder.contents = image
        pulse.isHidden = image != nil || preview.opacity > 0
        CATransaction.commit()
    }

    /// Fade the live picture in over the placeholder, like a mirror un-fogging.
    func setLive(_ live: Bool, animated: Bool) {
        if live { applyMirroring() }
        CATransaction.begin()
        CATransaction.setAnimationDuration(animated ? 0.35 : 0)
        CATransaction.setDisableActions(!animated)
        preview.opacity = live ? 1 : 0
        CATransaction.commit()
        pulse.isHidden = live || placeholder.contents != nil
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        card.bounds = bounds
        card.position = CGPoint(x: bounds.midX, y: bounds.maxY)
        placeholder.frame = card.bounds
        preview.frame = card.bounds
        pulse.position = CGPoint(x: bounds.midX, y: bounds.midY)
        flashLayer.frame = card.bounds
        pinView.frame = pinRect
        shutterView.frame = shutterRect
        CATransaction.commit()
        window?.invalidateShadow()
    }

    // MARK: - Open and close

    /// Grow from slightly smaller into place. The window fades in at the same time.
    func popIn(duration: CFTimeInterval) {
        animateScale(from: 0.94, to: 1, duration: duration,
                     curve: CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1))
    }

    /// Shrink a touch while the window fades out.
    func popOut(duration: CFTimeInterval) {
        animateScale(from: 1, to: 0.97, duration: duration, curve: CAMediaTimingFunction(name: .easeIn))
    }

    private func animateScale(from: CGFloat, to: CGFloat, duration: CFTimeInterval, curve: CAMediaTimingFunction) {
        let animation = CABasicAnimation(keyPath: "transform.scale")
        animation.fromValue = from
        animation.toValue = to
        animation.duration = duration
        animation.timingFunction = curve
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { [weak self] in
            // The window shadow follows the card's final size.
            self?.window?.invalidateShadow()
        }
        card.transform = CATransform3DMakeScale(to, to, 1)
        card.add(animation, forKey: "pop")
        CATransaction.commit()
    }

    // MARK: - Pin

    private var pinRect: CGRect {
        CGRect(x: bounds.maxX - Self.pinInset - Self.pinSize, y: bounds.maxY - Self.pinInset - Self.pinSize,
               width: Self.pinSize, height: Self.pinSize)
    }


    /// The pin: always shown and filled while pinned, an outline while hovering.
    /// The shutter: shown while hovering.
    private func updateControls() {
        pinView.filled = isPinned
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            pinView.animator().alphaValue = (isPinned || isHovered) ? 1 : 0
            shutterView.animator().alphaValue = isHovered ? 1 : 0
        }
    }

    // MARK: - Snapshot

    private var shutterRect: CGRect {
        CGRect(x: bounds.maxX - Self.shutterInset - Self.shutterSize, y: Self.shutterInset,
               width: Self.shutterSize, height: Self.shutterSize)
    }

    /// A round hit area, so the very corner outside the button still resizes the card.
    private func onShutter(_ p: NSPoint) -> Bool {
        let r = shutterRect
        return isHovered && hypot(p.x - r.midX, p.y - r.midY) <= r.width / 2 + 3
    }

    /// A quick white blink over the picture, like a camera flash.
    func flash() {
        let blink = CAKeyframeAnimation(keyPath: "opacity")
        blink.values = [0, 0.85, 0]
        blink.keyTimes = [0, 0.15, 1]
        blink.duration = 0.4
        flashLayer.add(blink, forKey: "flash")
    }

    // MARK: - Hover feedback

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero,
                                  options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) { isHovered = true }
    override func mouseExited(with event: NSEvent) {
        isHovered = false
        if !isInteracting { NSCursor.arrow.set() }
    }
    override func mouseMoved(with event: NSEvent) {
        isHovered = true
        guard !isInteracting else { return }
        cursor(at: convert(event.locationInWindow, from: nil)).set()
    }

    private enum Corner { case bottomLeft, bottomRight, topLeft, topRight }

    private func corner(at p: NSPoint) -> Corner? {
        let hit = Self.cornerHit
        let left = p.x < hit, right = p.x > bounds.width - hit
        let bottom = p.y < hit, top = p.y > bounds.height - hit
        switch (left, right, bottom, top) {
        case (true, _, true, _): return .bottomLeft
        case (_, true, true, _): return .bottomRight
        case (true, _, _, true): return .topLeft
        case (_, true, _, true): return .topRight
        default: return nil
        }
    }

    private func onPin(_ p: NSPoint) -> Bool {
        (isPinned || isHovered) && pinRect.insetBy(dx: -3, dy: -3).contains(p)
    }

    /// The normal arrow everywhere, except a diagonal resize arrow at the corners.
    private func cursor(at p: NSPoint) -> NSCursor {
        if onPin(p) || onShutter(p) { return .arrow }
        switch corner(at: p) {
        case .topLeft?, .bottomRight?: return Self.diagonalDown
        case .topRight?, .bottomLeft?: return Self.diagonalUp
        case nil: return .arrow
        }
    }

    /// ↖︎↘︎ and ↗︎↙︎ resize cursors, drawn black with a white outline like the system ones.
    private static let diagonalDown = resizeCursor("arrow.up.left.and.arrow.down.right")
    private static let diagonalUp = resizeCursor("arrow.up.right.and.arrow.down.left")

    private static func resizeCursor(_ symbol: String) -> NSCursor {
        guard let image = Drawing.outlinedSymbol(symbol, pointSize: 12, canvas: 22) else { return .crosshair }
        return NSCursor(image: image, hotSpot: NSPoint(x: 11, y: 11))
    }

    // MARK: - Click, move and resize

    // Work on the first click even though Peek is never the active app.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { return rightMouseDown(with: event) }
        guard let window else { return }
        let p = convert(event.locationInWindow, from: nil)
        let f = window.frame
        if onPin(p) {
            grab = .pin
            return
        }
        if onShutter(p) {
            grab = .shutter
            shutterView.pressed = true
            return
        }
        isInteracting = true
        switch corner(at: p) {
        case .bottomLeft?:  grab = .corner(anchor: NSPoint(x: f.maxX, y: f.maxY))
        case .bottomRight?: grab = .corner(anchor: NSPoint(x: f.minX, y: f.maxY))
        case .topLeft?:     grab = .corner(anchor: NSPoint(x: f.maxX, y: f.minY))
        case .topRight?:    grab = .corner(anchor: NSPoint(x: f.minX, y: f.minY))
        case nil:           grab = .move(mouse: NSEvent.mouseLocation, origin: f.origin, moved: false)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let mouse = NSEvent.mouseLocation
        switch grab {
        case .move(let start, let origin, let moved)?:
            if !moved && hypot(mouse.x - start.x, mouse.y - start.y) < 3 { return }  // still a click
            grab = .move(mouse: start, origin: origin, moved: true)
            window?.setFrameOrigin(NSPoint(x: origin.x + mouse.x - start.x, y: origin.y + mouse.y - start.y))
        case .corner(let anchor)?:
            onCornerDrag?(anchor, mouse)
        case .pin?, .shutter?, nil:
            break
        }
    }

    override func mouseUp(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        switch grab {
        case .pin?:
            if onPin(p) { onPinClicked?() }
        case .shutter?:
            shutterView.pressed = false
            if onShutter(p) { onShutterClicked?() }
        case .move(_, _, let moved)?:
            if !moved { onClick?(NSEvent.mouseLocation) }
        default:
            break
        }
        let wasInteracting = isInteracting
        grab = nil
        isInteracting = false
        cursor(at: p).set()
        if wasInteracting { onInteractionEnded?() }
    }

    /// Two-finger swipe up (or scroll wheel up) makes it bigger, whatever the scroll direction setting.
    /// Right-click (or Control-click) opens Peek's menu. The card stays open while it's up.
    override func rightMouseDown(with event: NSEvent) {
        guard let menu = contextMenu?() else { return }
        isInteracting = true
        NSMenu.popUpContextMenu(menu, with: event, for: self)
        isInteracting = false
    }

    override func scrollWheel(with event: NSEvent) {
        var dy = event.scrollingDeltaY
        if event.isDirectionInvertedFromDevice { dy = -dy }
        if !event.hasPreciseScrollingDeltas { dy *= 8 }  // mouse wheel clicks are coarse
        onScrollResize?(1 + dy / 200)
    }

    override func magnify(with event: NSEvent) {
        onScrollResize?(1 + event.magnification)
    }
}
