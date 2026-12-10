import Foundation

/// Everything Peek remembers between launches, in one place. Kept in UserDefaults, on this Mac only.
/// The keys are the ones Peek has always used, so choices saved by earlier versions carry over.
enum Settings {
    private static let store = UserDefaults.standard

    private static func value<T>(_ key: String, default fallback: T) -> T {
        store.object(forKey: key) as? T ?? fallback
    }

    /// The menu's "Enable Peek" switch.
    static var isEnabled: Bool {
        get { value("enabled", default: true) }
        set { store.set(newValue, forKey: "enabled") }
    }

    /// Draw the path the cursor can take from the notch to the card.
    static var showGuideLines: Bool {
        get { value("showAimGuides", default: false) }
        set { store.set(newValue, forKey: "showAimGuides") }
    }

    static var fillLightOn: Bool {
        get { value("fillLight.enabled", default: false) }
        set { store.set(newValue, forKey: "fillLight.enabled") }
    }

    /// 0 is cool daylight, 0.5 neutral white, 1 warm candlelight.
    static var fillLightWarmth: Double {
        get { value("fillLight.warmth", default: 0.55) }
        set { store.set(newValue, forKey: "fillLight.warmth") }
    }

    /// 0 is a slim, softer tube; 1 is a thick tube with a wide glow.
    static var fillLightBrightness: Double {
        get { value("fillLight.brightness", default: 0.8) }
        set { store.set(newValue, forKey: "fillLight.brightness") }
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
