import Foundation

/// Protocol for share providers.
public protocol ShareProvider: AnyObject {
    /// The platform this provider supports.
    var platform: SharePlatform { get }

    /// Whether this provider is available (e.g., SDK installed, app available).
    var isAvailable: Bool { get }

    /// Whether this provider supports the given content type.
    func canShare(_ content: ShareContent) -> Bool

    /// Share the content.
    func share(_ content: ShareContent, completion: @escaping (ShareResult) -> Void)
}

// MARK: - ShareManager

/// Central manager for sharing operations.
public final class ShareManager: @unchecked Sendable {

    /// Shared instance.
    public static let shared = ShareManager()

    private let lock = NSLock()
    private var providers: [SharePlatform: ShareProvider] = [:]

    /// Create a new ShareManager instance.
    public init() {
        registerDefaultProviders()
    }

    /// Register a share provider.
    public func register(provider: ShareProvider) {
        lock.lock()
        defer { lock.unlock() }
        providers[provider.platform] = provider
    }

    /// Unregister a provider.
    public func unregister(platform: SharePlatform) {
        lock.lock()
        defer { lock.unlock() }
        providers.removeValue(forKey: platform)
    }

    /// Get provider for a platform.
    public func provider(for platform: SharePlatform) -> ShareProvider? {
        lock.lock()
        defer { lock.unlock() }
        return providers[platform]
    }

    /// Get all registered platforms.
    public var registeredPlatforms: [SharePlatform] {
        lock.lock()
        defer { lock.unlock() }
        return Array(providers.keys)
    }

    /// Get available platforms for content.
    public func availablePlatforms(for content: ShareContent) -> [SharePlatform] {
        lock.lock()
        defer { lock.unlock() }

        return providers
            .filter { $0.value.isAvailable && $0.value.canShare(content) }
            .map { $0.key }
            .sorted { $0.displayName < $1.displayName }
    }

    /// Share content via a specific platform.
    public func share(_ content: ShareContent, via platform: SharePlatform, completion: @escaping (ShareResult) -> Void) {
        guard let provider = provider(for: platform) else {
            completion(.notSupported)
            return
        }

        guard provider.isAvailable else {
            completion(.notSupported)
            return
        }

        guard provider.canShare(content) else {
            completion(.notSupported)
            return
        }

        provider.share(content, completion: completion)
    }

    // MARK: - Default Providers

    private func registerDefaultProviders() {
        #if canImport(UIKit)
        register(provider: SystemShareProvider())
        #endif
        register(provider: CopyToClipboardProvider())
    }
}

// MARK: - ShareError

/// Share errors.
public enum ShareError: Error, Equatable {
    case providerNotFound
    case providerNotAvailable
    case contentNotSupported
    case sharingFailed(String)
    case cancelled
}
