import AppKit

/// Calls a closure once per screen refresh while running: a display link on macOS 14 and later
/// (up to 120 times a second on ProMotion screens), a 60 Hz timer before that.
final class FrameTicker: NSObject {
    private let tick: () -> Void
    private var link: AnyObject?
    private var timer: Timer?

    var isRunning: Bool { link != nil || timer != nil }

    /// Owners should capture themselves weakly in `tick`.
    init(_ tick: @escaping () -> Void) {
        self.tick = tick
    }

    /// Start, synced to the screen `view` is on.
    func start(in view: NSView) {
        guard !isRunning else { return }
        if #available(macOS 14, *) {
            let link = view.displayLink(target: self, selector: #selector(frame(_:)))
            link.add(to: .main, forMode: .common)
            self.link = link
        } else {
            let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in self?.tick() }
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        }
    }

    func stop() {
        if #available(macOS 14, *), let link = link as? CADisplayLink { link.invalidate() }
        link = nil
        timer?.invalidate()
        timer = nil
    }

    @objc private func frame(_ sender: AnyObject) { tick() }
}
