import Foundation

/// Hooks for observing and modifying requests. All methods have default no-op
/// implementations so conformers only implement the points they need.
public protocol NetworkInterceptor {
    func adapt(_ request: URLRequest) async throws -> URLRequest
    func didReceive(
        response: HTTPURLResponse?,
        data: Data?,
        error: Error?,
        for request: URLRequest
    ) async

    /// Called after a failed transport response. `attempt` starts at 1.
    func shouldRetry(
        response: HTTPURLResponse?,
        data: Data?,
        error: Error?,
        attempt: Int
    ) async -> Bool

    /// Delay before the retry proposed by this interceptor.
    func retryDelay(attempt: Int) async -> TimeInterval
}

public extension NetworkInterceptor {
    func adapt(_ request: URLRequest) async throws -> URLRequest { request }

    func didReceive(
        response: HTTPURLResponse?,
        data: Data?,
        error: Error?,
        for request: URLRequest
    ) async {}

    func shouldRetry(
        response: HTTPURLResponse?,
        data: Data?,
        error: Error?,
        attempt: Int
    ) async -> Bool { false }

    func retryDelay(attempt: Int) async -> TimeInterval { 0 }
}

/// Adds a bearer token to every request when the provider returns a token.
public struct AuthenticationInterceptor: NetworkInterceptor {
    private let tokenProvider: () -> String?

    public init(tokenProvider: @escaping () -> String?) {
        self.tokenProvider = tokenProvider
    }

    public func adapt(_ request: URLRequest) async throws -> URLRequest {
        guard let token = tokenProvider(), !token.isEmpty else { return request }
        var request = request
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return request
    }
}

/// Immutable response information delivered to ``NetworkLoggingInterceptor``.
public struct NetworkLogEvent {
    public let request: URLRequest
    public let httpResponse: HTTPURLResponse?
    public let data: Data?
    public let error: Error?

    public init(
        request: URLRequest,
        httpResponse: HTTPURLResponse?,
        data: Data?,
        error: Error?
    ) {
        self.request = request
        self.httpResponse = httpResponse
        self.data = data
        self.error = error
    }
}

/// Forwards request outcomes to a caller-owned logger or analytics component.
public struct NetworkLoggingInterceptor: NetworkInterceptor {
    private let handler: (NetworkLogEvent) -> Void

    public init(handler: @escaping (NetworkLogEvent) -> Void) {
        self.handler = handler
    }

    public func didReceive(
        response: HTTPURLResponse?,
        data: Data?,
        error: Error?,
        for request: URLRequest
    ) async {
        handler(NetworkLogEvent(request: request, httpResponse: response, data: data, error: error))
    }
}
