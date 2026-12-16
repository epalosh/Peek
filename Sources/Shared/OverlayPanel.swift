import AppKit

/// A floating, borderless window that never takes focus, so your typing stays where it was.
/// Every Peek surface on screen is one: the card, the guide lines, the ring light, the thumbnail.
/// All of them are left out of screen sharing and screenshots.
final class OverlayPanel: NSPanel {
    private var animationGeneration = 0
    private var spaceObserver: NSObjectProtocol?
    /// On every desktop, over full-screen apps too, and left alone by Mission Control and ⌘`.
    private static let everywhere: NSWindow.CollectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

    init(level: NSWindow.Level, ignoresMouse: Bool = false) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        self.level = level
        collectionBehavior = Self.everywhere
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        ignoresMouseEvents = ignoresMouse
        sharingType = .none
        // A window that shows on every desktop still belongs to the one it was shown on, and a
        // three-finger swipe can leave it behind there. Showing it again after each switch brings it along.
        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            guard let self, self.isVisible else { return }
            self.orderOut(nil)
            self.showOnActiveSpace()
        }
    }

    deinit {
        if let spaceObserver { NSWorkspace.shared.notificationCenter.removeObserver(spaceObserver) }
    }

    /// Bring the window up on the desktop you're looking at. For that one moment it moves to the
    /// active desktop rather than the one it was last on; then it goes back to showing on all of them.
    func showOnActiveSpace() {
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        orderFrontRegardless()
        collectionBehavior = Self.everywhere
    }

    /// Only the hover area editor takes the keyboard (Return saves, Escape cancels).
    var allowsKey = false
    override var canBecomeKey: Bool { allowsKey }
    override var canBecomeMain: Bool { false }
    // Let the card rest against the notch and sit anywhere, even partly off screen.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    /// A layer-backed content view, ready for sublayers.
    static func layerView() -> NSView {
        let view = NSView()
        view.wantsLayer = true
        return view
    }

    /// Fade the whole window. Starting another fade or frame animation skips this one's completion,
    /// so, for example, a card that reopens mid-fade is never ordered out.
    func fade(to alpha: CGFloat, duration: TimeInterval, completion: (() -> Void)? = nil) {
        run(duration: duration, curve: CAMediaTimingFunction(name: .easeOut), completion: completion) {
            self.animator().alphaValue = alpha
        }
    }

    func animate(to frame: NSRect, duration: TimeInterval, curve: CAMediaTimingFunction) {
        run(duration: duration, curve: curve, completion: nil) {
            self.animator().setFrame(frame, display: true)
        }
    }

    private func run(duration: TimeInterval, curve: CAMediaTimingFunction,
                     completion: (() -> Void)?, changes: @escaping () -> Void) {
        animationGeneration += 1
        let generation = animationGeneration
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = duration
            context.timingFunction = curve
            changes()
        }, completionHandler: { [weak self] in
            guard let self, self.animationGeneration == generation else { return }
            completion?()
        })
    }
}

extension NSWindow.Level {
    /// Peek's windows, bottom to top.
    /// Dimming the screens for the ring light: above apps and the Dock, under the ring light.
    static let peekDim = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue - 2)
    /// The ring light: above apps and the Dock, below the menu bar, so menu bar icons stay usable.
    static let peekRingLight = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue - 1)
    /// The guide lines: just under the card.
    static let peekGuideLines = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
    /// The card: above the menu bar, so it can rest against the notch.
    static let peekCard = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 2)
    /// The snapshot thumbnail: on top of the card.
    static let peekThumbnail = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 3)
    /// Moving the hover area: over the whole screen, menu bar and Dock included.
    static let peekEditor = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 4)
}

extension NSScreen {
    /// The screen the point is on (screen coordinates), if any.
    static func containing(_ point: NSPoint) -> NSScreen? {
        screens.first { $0.frame.contains(point) }
    }

    /// The screen under the mouse, falling back to the main screen.
    static var underMouse: NSScreen? {
        containing(NSEvent.mouseLocation) ?? main
    }

    /// The display's ID, for APIs below AppKit.
    var displayID: CGDirectDisplayID? {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }
}
