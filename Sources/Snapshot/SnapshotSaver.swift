import AppKit
import UniformTypeIdentifiers

/// Saves Peek snapshots to Pictures → Peek, named like Mac screenshots ("Peek 2026-12-10 at
/// 2.30.15 PM.png"), with the screenshot shutter sound and a floating thumbnail.
enum Snapshot {
    /// ~/Pictures/Peek, where every snapshot goes. Created when first needed.
    static var folder: URL {
        let pictures = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures")
        // In the App Store sandbox, Pictures is a link to the real folder; use the real one.
        return pictures.resolvingSymlinksInPath().appendingPathComponent("Peek", isDirectory: true)
    }

    static func save(_ image: CGImage, near screen: NSScreen) {
        guard let folder = makeFolder() else { return NSSound.beep() }
        let url = uniqueURL(in: folder, base: baseName(), ext: "png")
        guard write(image, to: url) else {
            NSLog("Peek snapshot: could not write %@", url.path)
            return NSSound.beep()
        }
        SnapshotThumbnail.show(image, file: url, on: screen)
    }

    /// Open Pictures → Peek in Finder (creating it if there are no snapshots yet).
    static func showFolder() {
        guard let folder = makeFolder() else { return NSSound.beep() }
        NSWorkspace.shared.open(folder)
    }

    /// The camera-shutter sound macOS plays for screenshots, unless interface sounds are turned off.
    static func playShutter() {
        guard UserDefaults.standard.object(forKey: "com.apple.sound.uiaudio.enabled") as? Bool ?? true else { return }
        let path = "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/system/Screen Capture.aif"
        NSSound(contentsOfFile: path, byReference: true)?.play()
    }

    // MARK: - Files

    private static func makeFolder() -> URL? {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            return folder
        } catch {
            NSLog("Peek snapshot: could not create %@: %@", folder.path, error.localizedDescription)
            return nil
        }
    }

    /// "Peek 2026-12-10 at 2.30.15 PM", formatted like "Screenshot 2026-12-10 at 2.30.15 PM".
    private static func baseName() -> String {
        let now = Date()
        let day = DateFormatter()
        day.dateFormat = "yyyy-MM-dd"
        let time = DateFormatter()
        time.dateStyle = .none
        time.timeStyle = .medium
        let clock = time.string(from: now).replacingOccurrences(of: ":", with: ".")
        return "Peek \(day.string(from: now)) at \(clock)"
    }

    /// "Name.png", then "Name 2.png", "Name 3.png"… if taken.
    private static func uniqueURL(in folder: URL, base: String, ext: String) -> URL {
        var url = folder.appendingPathComponent(base).appendingPathExtension(ext)
        var n = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("\(base) \(n)").appendingPathExtension(ext)
            n += 1
        }
        return url
    }

    private static func write(_ image: CGImage, to url: URL) -> Bool {
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { return false }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination)
    }
}
