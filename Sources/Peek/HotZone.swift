import AppKit

extension NSScreen {
    /// Where hovering opens the card: the notch on a MacBook, the top center of the menu bar elsewhere.
    var peekHotZone: NSRect {
        let notchHeight = safeAreaInsets.top
        if notchHeight > 0, let left = auxiliaryTopLeftArea, let right = auxiliaryTopRightArea {
            let width = frame.width - left.width - right.width
            // +2 so the very top pixel row counts too.
            return NSRect(x: frame.midX - width / 2, y: frame.maxY - notchHeight, width: width, height: notchHeight + 2)
        }
        let width: CGFloat = 200
        let height = NSStatusBar.system.thickness
        return NSRect(x: frame.midX - width / 2, y: frame.maxY - height, width: width, height: height + 2)
    }

    /// The screen whose hot zone contains the point, if any.
    static func withHotZone(containing point: NSPoint) -> NSScreen? {
        screens.first { $0.peekHotZone.contains(point) }
    }
}
