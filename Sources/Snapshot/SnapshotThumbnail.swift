import AppKit

/// The little preview that slides in at the bottom-right after a screenshot.
/// Click it to open the snapshot, drag it to drop the file somewhere, or let it slide away.
final class SnapshotThumbnail: NSView, NSDraggingSource {
    private static var current: SnapshotThumbnail?
    private let file: URL
    private let panel: OverlayPanel
    private var dismissWork: DispatchWorkItem?
    private var downAt: NSPoint?
    private var dragging = false
    private static let stay: TimeInterval = 5

    static func show(_ image: CGImage, file: URL, on screen: NSScreen) {
        current?.dismiss(animated: false)
        current = SnapshotThumbnail(image: image, file: file, screen: screen)
    }

    private init(image: CGImage, file: URL, screen: NSScreen) {
        self.file = file
        let width: CGFloat = 180
        let height = width * CGFloat(image.height) / CGFloat(image.width)
        let visible = screen.visibleFrame
        let frame = NSRect(x: visible.maxX - width - 20, y: visible.minY + 20, width: width, height: height)
        panel = OverlayPanel(level: .peekThumbnail)
        panel.hasShadow = true
        super.init(frame: NSRect(origin: .zero, size: frame.size))

        wantsLayer = true
        layer?.contents = image
        layer?.contentsGravity = .resizeAspectFill
        layer?.cornerRadius = 8
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.white.withAlphaComponent(0.25).cgColor
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))

        panel.contentView = self
        // Slide in from the right edge.
        panel.setFrame(frame.offsetBy(dx: width + 40, dy: 0), display: false)
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.3
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1)
            panel.animator().setFrame(frame, display: true)
        }
        scheduleDismiss()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private func scheduleDismiss() {
        dismissWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.dismiss(animated: true) }
        dismissWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.stay, execute: work)
    }

    private func dismiss(animated: Bool) {
        dismissWork?.cancel()
        if Self.current === self { Self.current = nil }
        guard animated else { return panel.orderOut(nil) }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.25
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(panel.frame.offsetBy(dx: panel.frame.width + 40, dy: 0), display: true)
        }, completionHandler: { [panel] in panel.orderOut(nil) })
    }

    // Hovering holds it on screen, like the real one.
    override func mouseEntered(with event: NSEvent) { dismissWork?.cancel() }
    override func mouseExited(with event: NSEvent) { if !dragging { scheduleDismiss() } }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) { downAt = event.locationInWindow }

    override func mouseDragged(with event: NSEvent) {
        guard let start = downAt, !dragging else { return }
        let p = event.locationInWindow
        guard hypot(p.x - start.x, p.y - start.y) > 4 else { return }
        dragging = true
        let item = NSDraggingItem(pasteboardWriter: file as NSURL)
        item.setDraggingFrame(bounds, contents: layer?.contents)
        beginDraggingSession(with: [item], event: event, source: self)
    }

    override func mouseUp(with event: NSEvent) {
        defer { downAt = nil }
        guard !dragging, downAt != nil else { return }
        NSWorkspace.shared.open(file)
        dismiss(animated: false)
    }

    func draggingSession(_ session: NSDraggingSession,
                         sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        dragging = false
        dismiss(animated: operation == [])
    }
}
