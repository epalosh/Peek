import AppKit
import Metal

/// A layer filled with one color that can be brighter than white. On displays with extra
/// brightness headroom (the XDR displays on MacBook Pros), macOS raises the backlight to show it,
/// the way it does for HDR photos and video. Elsewhere it's an ordinary solid fill.
/// The shape comes from a mask set by the owner.
final class LightFill: CAMetalLayer {
    private static let gpu = MTLCreateSystemDefaultDevice()
    private static let commands = gpu?.makeCommandQueue()
    private static let linear = CGColorSpace(name: CGColorSpace.extendedLinearSRGB)!

    override init() {
        super.init()
        device = Self.gpu
        pixelFormat = .rgba16Float
        colorspace = Self.linear
        wantsExtendedDynamicRangeContent = true
        isOpaque = false
        // One color, so a tiny drawable stretched over the layer is enough.
        drawableSize = CGSize(width: 4, height: 4)
        contentsGravity = .resize
    }

    override init(layer: Any) {
        super.init(layer: layer)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Fill with `color`, `boost` times as bright (1 is normal white).
    func fill(_ color: CGColor, boost: CGFloat) {
        let c = color.converted(to: Self.linear, intent: .defaultIntent, options: nil)?.components ?? [1, 1, 1, 1]
        guard let commands = Self.commands, let drawable = nextDrawable(),
              let buffer = commands.makeCommandBuffer() else {
            backgroundColor = color
            return
        }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: Double(c[0] * boost), green: Double(c[1] * boost),
                                                            blue: Double(c[2] * boost), alpha: 1)
        buffer.makeRenderCommandEncoder(descriptor: pass)?.endEncoding()
        buffer.present(drawable)
        buffer.commit()
    }

    /// How much brighter than white `screen` can show, capped so warm colors keep their tint.
    static func boost(on screen: NSScreen?) -> CGFloat {
        min(max(screen?.maximumPotentialExtendedDynamicRangeColorComponentValue ?? 1, 1), 3)
    }
}
