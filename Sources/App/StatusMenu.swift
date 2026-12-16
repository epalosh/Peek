import AppKit

/// Peek's menu, from the menu bar icon or a right-click on the card:
///
///     Enable                       [switch]
///     Allow camera access…         (only when access is off)
///     Ring Light                   [switch]   (the menu stays open)
///       Warmth      ────○────    (greyed out while Ring Light is off)
///       Brightness  ──────○──    (a thin ring … the whole screen)
///       Dim Screen  ○────────    (darkens everything else, on every screen)
///     ─────────
///     Settings
///       Pin
///       Show Guide Lines
///       Enable at Login
///       Reset Card Position
///       Adjust Hover Area…
///     ─────────
///     Tutorial
///     Show Snapshots Folder        (Pictures → Peek)
///     ─────────
///     Lifetime peeks: 1,284
///     ─────────
///     Quit                       ⌘Q
///
/// While Peek is off, everything it controls is greyed out; Enable at Login, the tutorial,
/// the snapshots folder and Quit still work.
final class StatusMenu: NSObject, NSMenuDelegate {
    let menu = NSMenu()
    /// The switch changed, so the menu bar icon can dim or brighten.
    var onEnabledChanged: (() -> Void)?

    private let controller: PeekController
    private let header = SwitchRow(title: "Enable", style: .header, height: 32)
    private let cameraItem = NSMenuItem(title: "Allow camera access…", action: nil, keyEquivalent: "")
    private let ringLightRow = SwitchRow(title: "Ring Light", style: .header, height: 26)
    private let warmthRow = SliderRow(title: "Warmth")
    private let brightnessRow = SliderRow(title: "Brightness")
    private let dimRow = SliderRow(title: "Dim Screen")
    private let pinItem = NSMenuItem(title: "Pin", action: nil, keyEquivalent: "")
    private let guideLinesItem = NSMenuItem(title: "Show Guide Lines", action: nil, keyEquivalent: "")
    private let resetItem = NSMenuItem(title: "Reset Card Position", action: nil, keyEquivalent: "")
    private let hoverAreaItem = NSMenuItem(title: "Adjust Hover Area…", action: nil, keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Enable at Login", action: nil, keyEquivalent: "")
    private let lifetimeItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    /// The light and the camera are up while the ring light is being set up; they go away
    /// when the menu closes.
    private var previewing = false

    init(controller: PeekController) {
        self.controller = controller
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false  // items are enabled and disabled here

        menu.addItem(viewItem(header))
        header.onToggle = { [weak self] on in self?.setEnabled(on) }
        cameraItem.isHidden = true
        menu.addItem(action(cameraItem, #selector(openCameraSettings)))
        menu.addItem(viewItem(ringLightRow))
        ringLightRow.onToggle = { [weak self] on in self?.setRingLight(on) }
        menu.addItem(viewItem(warmthRow))
        warmthRow.onChange = { [weak self] value in self?.adjustRingLight { $0.warmth = value } }
        menu.addItem(viewItem(brightnessRow))
        brightnessRow.onChange = { [weak self] value in self?.adjustRingLight { $0.width = value } }
        menu.addItem(viewItem(dimRow))
        dimRow.onChange = { [weak self] value in self?.adjustRingLight { $0.dim = value } }

        menu.addItem(.separator())
        menu.addItem(sectionHeader("Settings"))
        menu.addItem(action(pinItem, #selector(togglePin)))
        menu.addItem(action(guideLinesItem, #selector(toggleGuideLines)))
        menu.addItem(action(loginItem, #selector(toggleOpenAtLogin)))
        menu.addItem(action(resetItem, #selector(resetCardPosition)))
        menu.addItem(action(hoverAreaItem, #selector(adjustHoverArea)))

        menu.addItem(.separator())
        menu.addItem(item("Tutorial", #selector(showTutorial)))
        menu.addItem(item("Show Snapshots Folder", #selector(showSnapshotsFolder)))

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
        guideLinesItem.state = controller.guideLines.isOn ? .on : .off
        let light = controller.ringLight
        ringLightRow.isOn = light.isOn
        warmthRow.value = light.warmth
        brightnessRow.value = light.width
        dimRow.value = light.dim
        updateEnabled()
        loginItem.state = LoginItem.isOn ? .on : .off
        lifetimeItem.title = PeekStats.lifetimeText
    }

    func menuDidClose(_ menu: NSMenu) {
        setPreviewing(false)
    }

    // MARK: - Actions

    private func setEnabled(_ on: Bool) {
        controller.setEnabled(on)
        if !on { setPreviewing(false) }
        updateEnabled()
        onEnabledChanged?()
    }

    /// Grey out what Peek controls while it's off, and the light's sliders while the light is off.
    private func updateEnabled() {
        let on = controller.isEnabled
        ringLightRow.isEnabled = on
        for item in [pinItem, guideLinesItem, resetItem, hoverAreaItem] { item.isEnabled = on }
        let sliders = on && controller.ringLight.isOn
        for row in [warmthRow, brightnessRow, dimRow] { row.isEnabled = sliders }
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
        updateEnabled()
        setPreviewing(on)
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

    @objc private func adjustHoverArea() {
        controller.editHoverArea()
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

    private func viewItem(_ view: NSView) -> NSMenuItem {
        let item = NSMenuItem()
        item.view = view
        return item
    }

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
