import Foundation

/// Errors that can occur during resource loading.
public enum ResourceLoaderError: Error, Equatable, Sendable {
    case resourceNotFound(String)
    case invalidData(String)
    case networkError(String)
    case cacheMiss(String)
}

/// A loaded resource with its data and metadata.
public struct LoadedResource: Sendable, Equatable {
    public let data: Data
    public let url: URL?
    public let mimeType: String?

    public init(data: Data, url: URL? = nil, mimeType: String? = nil) {
        self.data = data
        self.url = url
        self.mimeType = mimeType
    }
}

/// Loads resources from various sources (bundle, file system, network).
/// Implementations can be composed using decorators (e.g., caching).
public protocol ResourceLoader: Sendable {
    func load(from url: URL) async throws -> LoadedResource
    func load(named name: String, extension: String?) async throws -> LoadedResource
}

public extension ResourceLoader {
    func load(named name: String) async throws -> LoadedResource {
        try await load(named: name, extension: nil)
    }
}
