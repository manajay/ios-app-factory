#if canImport(UIKit)
import AVFoundation
import UIKit
import PlaybackProgress
import VideoPlayerBackend

/// A `UIView` that renders video from a `VideoPlayerBackend`.
///
/// `VideoPlayerView` owns an `AVPlayerLayer` sublayer and forwards
/// playback commands to an injected `VideoPlayerController`. It is
/// backend-agnostic at the protocol level, but the current implementation
/// assumes the controller is backed by an `AVPlayerBackend` so it can
/// grab the underlying `AVPlayer` for the layer.
///
/// ## Usage
///
/// ```swift
/// let backend = AVPlayerBackend()
/// let controller = DefaultVideoPlayerController(backend: backend, config: .init())
/// let view = VideoPlayerView(frame: bounds, controller: controller)
/// parentView.addSubview(view)
/// try await controller.load(url: videoURL, videoID: "video-123")
/// ```
public final class VideoPlayerView: UIView {
    // MARK: - Public API

    /// The controller driving playback.
    public let controller: any VideoPlayerController

    /// The underlying `AVPlayerLayer`. Exposed so callers can configure
    /// advanced properties (e.g. `videoGravity`) directly.
    public var playerLayer: AVPlayerLayer {
        layer as! AVPlayerLayer
    }

    /// Current scaling mode. Setting this updates the layer's
    /// `videoGravity` immediately.
    public var scalingMode: VideoPlayerConfig.ScalingMode = .aspectFit {
        didSet {
            playerLayer.videoGravity = gravity(for: scalingMode)
        }
    }

    // MARK: - Init

    /// Create a view bound to the given controller.
    ///
    /// - Parameters:
    ///   - frame: View frame.
    ///   - controller: The controller that drives playback.
    ///   - scalingMode: Initial scaling mode. Defaults to `.aspectFit`.
    public init(
        frame: CGRect,
        controller: any VideoPlayerController,
        scalingMode: VideoPlayerConfig.ScalingMode = .aspectFit
    ) {
        self.controller = controller
        self.scalingMode = scalingMode
        super.init(frame: frame)
        backgroundColor = .black
        playerLayer.videoGravity = gravity(for: scalingMode)
        attachPlayerFromController()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: - UIView overrides

    public override class var layerClass: AnyClass {
        AVPlayerLayer.self
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer.frame = bounds
    }

    // MARK: - Private

    /// If the controller is backed by an `AVPlayerBackend`, attach its
    /// `AVPlayer` to the layer. Otherwise the layer stays black.
    private func attachPlayerFromController() {
        // The default controller exposes the backend via a typed accessor.
        guard let defaultController = controller as? DefaultVideoPlayerController else { return }
        guard let avBackend = defaultController.backend as? AVPlayerBackendProtocol else { return }
        playerLayer.player = avBackend.avPlayer
    }

    private func gravity(for mode: VideoPlayerConfig.ScalingMode) -> AVLayerVideoGravity {
        switch mode {
        case .aspectFit, .aspectFillNoCrop:
            return .resizeAspect
        case .aspectFill:
            return .resizeAspectFill
        case .resize:
            return .resize
        }
    }
}

/// Internal protocol so `VideoPlayerView` can grab the `AVPlayer` out of
/// an `AVPlayerBackend` without importing the concrete type.
public protocol AVPlayerBackendProtocol: AnyObject {
    var avPlayer: AVPlayer { get }
}

extension AVPlayerBackend: AVPlayerBackendProtocol {}
#endif
