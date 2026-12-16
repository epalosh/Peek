import AppKit

enum MenuMetrics {
    /// Where the system draws menu item titles, so custom rows line up with "Pin" and the rest.
    static let titleInset: CGFloat = 24
}

/// A title with an on/off switch. Clicking it leaves the menu open, so settings under it can
/// be adjusted right away. A click anywhere on the row flips the switch.
///
/// `.header` is bold, like "Enable" and "Ring Light"; `.item` lines up with the other
/// item titles.
final class SwitchRow: NSView {
    enum Style { case header, item }

    var onToggle: ((Bool) -> Void)?
    var isOn: Bool {
        get { toggle.isOn }
        set { toggle.setOn(newValue, animated: false) }
    }
    /// Off greys out the row and ignores clicks.
    var isEnabled = true {
        didSet {
            label.textColor = isEnabled ? .labelColor : .tertiaryLabelColor
            toggle.alphaValue = isEnabled ? 1 : 0.4
        }
    }
    private let toggle: MenuSwitch
    private let label: NSTextField

    /// `height`: the row's height; header rows default to a bit taller than items.
    init(title: String, style: Style, height: CGFloat? = nil) {
        toggle = MenuSwitch(size: style == .header ? NSSize(width: 32, height: 18) : NSSize(width: 28, height: 16))
        label = NSTextField(labelWithString: title)
        super.init(frame: NSRect(x: 0, y: 0, width: 240, height: height ?? (style == .header ? 40 : 26)))
        switch style {
        case .header: label.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        case .item: label.font = .menuFont(ofSize: 0)
        }

        for view in [label, toggle] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: style == .header ? 14 : MenuMetrics.titleInset),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            toggle.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            toggle.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func mouseUp(with event: NSEvent) {
        guard isEnabled else { return }
        toggle.setOn(!toggle.isOn, animated: true)
        onToggle?(toggle.isOn)
    }
}

/// An on/off switch drawn in the accent color (blue unless changed in System Settings).
/// NSSwitch can't be used here: a menu bar app isn't the active app while its menu is open,
/// so NSSwitch draws itself grey even when on. Clicks go to the row that holds it.
final class MenuSwitch: NSView {
    private(set) var isOn = false
    private let size: NSSize
    private let track = CALayer()
    private let knob = CALayer()

    init(size: NSSize) {
        self.size = size
        super.init(frame: NSRect(origin: .zero, size: size))
        wantsLayer = true
        track.cornerRadius = size.height / 2
        track.borderWidth = 0.5
        knob.backgroundColor = NSColor.white.cgColor
        knob.shadowColor = NSColor.black.cgColor
        knob.shadowOpacity = 0.3
        knob.shadowRadius = 1
        knob.shadowOffset = CGSize(width: 0, height: -0.5)
        layer?.addSublayer(track)
        track.addSublayer(knob)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var intrinsicContentSize: NSSize { size }

    /// Clicks pass through to the row.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func setOn(_ on: Bool, animated: Bool) {
        isOn = on
        CATransaction.begin()
        CATransaction.setAnimationDuration(animated ? 0.18 : 0)
        CATransaction.setDisableActions(!animated)
        layoutLayers()
        CATransaction.commit()
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layoutLayers()
        CATransaction.commit()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        layoutLayers()
    }

    private func layoutLayers() {
        track.frame = bounds
        let inset: CGFloat = 1.5
        let side = bounds.height - inset * 2
        let x = isOn ? bounds.width - inset - side : inset
        knob.frame = CGRect(x: x, y: inset, width: side, height: side)
        knob.cornerRadius = side / 2
        effectiveAppearance.performAsCurrentDrawingAppearance {
            track.backgroundColor = (isOn ? NSColor.controlAccentColor : NSColor.labelColor.withAlphaComponent(0.12)).cgColor
            track.borderColor = (isOn ? NSColor.clear : NSColor.labelColor.withAlphaComponent(0.08)).cgColor
        }
    }
}

/// A labeled slider from 0 to 1 inside the menu, indented to line up with the item titles.
final class SliderRow: NSView {
    var onChange: ((Double) -> Void)?
    var value: Double {
        get { slider.doubleValue }
        set { slider.doubleValue = newValue }
    }
    /// Off greys out the label and the slider.
    var isEnabled: Bool {
        get { slider.isEnabled }
        set {
            slider.isEnabled = newValue
            slider.alphaValue = newValue ? 1 : 0.45
            label.textColor = newValue ? .secondaryLabelColor : .tertiaryLabelColor
        }
    }
    private let label: NSTextField
    private let slider = NSSlider(value: 0.5, minValue: 0, maxValue: 1, target: nil, action: nil)

    init(title: String) {
        label = NSTextField(labelWithString: title)
        super.init(frame: NSRect(x: 0, y: 0, width: 240, height: 26))
        label.font = .menuFont(ofSize: 12)
        label.textColor = .secondaryLabelColor
        slider.controlSize = .small
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(moved)

        for view in [label, slider] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MenuMetrics.titleInset),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            slider.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 104),
            slider.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            slider.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    @objc private func moved() {
        onChange?(slider.doubleValue)
    }
}
