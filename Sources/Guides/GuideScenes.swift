import AppKit

/// What happens in each animation of the guides, as a function of time.
/// `GuideIllustration` draws whatever pose a scene is in at a given moment.
enum GuideScene {
    case welcome     // the card resting under the notch
    case hover       // hover the notch, the card opens; leave, it closes
    case move        // drag to move, drag a corner to resize
    case snapshot    // click the shutter: flash, thumbnail
    case ringLight   // turn on Ring Light from the menu: the screen edge lights up
    case guides      // the path from the notch to the card, kept and strayed from

    /// Seconds per loop; the welcome scene plays once and holds.
    var length: Double {
        switch self {
        case .welcome: return .infinity
        case .hover: return 4.4
        case .move: return 5.8
        case .snapshot: return 4.6
        case .ringLight: return 6.2
        case .guides: return 5.0
        }
    }

    /// The pose `time` seconds after the scene started, looping. The cursor fades out at the end of
    /// each loop and back in at the start, so the restart is never a jump.
    func pose(at time: Double) -> GuidePose {
        guard length.isFinite else { return pose(t: time) }
        let t = time.truncatingRemainder(dividingBy: length)
        var p = pose(t: t)
        p.cursorAlpha *= ramp(t, 0, 0.25) * (1 - ramp(t, length - 0.3, length))
        return p
    }

    private func pose(t: Double) -> GuidePose {
        let display = GuideLayout.display, notchBottom = GuideLayout.notchBottom
        let peekIcon = GuideLayout.peekIcon, aspect = CardShape.aspect
        var p = GuidePose()
        let home = GuideLayout.homeCard
        let center = CGPoint(x: home.midX, y: home.midY)
        let shutterSpot = CGPoint(x: home.maxX - 9, y: home.minY + 9)
        let away = CGPoint(x: 320, y: 64)

        switch self {
        case .welcome:
            p.cursorAlpha = 0
            let open = ramp(t, 0.5, 0.85)
            p.cardAlpha = open
            p.cardScale = 0.94 + 0.06 * open

        case .hover:
            p.cursor = track(t, [(0, CGPoint(x: 290, y: 70)), (0.9, CGPoint(x: display.width / 2 + 6, y: notchBottom + 5)),
                                 (1.4, CGPoint(x: display.width / 2 + 6, y: notchBottom + 5)),
                                 (1.9, CGPoint(x: center.x + 12, y: center.y)), (2.6, CGPoint(x: center.x + 12, y: center.y)),
                                 (3.2, away)])
            let open = ramp(t, 1.0, 1.25), shut = ramp(t, 2.85, 3.0)
            p.cardAlpha = open * (1 - shut)
            p.cardScale = shut > 0 ? 1 - 0.03 * shut : 0.94 + 0.06 * open
            p.hover = ramp(t, 1.7, 1.9) * (1 - ramp(t, 2.75, 2.85))

        case .move:
            // Drag the middle: the card follows the cursor.
            let drag = track(t, [(0.8, .zero), (1.7, CGPoint(x: -65, y: -39))])
            let moved = t < 4.9 ? home.offsetBy(dx: drag.x, dy: drag.y) : home
            // Then drag the bottom-right corner: the top-left stays put.
            let width = t < 4.9 ? track(t, [(2.7, CGPoint(x: home.width, y: 0)), (3.6, CGPoint(x: 172, y: 0))]).x : home.width
            p.card = CGRect(x: moved.minX, y: moved.maxY - width * aspect, width: width, height: width * aspect)
            let grab = center, dropped = CGPoint(x: center.x - 65, y: center.y - 39)
            let corner = CGPoint(x: moved.minX + home.width, y: moved.maxY - home.height)
            let grown = CGPoint(x: moved.minX + 172, y: moved.maxY - 172 * aspect)
            p.cursor = track(t, [(0, CGPoint(x: 270, y: 90)), (0.6, grab), (0.8, grab), (1.7, dropped), (1.9, dropped),
                                 (2.5, corner), (2.7, corner), (3.6, grown), (3.8, grown), (4.5, away)])
            p.pressed = (0.75..<1.85).contains(t) || (2.65..<3.75).contains(t)
            p.resizing = (2.4..<3.9).contains(t)
            // Fade out at the end and back in at the start spot, ready for the next loop.
            p.cardAlpha = 1 - ramp(t, 4.6, 4.9) + ramp(t, 5.2, 5.6)
            p.hover = t < 4.2 ? 1 : 0

        case .snapshot:
            p.cursor = track(t, [(0, center), (0.3, center), (1.0, shutterSpot), (2.8, shutterSpot), (3.6, center)])
            p.cardAlpha = 1
            p.hover = 1
            p.shutterPressed = (1.15..<1.3).contains(t)
            p.pressed = p.shutterPressed
            p.flash = ramp(t, 1.2, 1.26) * (1 - ramp(t, 1.26, 1.65))
            p.thumbnail = ramp(t, 1.4, 1.75) * (1 - ramp(t, 3.4, 3.75))

        case .guides:
            // The card sits away from the notch, so the path to it is easy to see.
            let card = home.offsetBy(dx: -100, dy: -78)
            let notchSpot = CGPoint(x: display.width / 2 + 4, y: notchBottom + 4)
            let inCard = CGPoint(x: card.midX + 10, y: card.midY)
            let offPath = CGPoint(x: 300, y: 140)
            p.card = card
            p.guideApex = notchSpot
            // 1. Head for the card: it stays open the whole way.
            // 2. Leave the card: it closes. Back at the notch: it opens again.
            // 3. Head off to the side, out of the lines: it closes. Back to the notch: it opens.
            p.cursor = track(t, [(0, notchSpot), (0.3, notchSpot), (1.3, inCard), (1.8, inCard), (2.4, notchSpot),
                                 (2.8, notchSpot), (3.4, offPath), (3.7, offPath), (4.4, notchSpot)])
            let shut1 = ramp(t, 1.95, 2.1), open1 = ramp(t, 2.45, 2.65)
            let shut2 = ramp(t, 3.0, 3.15), open2 = ramp(t, 4.45, 4.65)
            p.cardAlpha = t < 2.3 ? 1 - shut1 : (t < 2.9 ? open1 : (t < 4.4 ? 1 - shut2 : open2))
            // The lines show while in the notch or on the way to the card, not once you're in it.
            let arrived = ramp(t, 1.2, 1.3) * (1 - ramp(t, 2.4, 2.5))
            let strayed = ramp(t, 3.0, 3.1) * (1 - ramp(t, 4.4, 4.5))
            p.guide = max(0, 1 - arrived - strayed)
            p.hover = (1.3..<1.95).contains(t) ? 1 : 0

        case .ringLight:
            // Open the menu, flip the Ring Light switch: the menu stays open while the light and
            // the camera show. Click away and the menu closes, and the preview with it.
            let toggle = GuideLayout.ringSwitch
            let desktop = CGPoint(x: 120, y: 40)
            p.cursor = track(t, [(0, CGPoint(x: 250, y: 120)), (0.8, CGPoint(x: peekIcon.x + 1, y: peekIcon.y - 1)),
                                 (1.1, CGPoint(x: peekIcon.x + 1, y: peekIcon.y - 1)), (1.7, toggle), (2.6, toggle),
                                 (3.4, desktop), (4.4, desktop), (5.0, CGPoint(x: 250, y: 120))])
            p.pressed = (0.95..<1.08).contains(t) || (1.9..<2.03).contains(t) || (3.9..<4.03).contains(t)
            p.menu = ramp(t, 1.0, 1.15) * (1 - ramp(t, 4.0, 4.15))
            p.ringOn = ramp(t, 1.96, 2.12)
            p.card = GuideLayout.ringLightCard
            let preview = ramp(t, 2.1, 2.45) * (1 - ramp(t, 4.05, 4.4))
            p.neon = preview
            p.cardAlpha = preview
        }
        return p
    }
}

/// Everything that moves in a guide animation, at one moment.
struct GuidePose {
    var cursor = CGPoint(x: 300, y: 70)
    var cursorAlpha: CGFloat = 1
    var pressed = false
    var resizing = false
    var card = GuideLayout.homeCard
    var cardAlpha: CGFloat = 0
    var cardScale: CGFloat = 1
    var hover: CGFloat = 0           // pin outline and shutter showing
    var shutterPressed = false
    var flash: CGFloat = 0
    var thumbnail: CGFloat = 0       // 0 off to the right, 1 in place
    var menu: CGFloat = 0
    var ringOn: CGFloat = 0          // the Ring Light switch in the menu, 0 off to 1 on
    var neon: CGFloat = 0
    var guide: CGFloat = 0           // the guide lines showing
    var guideApex = CGPoint.zero     // where the cursor left the notch
}

/// The drawn MacBook's measurements. The laptop is in the illustration's coordinates (y up);
/// everything on its screen is in the screen's own coordinates.
enum GuideLayout {
    static let size = CGSize(width: 480, height: 300)
    static let bezel = CGRect(x: 48, y: 34, width: 384, height: 252)
    static let displayFrame = bezel.insetBy(dx: 7, dy: 7)
    static let base = CGRect(x: 22, y: 22, width: 436, height: 12)

    static let display = CGSize(width: displayFrame.width, height: displayFrame.height)
    static let menuBarHeight: CGFloat = 11
    static var notchBottom: CGFloat { display.height - menuBarHeight }
    /// The card's default spot, just below the notch.
    static var homeCard: CGRect {
        let w: CGFloat = 112, h = w * CardShape.aspect
        return CGRect(x: display.width / 2 - w / 2, y: notchBottom - 5 - h, width: w, height: h)
    }
    static let peekIcon = CGPoint(x: 296, y: display.height - menuBarHeight / 2)

    /// Peek's menu, dropped down from its icon. Rows are 10 tall; see `GuideIllustration.buildMenu`.
    static var menuFrame: CGRect {
        let size = CGSize(width: 100, height: 150)
        return CGRect(x: peekIcon.x - size.width + 18, y: notchBottom - 2 - size.height,
                      width: size.width, height: size.height)
    }
    /// Distance from the menu's top to the top of the Ring Light row.
    static let ringRowTop: CGFloat = 50.5
    /// The Ring Light switch, at the row's right end.
    static var ringSwitch: CGPoint {
        CGPoint(x: menuFrame.maxX - 13, y: menuFrame.maxY - ringRowTop - 5)
    }
    /// Where the card is in the Ring Light scene: to the left, clear of the menu.
    static var ringLightCard: CGRect { homeCard.offsetBy(dx: -60, dy: 0) }
}

// MARK: - Timing

/// 0 before `a`, 1 after `b`, easing in and out between.
private func ramp(_ t: Double, _ a: Double, _ b: Double) -> CGFloat {
    guard t > a else { return 0 }
    guard t < b else { return 1 }
    return smoothstep(CGFloat((t - a) / (b - a)))
}

/// Where a point is at time `t`, moving between keyframes with easing, holding at the ends.
private func track(_ t: Double, _ keys: [(Double, CGPoint)]) -> CGPoint {
    guard let first = keys.first, let last = keys.last else { return .zero }
    if t <= first.0 { return first.1 }
    for (a, b) in zip(keys, keys.dropFirst()) where t < b.0 {
        let k = ramp(t, a.0, b.0)
        return CGPoint(x: a.1.x + (b.1.x - a.1.x) * k, y: a.1.y + (b.1.y - a.1.y) * k)
    }
    return last.1
}
