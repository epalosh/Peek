import AppKit

/// Settings → Adjust Hover Area…: the hover area shows as a blue box in the middle of the screen.
/// Drag it toward any edge and it snaps there; a faint outline shows where it will land. Save
/// (or Return) keeps it, Cancel (or Escape) leaves things as they were, and the notch button puts
/// it back on the notch.
final class HoverAreaEditor {
    /// The new spot was saved (nil: back to the notch).
    var onSave: ((HoverArea?) -> Void)?
    /// Editing ended, saved or not.
    var onEnd: (() -> Void)?
    private(set) var isEditing = false

    private let panel = OverlayPanel(level: .peekEditor)
    private let canvas = HoverAreaCanvas()

    init() {
        panel.allowsKey = true
        panel.contentView = canvas
        canvas.onSave = { [weak self] choice in self?.finish(saving: choice) }
        canvas.onCancel = { [weak self] in self?.finish(saving: nil) }
    }

    func begin(on screen: NSScreen) {
        guard !isEditing else { return }
        isEditing = true
        panel.setFrame(screen.frame, display: false)
        canvas.start(on: screen)
        panel.alphaValue = 0
        panel.showOnActiveSpace()
        panel.makeKey()
        panel.fade(to: 1, duration: 0.2)
    }

    private func finish(saving choice: HoverAreaCanvas.Choice?) {
        guard isEditing else { return }
        isEditing = false
        if let choice {
            if case .area(let area) = choice { onSave?(area) } else { onSave?(nil) }
        }
        panel.fade(to: 0, duration: 0.18) { [weak self] in self?.panel.orderOut(nil) }
        onEnd?()
    }
}

/// The editor's full-screen view: a blue band of fine grid around the edges where the box can
/// go (the middle stays clear), the box you drag (it pulses until you grab it), the outline where it will land,
/// and a small panel of instructions and buttons. Coordinates are the screen's, from its
/// bottom-left corner.
final class HoverAreaCanvas: NSView {
    enum Choice: Equatable {
        case notch            // the default spot: the notch, or the top center without one
        case area(HoverArea)
    }

    var onSave: ((Choice) -> Void)?
    var onCancel: (() -> Void)?

    private var screen: NSScreen?
    private var choice: Choice = .notch
    private let band = CAShapeLayer()       // the edge band, tinted a little deeper
    private let grid = CAShapeLayer()
    private let gridMask = CAShapeLayer()   // keeps the grid inside the band
    /// Grid lines every this many points, in a band this wide around the edges.
    private static let gridSpacing: CGFloat = 20
    private static let bandWidth: CGFloat = 80
    /// Rings that spread out from the waiting box, drawing the eye to it.
    private let ripples = [CAShapeLayer(), CAShapeLayer()]
    private let box = CAShapeLayer()      // what you drag
    private let landing = CAShapeLayer()  // where it will snap
    private var boxRect = NSRect.zero
    private var dragOffset: NSPoint?
    private let hud = NSVisualEffectView()
    private let notchButton = EditorButton(title: "Use Notch", target: nil, action: nil)

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        band.fillColor = NSColor.systemBlue.withAlphaComponent(0.26).cgColor
        band.fillRule = .evenOdd
        band.strokeColor = NSColor.systemBlue.withAlphaComponent(0.45).cgColor
        band.lineWidth = 1
        grid.strokeColor = NSColor.systemBlue.withAlphaComponent(0.3).cgColor
        grid.lineWidth = 0.5
        gridMask.fillRule = .evenOdd
        grid.mask = gridMask
        layer?.addSublayer(band)
        layer?.addSublayer(grid)
        for ripple in ripples {
            ripple.strokeColor = NSColor.systemBlue.cgColor
            ripple.fillColor = NSColor.systemBlue.withAlphaComponent(0.18).cgColor
            ripple.lineWidth = 2
            ripple.opacity = 0
            layer?.addSublayer(ripple)
        }
        for shape in [landing, box] {
            shape.lineDashPattern = [7, 4]
            layer?.addSublayer(shape)
        }
        box.lineWidth = 3
        box.strokeColor = NSColor.systemBlue.cgColor
        box.fillColor = NSColor.systemBlue.withAlphaComponent(0.55).cgColor
        box.shadowColor = NSColor.systemBlue.cgColor
        box.shadowOpacity = 0.6
        box.shadowRadius = 8
        box.shadowOffset = .zero
        landing.lineWidth = 2
        landing.strokeColor = NSColor.systemBlue.withAlphaComponent(0.6).cgColor
        landing.fillColor = nil
        buildHUD()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func start(on screen: NSScreen) {
        self.screen = screen
        choice = Settings.hoverArea.map(Choice.area) ?? .notch
        notchButton.title = screen.safeAreaInsets.top > 0 ? "Use Notch" : "Use Top Center"
        window?.makeFirstResponder(self)
        drawGrid()
        // Start where it is now, then lift it to the middle of the screen.
        place(box, at: rect(for: choice), animated: false)
        place(landing, at: rect(for: choice), animated: false)
        let size = NSSize(width: HoverArea.length, height: HoverArea.depth)
        place(box, at: NSRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2,
                              width: size.width, height: size.height), animated: true)
        layoutHUD()
        startInviting()
    }

    /// Until it's grabbed, the box breathes a brighter glow and sends out rings, so it's clear
    /// it's the thing to drag.
    private func startInviting() {
        let glow = CABasicAnimation(keyPath: "shadowRadius")
        glow.fromValue = 8
        glow.toValue = 22
        let bright = CABasicAnimation(keyPath: "shadowOpacity")
        bright.fromValue = 0.6
        bright.toValue = 1
        let breathe = CAAnimationGroup()
        breathe.animations = [glow, bright]
        breathe.duration = 0.8
        breathe.autoreverses = true
        breathe.repeatCount = .infinity
        breathe.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        box.add(breathe, forKey: "invite")

        let start = CACurrentMediaTime() + 0.3  // once the box has settled in the middle
        for (i, ripple) in ripples.enumerated() {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            ripple.frame = boxRect
            ripple.path = CGPath(roundedRect: ripple.bounds, cornerWidth: 8, cornerHeight: 8, transform: nil)
            CATransaction.commit()
            let wide = CABasicAnimation(keyPath: "transform.scale.x")
            wide.fromValue = 1
            wide.toValue = 1.3
            let tall = CABasicAnimation(keyPath: "transform.scale.y")
            tall.fromValue = 1
            tall.toValue = 3
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 0.8
            fade.toValue = 0
            let ring = CAAnimationGroup()
            ring.animations = [wide, tall, fade]
            ring.duration = 1.6
            ring.repeatCount = .infinity
            ring.beginTime = start + 0.8 * Double(i)
            ring.timingFunction = CAMediaTimingFunction(name: .easeOut)
            ripple.add(ring, forKey: "invite")
        }
    }

    private func stopInviting() {
        box.removeAnimation(forKey: "invite")
        for ripple in ripples { ripple.removeAnimation(forKey: "invite") }
    }

    /// The band around the edges, and fine lines inside it.
    private func drawGrid() {
        let frame = CGMutablePath()
        frame.addRect(bounds)
        frame.addRect(bounds.insetBy(dx: Self.bandWidth, dy: Self.bandWidth))
        band.path = frame
        gridMask.path = frame
        gridMask.frame = bounds
        let path = CGMutablePath()
        let step = Self.gridSpacing
        for x in stride(from: CGFloat(0), through: bounds.width, by: step) {
            path.move(to: CGPoint(x: x + 0.25, y: 0))
            path.addLine(to: CGPoint(x: x + 0.25, y: bounds.height))
        }
        for y in stride(from: CGFloat(0), through: bounds.height, by: step) {
            path.move(to: CGPoint(x: 0, y: y + 0.25))
            path.addLine(to: CGPoint(x: bounds.width, y: y + 0.25))
        }
        grid.path = path
    }

    // MARK: - Dragging

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard boxRect.insetBy(dx: -10, dy: -10).contains(point) else { return }
        dragOffset = NSPoint(x: point.x - boxRect.midX, y: point.y - boxRect.midY)
        stopInviting()
        NSCursor.closedHand.push()
    }

    override func mouseDragged(with event: NSEvent) {
        guard let offset = dragOffset else { return }
        let point = convert(event.locationInWindow, from: nil)
        let center = NSPoint(x: point.x - offset.x, y: point.y - offset.y)
        let target = snapped(center)
        // The box takes the shape of the edge it's headed for.
        var size = rect(for: target).size
        size = NSSize(width: max(size.width, 24), height: max(size.height, 24))
        place(box, at: NSRect(x: center.x - size.width / 2, y: center.y - size.height / 2,
                              width: size.width, height: size.height), animated: false)
        place(landing, at: rect(for: target), animated: false)
    }

    override func mouseUp(with event: NSEvent) {
        guard dragOffset != nil else { return }
        dragOffset = nil
        NSCursor.pop()
        let center = NSPoint(x: boxRect.midX, y: boxRect.midY)
        choice = snapped(center)
        place(box, at: rect(for: choice), animated: true)
        place(landing, at: rect(for: choice), animated: false)
    }

    /// The edge spot nearest `center`. Dropped onto the notch, it's the notch again.
    private func snapped(_ center: NSPoint) -> Choice {
        let area = HoverArea.snapped(center: center, in: bounds)
        if area.edge == .top, rect(for: .notch).insetBy(dx: -20, dy: 0).contains(NSPoint(x: center.x, y: rect(for: .notch).midY)) {
            return .notch
        }
        return .area(area)
    }

    /// Where a choice sits, in this view's coordinates.
    private func rect(for choice: Choice) -> NSRect {
        switch choice {
        case .area(let area):
            return HoverArea.rect(edge: area.edge, position: area.position, in: bounds)
        case .notch:
            guard let screen else { return .zero }
            var zone = screen.defaultHotZone.offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY)
            zone.size.height -= 2  // the extra row above the screen isn't part of what you see
            return zone
        }
    }

    private func place(_ shape: CAShapeLayer, at rect: NSRect, animated: Bool) {
        if shape === box { boxRect = rect }
        CATransaction.begin()
        CATransaction.setDisableActions(!animated)
        CATransaction.setAnimationDuration(0.28)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1))
        let inset = rect.insetBy(dx: 1, dy: 1)
        let radius = min(8, inset.width / 2, inset.height / 2)
        shape.path = CGPath(roundedRect: inset, cornerWidth: radius, cornerHeight: radius, transform: nil)
        CATransaction.commit()
    }

    // MARK: - Keys and buttons

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 36, 76: save()     // Return, Enter
        case 53: onCancel?()    // Escape
        default: super.keyDown(with: event)
        }
    }

    @objc private func save() { onSave?(choice) }
    @objc private func cancel() { onCancel?() }

    @objc private func useNotch() {
        stopInviting()
        choice = .notch
        place(box, at: rect(for: .notch), animated: true)
        place(landing, at: rect(for: .notch), animated: false)
    }

    private func buildHUD() {
        hud.material = .hudWindow
        hud.blendingMode = .behindWindow
        hud.state = .active
        hud.wantsLayer = true
        hud.layer?.cornerRadius = 14
        hud.layer?.masksToBounds = true

        let title = NSTextField(labelWithString: "Adjust the hover area")
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        let detail = NSTextField(wrappingLabelWithString: "Drag the blue box to any edge of the screen.")
        detail.font = .systemFont(ofSize: 13)
        detail.textColor = .secondaryLabelColor
        detail.preferredMaxLayoutWidth = Self.hudWidth - 36

        notchButton.target = self
        notchButton.action = #selector(useNotch)
        let cancelButton = EditorButton(title: "Cancel", target: self, action: #selector(cancel))
        let saveButton = EditorButton(title: "Save", target: self, action: #selector(save))
        saveButton.bezelColor = .controlAccentColor
        saveButton.keyEquivalent = "\r"
        let spacer = NSView()
        let buttons = NSStackView(views: [notchButton, spacer, cancelButton, saveButton])
        buttons.spacing = 8
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let stack = NSStackView(views: [title, detail, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.setCustomSpacing(14, after: detail)
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 18, bottom: 16, right: 18)
        stack.translatesAutoresizingMaskIntoConstraints = false
        hud.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: hud.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: hud.trailingAnchor),
            stack.topAnchor.constraint(equalTo: hud.topAnchor),
            stack.bottomAnchor.constraint(equalTo: hud.bottomAnchor),
            hud.widthAnchor.constraint(equalToConstant: Self.hudWidth),
            buttons.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -36),
            detail.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -36),
        ])
        addSubview(hud)
    }

    private static let hudWidth: CGFloat = 400

    /// Centered, a little below the box's starting spot in the middle of the screen.
    private func layoutHUD() {
        hud.layoutSubtreeIfNeeded()
        let size = hud.fittingSize
        hud.frame = NSRect(x: bounds.midX - size.width / 2, y: bounds.midY - 60 - size.height,
                           width: size.width, height: size.height)
    }
}

/// Buttons in the editor act on the first click, even before the editor has the keyboard.
private final class EditorButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
