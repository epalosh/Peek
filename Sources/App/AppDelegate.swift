import AppKit

/// Launch: the menu bar icon, the menu, the hover controller, and the first-run tutorial.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let controller = PeekController()
    private lazy var statusMenu = StatusMenu(controller: controller)
    private var statusItem: NSStatusItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // On a MacBook a crowded menu bar hides the newest icons behind the notch. Start Peek
        // beside the system icons (battery, Wi-Fi) instead of furthest left. This is only the
        // starting spot: ⌘-dragging the icon elsewhere saves over it.
        UserDefaults.standard.register(defaults: ["NSStatusItem Preferred Position Peek": 270])
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.autosaveName = "Peek"
        statusItem.button?.image = NSImage(systemSymbolName: "camera.aperture", accessibilityDescription: "Peek")
        statusItem.menu = statusMenu.menu
        statusMenu.onEnabledChanged = { [weak self] in self?.refreshIcon() }
        // The same menu on a right-click of the card, so it's reachable even if the icon is hidden.
        controller.contextMenu = statusMenu.menu

        controller.start()
        refreshIcon()

        // The first time, play the tutorial, then ask for the camera when it closes, so the two
        // never pile up. After that, ask right away, so the prompt never interrupts a hover.
        if GuideWindowController.hasBeenShown(.tutorial) {
            requestCamera()
        } else {
            GuideWindowController.show(.tutorial) { [weak self] in self?.requestCamera() }
        }
    }

    private func requestCamera() {
        Camera.requestAccess { [weak self] granted in
            self?.statusMenu.setCameraAccess(granted)
            if granted { self?.controller.prepareCamera() }
        }
    }

    /// The menu bar icon dims while Peek is off.
    private func refreshIcon() {
        statusItem.button?.appearsDisabled = !controller.isEnabled
    }
}
