import Foundation

/// Loads resources from remote URLs using URLSession.
public struct RemoteResourceLoader: ResourceLoader {
    private let session: URLSession
    private let timeout: TimeInterval

    public init(session: URLSession = .shared, timeout: TimeInterval = 30) {
        self.session = session
        self.timeout = timeout
    }

    public func load(from url: URL) async throws -> LoadedResource {
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            return LoadedResource(data: data, url: url)
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw ResourceLoaderError.networkError("HTTP \(httpResponse.statusCode)")
        }

        return LoadedResource(data: data, url: url, mimeType: httpResponse.mimeType)
    }

    public func load(named name: String, extension ext: String?) async throws -> LoadedResource {
        throw ResourceLoaderError.invalidData("RemoteResourceLoader does not support named resources")
    }
}
