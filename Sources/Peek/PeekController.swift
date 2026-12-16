import AppKit

/// The heart of Peek: watches the cursor and opens and closes the mirror card.
///
/// - Hovering over the notch (or the top center of a screen without one, or wherever you moved
///   the hover area) opens the card.
/// - Leaving the hover area closes it, unless the cursor is heading for the card (see `Aim`).
/// - Leaving the card closes it.
/// - Clicking the hover area, or the pin on the card, pins it open until it's unpinned.
///
/// It also coordinates the things that hold the card open for a moment:
/// snapshots, and previewing the ring light from the menu.
final class PeekController {
    private enum Timing {
        static let warmUpAfter: TimeInterval = 0.05  // dwell before the camera starts: ignores fly-bys
        static let openAfter: TimeInterval = 0.1     // dwell before the card appears
        static let aimStall: TimeInterval = 0.25     // on the way to the card, a pause this long closes it
        static let keepWarm: TimeInterval = 3        // camera stays on after a peek, so the next one is instant
        static let exposureSettle: TimeInterval = 0.35  // before a snapshot from a cold start
        static let snapshotLinger: TimeInterval = 0.9   // card stays up after a shortcut snapshot
    }
    /// On the way to the card, drifting this far back from the closest point closes it.
    private static let aimBacktrack: CGFloat = 6
    /// The cursor may stray this far outside the card before it closes.
    private static let safeMargin: CGFloat = 12

    private enum Phase {
        case inHoverArea
        case inCard
        case aiming(apex: NSPoint)  // left the hover area at `apex`, heading for the card
    }

    private enum State {
        case idle
        case arming(screen: NSScreen, since: TimeInterval)
        case open(screen: NSScreen, phase: Phase)

        var isOpen: Bool {
            if case .open = self { return true }
            return false
        }
    }

    let guideLines = GuideLinesOverlay()
    let ringLight = RingLight()
    /// Peek's menu, also shown on a right-click of the card.
    var contextMenu: NSMenu?

    private let camera = Camera()
    private let hoverAreaEditor = HoverAreaEditor()
    private let panel = OverlayPanel(level: .peekCard)
    private lazy var mirror = MirrorView(session: camera.session)
    private var hotKey: HotKey?
    private var pollTimer: Timer?
    private var clickMonitor: Any?

    private var state: State = .idle
    private var lastHoverPoint: NSPoint?
    private var closestApproach: CGFloat = 0  // nearest the cursor has come to the card while aiming
    private var lastProgressAt: TimeInterval = 0

    private(set) var isPinned = false {
        didSet { mirror.isPinned = isPinned }
    }
    /// Held open until a snapshot taken with the shortcut is done.
    private var heldForSnapshot = false
    /// A snapshot is waiting for the camera to warm up.
    private var pendingSnapshot = false
    /// The ring light is being set up from the menu: the light and the card stay up to show the effect.
    private var previewingRingLight = false

    private var isHeldOpen: Bool {
        isPinned || heldForSnapshot || previewingRingLight || mirror.isInteracting
    }

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    // MARK: - Start

    func start() {
        panel.hasShadow = true
        panel.contentView = mirror
        mirror.onCornerDrag = { [weak self] anchor, mouse in self?.resize(anchor: anchor, mouse: mouse) }
        mirror.onScrollResize = { [weak self] factor in self?.resize(by: factor) }
        mirror.onInteractionEnded = { [weak self] in self?.savePlacement() }
        mirror.onPinClicked = { [weak self] in self?.isPinned.toggle() }
        mirror.onClick = { [weak self] point in self?.clicked(at: point) }
        mirror.onShutterClicked = { [weak self] in self?.takeSnapshot() }
        mirror.contextMenu = { [weak self] in self?.contextMenu }

        camera.onReady = { [weak self] in self?.cameraBecameReady() }
        camera.onStopped = { [weak self] in
            guard let self else { return }
            self.mirror.setLive(false, animated: false)
            self.mirror.setPlaceholder(self.camera.lastFrame)
        }

        hotKey = HotKey.commandShift6 { [weak self] in self?.takeSnapshot() }
        // Clicks on the hover area land in other apps (the notch's in the menu bar), not in Peek,
        // so listen for them system-wide.
        // Watching mouse clicks (not keys) needs no permission.
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
            self?.clicked(at: NSEvent.mouseLocation)
        }
        // Polling the cursor 60 times a second needs no permission and costs next to nothing.
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    // MARK: - Menu controls

    /// The "Enable" switch. Off: hovering and clicking the hover area do nothing.
    private(set) var isEnabled = Settings.isEnabled

    func setEnabled(_ on: Bool) {
        isEnabled = on
        Settings.isEnabled = on
        guard !on else { return }
        switch state {
        case .open: close()
        case .arming: state = .idle
        case .idle: break
        }
        camera.coolDown(after: 0)
    }

    /// Pinning from the menu opens the card if it isn't showing.
    func setPinned(_ on: Bool) {
        guard on else {
            isPinned = false  // the next tick closes it if the cursor isn't on it
            return
        }
        if !state.isOpen {
            guard isEnabled, Camera.isAuthorized, let screen = NSScreen.underMouse else { return }
            open(on: screen, mouse: NSEvent.mouseLocation)
        }
        isPinned = true
    }

    /// Set the camera up ahead of the first peek (once access is granted), so it starts faster.
    func prepareCamera() {
        camera.prepare()
    }

    /// Settings → Adjust Hover Area…: Peek pauses while you place it.
    func editHoverArea() {
        guard !hoverAreaEditor.isEditing, let screen = NSScreen.underMouse ?? NSScreen.main else { return }
        if state.isOpen { close() } else { state = .idle }
        hoverAreaEditor.onSave = { area in
            Settings.hoverArea = area
            CardPlacement.reset()  // the card opens next to the new spot
        }
        hoverAreaEditor.begin(on: screen)
    }

    func resetPlacement() {
        CardPlacement.reset()
        if case .open(let screen, _) = state {
            panel.animate(to: CardPlacement.frame(on: screen), duration: 0.22,
                          curve: CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1))
        }
    }

    // MARK: - Hover

    private func tick() {
        guard isEnabled, !hoverAreaEditor.isEditing else { return }
        let mouse = NSEvent.mouseLocation

        switch state {
        case .idle:
            if Camera.isAuthorized, let screen = NSScreen.withHotZone(containing: mouse) {
                state = .arming(screen: screen, since: now)
            }

        case .arming(let screen, let since):
            guard screen.peekHotZone.contains(mouse) else {
                state = .idle
                camera.coolDown(after: 0)
                return
            }
            let dwell = now - since
            if dwell >= Timing.warmUpAfter { camera.warmUp() }
            if dwell >= Timing.openAfter { open(on: screen, mouse: mouse) }

        case .open(let screen, let phase):
            trackOpen(screen: screen, phase: phase, mouse: mouse)
        }
    }

    private func trackOpen(screen: NSScreen, phase: Phase, mouse: NSPoint) {
        let card = panel.frame

        if isHeldOpen || card.insetBy(dx: -Self.safeMargin, dy: -Self.safeMargin).contains(mouse) {
            state = .open(screen: screen, phase: .inCard)
            guideLines.hide()
            return
        }

        if screen.peekHotZone.contains(mouse) {
            state = .open(screen: screen, phase: .inHoverArea)
            lastHoverPoint = mouse
            // Preview the path, from where the cursor is now.
            guideLines.show(Aim.region(apex: mouse, card: card), apex: mouse, on: screen)
            return
        }

        switch phase {
        case .inHoverArea, .aiming:
            let distance = Aim.distance(from: mouse, to: card)
            let apex: NSPoint
            if case .aiming(let a) = phase {
                apex = a
            } else {
                // Just left the hover area: start measuring progress toward the card.
                apex = lastHoverPoint ?? mouse
                closestApproach = distance
                lastProgressAt = now
            }
            if distance < closestApproach - 0.5 {
                closestApproach = distance
                lastProgressAt = now
            }
            let region = Aim.region(apex: apex, card: card)
            let stalled = now - lastProgressAt > Timing.aimStall
            let turnedBack = distance > closestApproach + Self.aimBacktrack
            if Aim.contains(region, mouse) && !stalled && !turnedBack {
                state = .open(screen: screen, phase: .aiming(apex: apex))
                guideLines.show(region, apex: apex, on: screen)
            } else {
                close()
            }

        case .inCard:
            close()
        }
    }

    /// A click on the hover area pins the card (opening it if needed); another click unpins it.
    private func clicked(at point: NSPoint) {
        guard isEnabled, !hoverAreaEditor.isEditing, let screen = NSScreen.withHotZone(containing: point) else { return }
        if state.isOpen {
            isPinned.toggle()
        } else if Camera.isAuthorized {
            open(on: screen, mouse: point)
            isPinned = true
        }
    }

    // MARK: - Open and close

    /// `counted`: whether this counts toward Lifetime peeks (ring light previews don't).
    private func open(on screen: NSScreen, mouse: NSPoint, counted: Bool = true) {
        camera.warmUp()
        state = .open(screen: screen, phase: .inHoverArea)
        lastHoverPoint = mouse
        if counted { PeekStats.record() }
        mirror.setPlaceholder(camera.lastFrame)
        mirror.setLive(camera.isReady, animated: false)

        // Place the window once at its final size; only the card's scale and the window's
        // transparency animate, both of which macOS composites without redrawing.
        panel.setFrame(CardPlacement.frame(on: screen), display: true)
        panel.alphaValue = 0
        panel.showOnActiveSpace()
        mirror.popIn(duration: 0.24)
        panel.fade(to: 1, duration: 0.16)
        if ringLight.isOn { ringLight.show(on: screen) }
    }

    private func close() {
        state = .idle
        isPinned = false
        heldForSnapshot = false
        pendingSnapshot = false
        guideLines.hide()
        if !previewingRingLight { ringLight.hide() }
        camera.rememberLastFrame()
        mirror.popOut(duration: 0.14)
        panel.fade(to: 0, duration: 0.14) { [weak self] in self?.panel.orderOut(nil) }
        camera.coolDown(after: Timing.keepWarm)
    }

    private func cameraBecameReady() {
        mirror.setLive(true, animated: true)
        guard pendingSnapshot else { return }
        // Give exposure a moment to settle after a cold start.
        DispatchQueue.main.asyncAfter(deadline: .now() + Timing.exposureSettle) { [weak self] in
            guard let self, self.pendingSnapshot else { return }
            self.capture()
        }
    }

    // MARK: - Move and resize

    private func resize(anchor: NSPoint, mouse: NSPoint) {
        guard let screen = panel.screen ?? NSScreen.main else { return }
        panel.setFrame(CardPlacement.resized(anchor: anchor, mouse: mouse, on: screen), display: true)
    }

    private func resize(by factor: CGFloat) {
        guard state.isOpen, let screen = panel.screen ?? NSScreen.main else { return }
        panel.setFrame(CardPlacement.scaled(panel.frame, by: factor, on: screen), display: true)
        savePlacement()
    }

    private func savePlacement() {
        guard let screen = panel.screen ?? NSScreen.main else { return }
        CardPlacement.save(panel.frame, on: screen)
    }

    // MARK: - Snapshot

    /// The shutter on the card, or ⌘⇧6 from anywhere. If the card is closed, it opens,
    /// waits for the camera, snaps, then closes again once the cursor isn't on it.
    func takeSnapshot() {
        guard isEnabled, Camera.isAuthorized else { return NSSound.beep() }
        if !state.isOpen {
            guard let screen = NSScreen.underMouse else { return }
            open(on: screen, mouse: NSEvent.mouseLocation)
            heldForSnapshot = true
        }
        if camera.isReady { capture() } else { pendingSnapshot = true }
    }

    private func capture() {
        pendingSnapshot = false
        mirror.flash()
        Snapshot.playShutter()
        camera.photo(aspect: CardShape.aspect) { [weak self] image in
            guard let self else { return }
            if let image, let screen = self.panel.screen ?? NSScreen.main {
                Snapshot.save(image, near: screen)
            } else {
                NSSound.beep()
            }
            // Leave the card up for a moment so you see what you got.
            DispatchQueue.main.asyncAfter(deadline: .now() + Timing.snapshotLinger) { [weak self] in
                self?.heldForSnapshot = false
            }
        }
    }

    // MARK: - Ring light

    func setRingLight(_ on: Bool) {
        ringLight.isOn = on
        if case .open(let screen, _) = state {
            on ? ringLight.show(on: screen) : ringLight.hide()
        }
    }

    /// While the ring light is set up from the menu, show the light and the camera together,
    /// so you can see how it actually lights your face. When the preview ends, the card closes
    /// as usual unless the cursor is on it or it's pinned.
    func previewRingLight(_ on: Bool) {
        previewingRingLight = on
        guard on else {
            if !state.isOpen || !ringLight.isOn { ringLight.hide() }
            return
        }
        if case .open(let screen, _) = state {
            ringLight.show(on: screen)
            return
        }
        guard let screen = NSScreen.underMouse else { return }
        if isEnabled, Camera.isAuthorized {
            open(on: screen, mouse: NSEvent.mouseLocation, counted: false)
        }
        ringLight.show(on: screen)
    }
}
