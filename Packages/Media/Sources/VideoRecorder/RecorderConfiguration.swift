import Foundation
import AVFoundation

/// Configuration for video recording.
public struct RecorderConfiguration: Sendable {
    /// Video resolution preset.
    public enum Preset: Sendable {
        case low        // 192x144
        case medium     // 480x360
        case high       // 1280x720
        case fullHD     // 1920x1080
        case ultraHD    // 3840x2160
        case custom(width: Int32, height: Int32)

        public var sessionPreset: AVCaptureSession.Preset {
            switch self {
            case .low: return .low
            case .medium: return .medium
            case .high: return .high
            case .fullHD: return .hd1920x1080
            case .ultraHD: return .hd4K3840x2160
            case .custom: return .high
            }
        }

        public var dimensions: (width: Int32, height: Int32) {
            switch self {
            case .low: return (192, 144)
            case .medium: return (480, 360)
            case .high: return (1280, 720)
            case .fullHD: return (1920, 1080)
            case .ultraHD: return (3840, 2160)
            case .custom(let w, let h): return (w, h)
            }
        }
    }

    /// Output directory for recorded segments.
    public var outputDirectory: URL

    /// Video resolution preset.
    public var preset: Preset

    /// Video codec type.
    public var codec: AVVideoCodecType

    /// Video bitrate in bits per second.
    public var videoBitrate: Int

    /// Audio bitrate in bits per second.
    public var audioBitrate: Int

    /// Frame rate.
    public var frameRate: Int32

    /// Maximum segment duration in seconds (0 = unlimited).
    public var maxSegmentDuration: TimeInterval

    /// Whether to record audio.
    public var recordAudio: Bool

    /// Preferred camera position.
    public var preferredPosition: AVCaptureDevice.Position

    public init(outputDirectory: URL) {
        self.outputDirectory = outputDirectory
        self.preset = .high
        self.codec = .h264
        self.videoBitrate = 6_000_000
        self.audioBitrate = 128_000
        self.frameRate = 30
        self.maxSegmentDuration = 0
        self.recordAudio = true
        self.preferredPosition = .back
    }
}
