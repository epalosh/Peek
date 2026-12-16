import AppKit

/// Peek's animated guides. Each page shows a MacBook with a cursor doing one thing.
/// The tutorial plays on first launch and from Tutorial in the menu; the guide lines
/// explainer shows once, the first time Show Guide Lines is turned on.
final class GuideWindowController: NSObject, NSWindowDelegate {
    enum Guide {
        case tutorial
        case guideLines

        fileprivate var pages: [Page] {
            switch self {
            case .tutorial:
                return [
                    Page(title: "Welcome to Peek", detail: "A quick mirror, right behind your notch.", scene: .welcome),
                    Page(title: "Hover over the notch to reveal the camera.", detail: "Move away and it disappears.", scene: .hover),
                    Page(title: "Drag to move. Use corners to resize.", detail: "Peek remembers where you leave it.", scene: .move),
                    Page(title: "Click the shutter to take a picture.", detail: "Or press ⌘⇧6.", scene: .snapshot),
                    Page(title: "Optional: Enable a ring light.", detail: "The toggle can be found in Settings.", scene: .ringLight),
                ]
            case .guideLines:
                return [
                    Page(title: "How the card stays open",
                         detail: "Once you leave the notch, the card stays as long as you keep heading toward it. "
                             + "Stop, turn back, or stray outside the lines, and it closes. "
                             + "The guide lines show you that path!",
                         scene: .guides),
                ]
            }
        }

        fileprivate var lastButton: String { self == .tutorial ? "Get Started" : "OK" }
        /// The tutorial's last page offers Enable at Login. It starts unticked: Apple requires
        /// the person to choose it.
        fileprivate var offersOpenAtLogin: Bool { self == .tutorial }
        fileprivate var seenKey: String { self == .tutorial ? "welcome.shown" : "guideLinesInfo.shown" }
    }

    private static var current: GuideWindowController?

    /// Called once the guide closes (finished or not).
    static func show(_ guide: Guide, onClose: (() -> Void)? = nil) {
        current?.window.close()
        let controller = GuideWindowController(guide)
        controller.onClose = onClose
        current = controller
        Settings.markSeen(guide.seenKey)
        controller.window.center()
        controller.window.makeKeyAndOrderFront(nil)
        activate()
    }

    static func hasBeenShown(_ guide: Guide) -> Bool { Settings.hasSeen(guide.seenKey) }

    private static func activate() {
        if #available(macOS 14, *) { NSApp.activate() } else { NSApp.activate(ignoringOtherApps: true) }
    }

    fileprivate struct Page {
        let title: String
        let detail: String
        let scene: GuideScene
    }

    private let guide: Guide
    private let pages: [Page]

    private let window: GuideWindow
    private let illustration = GuideIllustration()
    private let titleLabel = NSTextField(wrappingLabelWithString: "")
    private let detailLabel = NSTextField(wrappingLabelWithString: "")
    private let dots = PageDots()
    private let button = NSButton(title: "Continue", target: nil, action: nil)
    private let loginCheckbox = NSButton(checkboxWithTitle: "Open Peek when I log in (Recommended)", target: nil, action: nil)
    private var index = 0
    private var onClose: (() -> Void)?

    private init(_ guide: Guide) {
        self.guide = guide
        pages = guide.pages
        window = GuideWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 600),
                             styleMask: [.titled, .closable, .fullSizeContentView],
                             backing: .buffered, defer: false)
        super.init()
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.onArrow = { [weak self] forward in forward ? self?.next() : self?.back() }

        titleLabel.font = .systemFont(ofSize: 22, weight: .bold)
        titleLabel.alignment = .center
        titleLabel.maximumNumberOfLines = 2
        titleLabel.preferredMaxLayoutWidth = 440
        detailLabel.font = .systemFont(ofSize: 14)
        detailLabel.textColor = .secondaryLabelColor
        detailLabel.alignment = .center
        detailLabel.maximumNumberOfLines = 4
        detailLabel.preferredMaxLayoutWidth = 440
        dots.count = pages.count
        dots.isHidden = pages.count < 2

        button.bezelStyle = .push
        button.controlSize = .large
        button.keyEquivalent = "\r"
        button.target = self
        button.action = #selector(next)
        loginCheckbox.target = self
        loginCheckbox.action = #selector(toggleOpenAtLogin)
        loginCheckbox.alphaValue = 0

        let content = window.contentView!
        for view in [illustration, titleLabel, detailLabel, loginCheckbox, dots, button] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }
        NSLayoutConstraint.activate([
            illustration.topAnchor.constraint(equalTo: content.topAnchor, constant: 52),
            illustration.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            illustration.widthAnchor.constraint(equalToConstant: GuideLayout.size.width),
            illustration.heightAnchor.constraint(equalToConstant: GuideLayout.size.height),
            titleLabel.topAnchor.constraint(equalTo: illustration.bottomAnchor, constant: 30),
            titleLabel.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            titleLabel.widthAnchor.constraint(equalToConstant: 440),
            detailLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),
            detailLabel.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            detailLabel.widthAnchor.constraint(equalToConstant: 440),
            button.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -30),
            button.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            button.widthAnchor.constraint(equalToConstant: 200),
            dots.bottomAnchor.constraint(equalTo: button.topAnchor, constant: -22),
            dots.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            dots.heightAnchor.constraint(equalToConstant: 8),
            loginCheckbox.bottomAnchor.constraint(equalTo: dots.topAnchor, constant: -22),
            loginCheckbox.centerXAnchor.constraint(equalTo: content.centerXAnchor),
        ])
        show(page: 0, animated: false)
    }

    @objc private func next() {
        guard index < pages.count - 1 else { return window.close() }
        show(page: index + 1, animated: true)
    }

    private func back() {
        guard index > 0 else { return }
        show(page: index - 1, animated: true)
    }

    private func show(page: Int, animated: Bool) {
        index = page
        let p = pages[page]
        dots.current = page
        let isLast = page == pages.count - 1
        button.title = isLast ? guide.lastButton : "Continue"
        let showsLogin = isLast && guide.offersOpenAtLogin
        if showsLogin { loginCheckbox.state = LoginItem.isOn ? .on : .off }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = animated ? 0.2 : 0
            loginCheckbox.animator().alphaValue = showsLogin ? 1 : 0
        }
        loginCheckbox.isEnabled = showsLogin
        illustration.play(p.scene, animated: animated)
        guard animated else {
            titleLabel.stringValue = p.title
            detailLabel.stringValue = p.detail
            return
        }
        // Crossfade the words with the picture.
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.12
            titleLabel.animator().alphaValue = 0
            detailLabel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            guard let self else { return }
            self.titleLabel.stringValue = p.title
            self.detailLabel.stringValue = p.detail
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.2
                self.titleLabel.animator().alphaValue = 1
                self.detailLabel.animator().alphaValue = 1
            }
        })
    }

    @objc private func toggleOpenAtLogin() {
        LoginItem.set(loginCheckbox.state == .on)
        loginCheckbox.state = LoginItem.isOn ? .on : .off  // shows what actually happened
    }

    func windowWillClose(_ notification: Notification) {
        illustration.stop()
        let done = onClose
        GuideWindowController.current = nil
        done?()
    }
}

/// The guide's window: ← and → page through it, Esc closes it.
private final class GuideWindow: NSWindow {
    var onArrow: ((Bool) -> Void)?

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 123: onArrow?(false)  // ←
        case 124: onArrow?(true)   // →
        default: super.keyDown(with: event)
        }
    }

    override func cancelOperation(_ sender: Any?) { close() }
}

/// ● ○ ○ ○: which page you're on.
private final class PageDots: NSView {
    var count = 0 { didSet { invalidateIntrinsicContentSize(); needsDisplay = true } }
    var current = 0 { didSet { needsDisplay = true } }
    private let dot: CGFloat = 7, gap: CGFloat = 9

    override var intrinsicContentSize: NSSize {
        NSSize(width: CGFloat(count) * dot + CGFloat(max(count - 1, 0)) * gap, height: dot)
    }

    override func draw(_ dirtyRect: NSRect) {
        for i in 0..<count {
            (i == current ? NSColor.labelColor : NSColor.tertiaryLabelColor).setFill()
            NSBezierPath(ovalIn: NSRect(x: CGFloat(i) * (dot + gap), y: 0, width: dot, height: dot)).fill()
        }
    }
}
