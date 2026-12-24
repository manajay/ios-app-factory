import Foundation
import VideoPlayerBackend

/// Describes the runtime environment the app is executing in.
public enum PlayerEnvironment: Sendable, Equatable {
    /// Running inside the iOS Simulator.
    case simulator
    /// Running on a physical device.
    case device
}

/// Factory protocol for creating `VideoPlayerBackend` instances.
///
/// Abstracting the factory behind a protocol lets tests inject a stub
/// backend and lets future phases swap in ijkplayer without touching
/// call sites.
public protocol VideoPlayerBackendFactory: Sendable {
    /// Create a new backend instance.
    func createBackend() -> any VideoPlayerBackend

    /// The environment the factory detected at construction time.
    var environment: PlayerEnvironment { get }
}

/// Environment-aware factory.
///
/// In Phase 1 the factory always returns an `AVPlayerBackend` — both on
/// the simulator and on device. Phase 3 will extend this to return an
/// `IJKPlayerBackend` on device while keeping `AVPlayerBackend` on the
/// simulator (see the requirements doc §9.2 "方案 C").
///
/// The environment detection is injected via the `environmentProvider`
/// closure so tests can override it without spinning up a simulator.
public final class SmartBackendFactory: VideoPlayerBackendFactory {
    public let environment: PlayerEnvironment

    private let environmentProvider: @Sendable () -> PlayerEnvironment

    /// Create a factory that auto-detects the environment.
    public convenience init() {
        self.init(environmentProvider: Self.defaultEnvironmentProvider)
    }

    /// Create a factory with an explicit environment provider (for tests).
    public init(environmentProvider: @escaping @Sendable () -> PlayerEnvironment) {
        self.environmentProvider = environmentProvider
        self.environment = environmentProvider()
    }

    public func createBackend() -> any VideoPlayerBackend {
        // Phase 1: always AVPlayer. Phase 3 will branch on `environment`.
        return AVPlayerBackend()
    }

    // MARK: - Default detection

    private static let defaultEnvironmentProvider: @Sendable () -> PlayerEnvironment = {
        #if targetEnvironment(simulator)
        return .simulator
        #else
        return .device
        #endif
    }
}
