import Foundation

/// A caching decorator that wraps another ResourceLoader.
/// Caches loaded resources in memory up to a configurable limit.
public actor CachedResourceLoader: ResourceLoader {
    private let wrapped: any ResourceLoader
    private let maxItems: Int
    private var cache: [String: LoadedResource] = [:]
    private var accessOrder: [String] = []

    public init(wrapped: any ResourceLoader, maxItems: Int = 100) {
        self.wrapped = wrapped
        self.maxItems = max(1, maxItems)
    }

    public func load(from url: URL) async throws -> LoadedResource {
        let key = url.absoluteString
        if let cached = cache[key] {
            touch(key)
            return cached
        }
        let resource = try await wrapped.load(from: url)
        insert(key: key, resource: resource)
        return resource
    }

    public func load(named name: String, extension ext: String?) async throws -> LoadedResource {
        let key = "named:\(name).\(ext ?? "")"
        if let cached = cache[key] {
            touch(key)
            return cached
        }
        let resource = try await wrapped.load(named: name, extension: ext)
        insert(key: key, resource: resource)
        return resource
    }

    /// Returns the number of cached resources.
    public var cacheCount: Int { cache.count }

    /// Clears all cached resources.
    public func clearCache() {
        cache.removeAll()
        accessOrder.removeAll()
    }

    /// Removes a specific resource from cache.
    public func removeFromCache(url: URL) {
        let key = url.absoluteString
        cache.removeValue(forKey: key)
        accessOrder.removeAll { $0 == key }
    }

    // MARK: - Private

    private func insert(key: String, resource: LoadedResource) {
        if cache[key] == nil && cache.count >= maxItems {
            evict()
        }
        cache[key] = resource
        touch(key)
    }

    private func touch(_ key: String) {
        accessOrder.removeAll { $0 == key }
        accessOrder.append(key)
    }

    private func evict() {
        guard let oldest = accessOrder.first else { return }
        cache.removeValue(forKey: oldest)
        accessOrder.removeFirst()
    }
}
