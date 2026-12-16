import Foundation

/// Everything Peek remembers between launches, in one place. Kept in UserDefaults, on this Mac only.
/// Keep the keys as they are: changing one forgets what people already chose.
enum Settings {
    private static let store = UserDefaults.standard

    private static func value<T>(_ key: String, default fallback: T) -> T {
        store.object(forKey: key) as? T ?? fallback
    }

    /// The menu's "Enable" switch.
    static var isEnabled: Bool {
        get { value("enabled", default: true) }
        set { store.set(newValue, forKey: "enabled") }
    }

    /// Draw the path the cursor can take from the notch to the card.
    static var showGuideLines: Bool {
        get { value("showAimGuides", default: false) }
        set { store.set(newValue, forKey: "showAimGuides") }
    }

    static var ringLightOn: Bool {
        get { value("ringLight.enabled", default: false) }
        set { store.set(newValue, forKey: "ringLight.enabled") }
    }

    /// 0 is cool daylight, 0.5 neutral white, 1 warm candlelight.
    static var ringLightWarmth: Double {
        get { value("ringLight.warmth", default: 0.55) }
        set { store.set(newValue, forKey: "ringLight.warmth") }
    }

    /// 0 is a thin ring around the edge, 0.5 a thick band, 1 the whole screen lit.
    /// (Stored as "width": it's how far the light reaches into the screen.)
    static var ringLightBrightness: Double {
        get { value("ringLight.width", default: 0.25) }
        set { store.set(newValue, forKey: "ringLight.width") }
    }

    /// 0 leaves the screens as they are; 1 darkens everything but the ring light as far as it goes.
    static var ringLightDim: Double {
        get { value("ringLight.dim", default: 0) }
        set { store.set(newValue, forKey: "ringLight.dim") }
    }

    /// Where hovering opens the card, if you've moved it off the notch.
    static var hoverArea: HoverArea? {
        get {
            guard let edge = store.string(forKey: "hoverArea.edge").flatMap(HoverArea.Edge.init) else { return nil }
            return HoverArea(edge: edge, position: CGFloat(store.double(forKey: "hoverArea.position")))
        }
        set {
            guard let area = newValue else {
                store.removeObject(forKey: "hoverArea.edge")
                store.removeObject(forKey: "hoverArea.position")
                return
            }
            store.set(area.edge.rawValue, forKey: "hoverArea.edge")
            store.set(Double(area.position), forKey: "hoverArea.position")
        }
    }

    /// How many times the card has opened, ever.
    static var lifetimePeeks: Int {
        get { store.integer(forKey: "stats.count") }
        set { store.set(newValue, forKey: "stats.count") }
    }

    /// Where you left the card, or nil for the default spot under the notch.
    static var cardSpot: CardSpot? {
        get {
            guard store.bool(forKey: "card.saved") else { return nil }
            return CardSpot(width: CGFloat(store.double(forKey: "card.width")),
                            offsetFromCenter: CGFloat(store.double(forKey: "card.dx")),
                            distanceFromTop: CGFloat(store.double(forKey: "card.top")))
        }
        set {
            guard let spot = newValue else { return store.removeObject(forKey: "card.saved") }
            store.set(true, forKey: "card.saved")
            store.set(Double(spot.width), forKey: "card.width")
            store.set(Double(spot.offsetFromCenter), forKey: "card.dx")
            store.set(Double(spot.distanceFromTop), forKey: "card.top")
        }
    }

    /// Whether a one-time guide has been shown.
    static func hasSeen(_ guide: String) -> Bool { store.bool(forKey: guide) }
    static func markSeen(_ guide: String) { store.set(true, forKey: guide) }
}

/// The card's spot, measured from the screen's top center so it lands in the same place on any screen.
struct CardSpot {
    var width: CGFloat
    var offsetFromCenter: CGFloat  // the card's center, right of the screen's center
    var distanceFromTop: CGFloat   // the card's top edge, below the screen's top edge
}

/// The lifetime peek count shown in the menu.
enum PeekStats {
    static func record() {
        Settings.lifetimePeeks += 1
    }

    /// For example "Lifetime peeks: 1,284". A 64-bit count has room for any number of peeks.
    static var lifetimeText: String {
        let count = Settings.lifetimePeeks
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return "Lifetime peeks: " + (formatter.string(from: NSNumber(value: count)) ?? "\(count)")
    }
}
