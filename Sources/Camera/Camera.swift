import AVFoundation
import CoreImage
import QuartzCore

/// The webcam. It runs only while the card is opening or open, and stays warm for a few seconds
/// after, so the next peek is instant. Nothing is recorded; frames live in memory only.
///
/// Call `warmUp`, `coolDown` and read `isReady` and `lastFrame` on the main thread.
/// Capture itself happens on a private queue.
final class Camera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let session = AVCaptureSession()
    /// Real frames are flowing after a warm-up.
    var onReady: (() -> Void)?
    /// The camera turned off after cooling down.
    var onStopped: (() -> Void)?
    private(set) var isReady = false
    /// A small, blurred copy of the last frame, shown while the camera warms up next time.
    /// Only while it's recent: an old one would show a different room or a different you.
    var lastFrame: CGImage? {
        guard let rememberedAt, Date().timeIntervalSince(rememberedAt) < Self.lastFrameLifetime else { return nil }
        return remembered
    }
    private static let lastFrameLifetime: TimeInterval = 60 * 60
    private var remembered: CGImage?
    private var rememberedAt: Date?

    private var isOn = false
    private var pendingStop: DispatchWorkItem?

    private let queue = DispatchQueue(label: "peek.camera")
    private let ciContext = CIContext()
    // Touched only on `queue`.
    private var configured = false
    private var frameCount = 0
    private var latest: CVPixelBuffer?
    /// The first few frames after a start are often dark while exposure settles; wait them out.
    private let readyAfterFrames = 3

    // MARK: - Permission

    static var isAuthorized: Bool {
        AVCaptureDevice.authorizationStatus(for: .video) == .authorized
    }

    static func requestAccess(_ done: @escaping (Bool) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            done(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async { done(granted) }
            }
        default:
            done(false)
        }
    }

    // MARK: - On and off

    /// Set up the camera ahead of the first peek, so that peek starts as fast as the rest.
    /// Doesn't turn it on.
    func prepare() {
        guard Self.isAuthorized else { return }
        queue.async { self.configureIfNeeded() }
    }

    /// Start the camera, or keep it running if it was cooling down.
    func warmUp() {
        pendingStop?.cancel()
        pendingStop = nil
        guard !isOn else { return }
        isOn = true
        queue.async {
            self.configureIfNeeded()
            guard !self.session.isRunning else { return }
            self.frameCount = 0
            self.session.startRunning()
        }
    }

    /// Turn the camera off after `delay`, unless it's warmed up again before then.
    func coolDown(after delay: TimeInterval) {
        pendingStop?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.isOn = false
            self.isReady = false
            self.queue.async {
                if self.session.isRunning { self.session.stopRunning() }
                self.latest = nil
            }
            self.onStopped?()
        }
        pendingStop = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    // MARK: - Frames

    /// Keep a small, blurred, mirrored copy of the current frame for the next warm-up.
    func rememberLastFrame() {
        guard isReady else { return }
        queue.async {
            guard let buffer = self.latest else { return }
            let frame = CIImage(cvPixelBuffer: buffer).oriented(.upMirrored)
            let small = frame.transformed(by: CGAffineTransform(scaleX: 0.25, y: 0.25))
            let blurred = small.clampedToExtent().applyingGaussianBlur(sigma: 5).cropped(to: small.extent)
            let image = self.ciContext.createCGImage(blurred, from: small.extent)
            DispatchQueue.main.async {
                guard let image else { return }
                self.remembered = image
                self.rememberedAt = Date()
            }
        }
    }

    /// The current frame at full size, mirrored like the card and cropped to its shape
    /// (height ÷ width = `aspect`). Used for snapshots.
    func photo(aspect: CGFloat, _ done: @escaping (CGImage?) -> Void) {
        queue.async {
            var image: CGImage?
            if let buffer = self.latest {
                let frame = CIImage(cvPixelBuffer: buffer).oriented(.upMirrored)
                image = self.ciContext.createCGImage(frame, from: Self.centerCrop(frame.extent, aspect: aspect))
            }
            DispatchQueue.main.async { done(image) }
        }
    }

    /// The largest rectangle of the given shape centered in `rect`, on whole pixels.
    private static func centerCrop(_ rect: CGRect, aspect: CGFloat) -> CGRect {
        var crop = rect
        if rect.height / rect.width > aspect {
            crop.size.height = (rect.width * aspect).rounded()
            crop.origin.y = rect.minY + ((rect.height - crop.height) / 2).rounded()
        } else {
            crop.size.width = (rect.height / aspect).rounded()
            crop.origin.x = rect.minX + ((rect.width - crop.width) / 2).rounded()
        }
        return crop
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        latest = CMSampleBufferGetImageBuffer(sampleBuffer)
        frameCount += 1
        guard frameCount == readyAfterFrames else { return }
        DispatchQueue.main.async {
            guard self.isOn, !self.isReady else { return }
            self.isReady = true
            self.onReady?()
        }
    }

    private func configureIfNeeded() {
        guard !configured else { return }
        // Prefer the built-in camera over an iPhone (Continuity Camera).
        let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .unspecified)
            ?? AVCaptureDevice.default(for: .video)
        guard let device, let input = try? AVCaptureDeviceInput(device: device) else { return }
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)

        session.beginConfiguration()
        session.sessionPreset = .high
        if session.canAddInput(input) { session.addInput(input) }
        if session.canAddOutput(output) { session.addOutput(output) }
        session.commitConfiguration()
        configured = true
    }
}
