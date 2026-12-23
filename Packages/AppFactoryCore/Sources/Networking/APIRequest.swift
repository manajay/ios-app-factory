import Foundation

/// HTTP methods supported by the networking layer.
public enum HTTPMethod: String, Sendable {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case patch = "PATCH"
    case delete = "DELETE"
}

public typealias CachePolicy = URLRequest.CachePolicy

/// A transport-independent description of an HTTP request.
public struct APIRequest {
    public let path: String
    public var method: HTTPMethod
    public var headers: [String: String]
    public var queryItems: [URLQueryItem]
    public var body: Data?
    public var timeoutInterval: TimeInterval
    public var cachePolicy: CachePolicy

    public init(
        path: String,
        method: HTTPMethod = .get,
        headers: [String: String] = [:],
        queryItems: [URLQueryItem] = [],
        body: Data? = nil,
        timeoutInterval: TimeInterval = 60,
        cachePolicy: CachePolicy = .useProtocolCachePolicy
    ) {
        self.path = path
        self.method = method
        self.headers = headers
        self.queryItems = queryItems
        self.body = body
        self.timeoutInterval = timeoutInterval
        self.cachePolicy = cachePolicy
    }
}

/// A decoded value together with HTTP response metadata.
public struct APIResponse<Value> {
    public let value: Value
    public let statusCode: Int
    public let headers: [String: String]

    public init(value: Value, statusCode: Int, headers: [String: String] = [:]) {
        self.value = value
        self.statusCode = statusCode
        self.headers = headers
    }

    /// Alias for `value`, useful when treating the response as a data envelope.
    public var data: Value { value }
}
