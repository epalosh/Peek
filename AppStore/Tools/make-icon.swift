import AppKit

/// Writes Peek's app icon (Aperture Glow) at every size the asset catalog needs. From the project folder:
///   swiftc -parse-as-library AppStore/Tools/IconArt.swift AppStore/Tools/make-icon.swift -o /tmp/make-icon && /tmp/make-icon
@main
enum MakeIcon {
    static func main() throws {
        let folder = URL(fileURLWithPath: "Resources/Assets.xcassets/AppIcon.appiconset")
        for size in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
                try png(IconArt.image(.apertureGlow, pixels: size * scale)).write(to: folder.appendingPathComponent(name))
            }
        }
        try png(IconArt.image(.apertureGlow, pixels: 1024)).write(to: URL(fileURLWithPath: "AppStore/icon-1024.png"))
        print("Wrote the app icon.")
    }

    static func png(_ image: CGImage) -> Data {
        NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
    }
}
