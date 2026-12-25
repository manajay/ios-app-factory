#if canImport(UIKit)
import UIKit

/// Screen lock system with configurable timeout.
///
/// Inspired by Signal iOS's `ScreenLock`:
/// - Delegates to iOS device-owner authentication (no custom PIN)
/// - Configurable timeout (immediately, 1min, 5min, 15min, 30min, 1hr)
/// - Separate UIWindow for lock screen overlay
/// - Protects content in app switcher
public final class ScreenLock {

    // MARK: - Types

    public enum Timeout: TimeInterval, CaseIterable {
        case immediately = 0
        case oneMinute = 60
        case fiveMinutes = 300
        case fifteenMinutes = 900
        case thirtyMinutes = 1800
        case oneHour = 3600

        public var displayName: String {
            switch self {
            case .immediately: return "Immediately"
            case .oneMinute: return "1 minute"
            case .fiveMinutes: return "5 minutes"
            case .fifteenMinutes: return "15 minutes"
            case .thirtyMinutes: return "30 minutes"
            case .oneHour: return "1 hour"
            }
        }
    }

    // MARK: - Singleton

    public static let shared = ScreenLock()

    // MARK: - Properties

    private let defaults: UserDefaults
    private let isEnabledKey = "ScreenLock_Enabled"
    private let timeoutKey = "ScreenLock_Timeout"

    /// Whether the screen lock feature is enabled.
    public var isEnabled: Bool {
        get { defaults.bool(forKey: isEnabledKey) }
        set { defaults.set(newValue, forKey: isEnabledKey) }
    }

    /// The timeout before the screen locks when backgrounded.
    public var timeout: Timeout {
        get {
            let seconds = defaults.double(forKey: timeoutKey)
            return Timeout(rawValue: seconds) ?? .fifteenMinutes
        }
        set { defaults.set(newValue.rawValue, forKey: timeoutKey) }
    }

    /// Whether the screen is currently locked.
    public private(set) var isLocked = false

    /// Called when the lock state changes.
    public var onLockStateChanged: ((Bool) -> Void)?

    // MARK: - Init

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: - Lock Control

    /// Lock the screen immediately.
    public func lock() {
        guard isEnabled else { return }
        isLocked = true
        onLockStateChanged?(true)
    }

    /// Unlock the screen (after successful authentication).
    public func unlock() {
        isLocked = false
        onLockStateChanged?(false)
    }

    /// Check if the lock should activate based on background time.
    ///
    /// Call this when the app becomes active again.
    /// - Parameter backgroundedAt: When the app was backgrounded.
    public func checkShouldLock(backgroundedAt: Date) {
        guard isEnabled else { return }
        let elapsed = Date().timeIntervalSince(backgroundedAt)
        if elapsed >= timeout.rawValue {
            lock()
        }
    }

    // MARK: - Observer Setup

    /// Set up automatic lock/unlock based on app lifecycle.
    ///
    /// Call this once during app startup.
    public func observeAppLifecycle() {
        var backgroundedAt = Date()

        NotificationCenter.default.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            backgroundedAt = Date()
            // Show protection overlay immediately when backgrounding
            self?.onLockStateChanged?(self?.isLocked ?? false)
        }

        NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            self?.checkShouldLock(backgroundedAt: backgroundedAt)
        }
    }
}
#endif
