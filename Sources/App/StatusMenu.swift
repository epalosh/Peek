import AppKit

/// Peek's menu, from the menu bar icon or a right-click on the card:
///
///     Enable Peek                  [switch]
///     Allow camera access…         (only when access is off)
///     Tutorial
///     Show Snapshots Folder        (Pictures → Peek)
///     ─────────
///     Settings
///       Ring Light               [switch]   (the menu stays open)
///         Warmth      ────○────    (greyed out while Ring Light is off)
///         Brightness  ──────○──
///       Pin
///       Show Guide Lines
///       Open at Login
///       Reset Card Position
///     ─────────
///     Lifetime peeks: 1,284
///     ─────────
///     Quit                       ⌘Q
final class StatusMenu: NSObject, NSMenuDelegate {
    let menu = NSMenu()
    /// The switch changed, so the menu bar icon can dim or brighten.
    var onEnabledChanged: (() -> Void)?

    private let controller: PeekController
    private let header = SwitchRow(title: "Enable Peek", style: .header)
    private let cameraItem = NSMenuItem(title: "Allow camera access…", action: nil, keyEquivalent: "")
    private let pinItem = NSMenuItem(title: "Pin", action: nil, keyEquivalent: "")
    private let guideLinesItem = NSMenuItem(title: "Show Guide Lines", action: nil, keyEquivalent: "")
    private let ringLightRow = SwitchRow(title: "Ring Light", style: .item)
    private let warmthRow = SliderRow(title: "Warmth")
    private let brightnessRow = SliderRow(title: "Brightness")
    private let warmthItem = NSMenuItem()
    private let brightnessItem = NSMenuItem()
    private let loginItem = NSMenuItem(title: "Open at Login", action: nil, keyEquivalent: "")
    private let lifetimeItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    /// The light and the camera are up while the ring light is being set up; they go away
    /// when the menu closes.
    private var previewing = false

    init(controller: PeekController) {
        self.controller = controller
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false  // items are enabled and disabled here

        let headerItem = NSMenuItem()
        headerItem.view = header
        header.onToggle = { [weak self] on in self?.setEnabled(on) }
        menu.addItem(headerItem)
        cameraItem.isHidden = true
        menu.addItem(action(cameraItem, #selector(openCameraSettings)))
        menu.addItem(item("Tutorial", #selector(showTutorial)))
        menu.addItem(item("Show Snapshots Folder", #selector(showSnapshotsFolder)))

        menu.addItem(.separator())
        menu.addItem(sectionHeader("Settings"))
        let ringLightItem = NSMenuItem()
        ringLightItem.view = ringLightRow
        ringLightRow.onToggle = { [weak self] on in self?.setRingLight(on) }
        menu.addItem(ringLightItem)
        warmthItem.view = warmthRow
        warmthRow.onChange = { [weak self] value in self?.adjustRingLight { $0.warmth = value } }
        menu.addItem(warmthItem)
        brightnessItem.view = brightnessRow
        brightnessRow.onChange = { [weak self] value in self?.adjustRingLight { $0.brightness = value } }
        menu.addItem(brightnessItem)
        menu.addItem(action(pinItem, #selector(togglePin)))
        menu.addItem(action(guideLinesItem, #selector(toggleGuideLines)))
        menu.addItem(action(loginItem, #selector(toggleOpenAtLogin)))
        menu.addItem(item("Reset Card Position", #selector(resetCardPosition)))

        menu.addItem(.separator())
        lifetimeItem.isEnabled = false  // read-only
        menu.addItem(lifetimeItem)

        menu.addItem(.separator())
        // Its own action rather than the standard terminate:, so macOS doesn't add an icon to it.
        menu.addItem(item("Quit", #selector(quit), key: "q"))
    }

    /// Show or hide "Allow camera access…".
    func setCameraAccess(_ granted: Bool) {
        cameraItem.isHidden = granted
    }

    // MARK: - NSMenuDelegate

    /// Bring the switch, checkmarks, sliders and count up to date each time the menu opens.
    func menuNeedsUpdate(_ menu: NSMenu) {
        header.isOn = controller.isEnabled
        cameraItem.isHidden = Camera.isAuthorized
        pinItem.state = controller.isPinned ? .on : .off
        pinItem.isEnabled = controller.isEnabled
        guideLinesItem.state = controller.guideLines.isOn ? .on : .off
        let light = controller.ringLight
        ringLightRow.isOn = light.isOn
        updateSliders()
        warmthRow.value = light.warmth
        brightnessRow.value = light.brightness
        loginItem.state = LoginItem.isOn ? .on : .off
        lifetimeItem.title = PeekStats.lifetimeText
    }

    func menuDidClose(_ menu: NSMenu) {
        setPreviewing(false)
    }

    // MARK: - Actions

    private func setEnabled(_ on: Bool) {
        controller.setEnabled(on)
        pinItem.isEnabled = on
        onEnabledChanged?()
    }

    @objc private func togglePin() {
        controller.setPinned(!controller.isPinned)
    }

    @objc private func toggleGuideLines() {
        controller.guideLines.isOn.toggle()
        // Each time they're turned on, explain what they show.
        if controller.guideLines.isOn {
            GuideWindowController.show(.guideLines)
        }
    }

    /// Turning the light on shows it with the camera until the menu closes, so the sliders
    /// can be set while you look. Turning it off puts both away.
    private func setRingLight(_ on: Bool) {
        controller.setRingLight(on)
        updateSliders()
        setPreviewing(on)
    }

    /// The sliders only work while the ring light is on.
    private func updateSliders() {
        warmthRow.isEnabled = controller.ringLight.isOn
        brightnessRow.isEnabled = controller.ringLight.isOn
    }

    /// Change a ring light setting, showing the light and the camera while you drag.
    private func adjustRingLight(_ change: (RingLight) -> Void) {
        change(controller.ringLight)
        setPreviewing(true)
    }

    private func setPreviewing(_ on: Bool) {
        guard on != previewing else { return }
        previewing = on
        controller.previewRingLight(on)
    }

    @objc private func toggleOpenAtLogin() {
        LoginItem.set(!LoginItem.isOn)
    }

    @objc private func resetCardPosition() {
        controller.resetPlacement()
    }

    @objc private func showTutorial() {
        GuideWindowController.show(.tutorial)
    }

    @objc private func showSnapshotsFolder() {
        Snapshot.showFolder()
    }

    @objc private func openCameraSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    // MARK: - Building items

    private func item(_ title: String, _ selector: Selector, key: String = "") -> NSMenuItem {
        action(NSMenuItem(title: title, action: nil, keyEquivalent: key), selector)
    }

    private func action(_ item: NSMenuItem, _ selector: Selector) -> NSMenuItem {
        item.target = self
        item.action = selector
        return item
    }

    private func sectionHeader(_ title: String) -> NSMenuItem {
        if #available(macOS 14, *) { return .sectionHeader(title: title) }
        let label = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        label.isEnabled = false
        return label
    }
}
