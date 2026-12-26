import Foundation

/// Network request record for inspection
public struct NetworkRequest {
    public let id: UUID
    public let url: URL
    public let method: String
    public let headers: [String: String]
    public let body: Data?
    public let timestamp: Date
    public var response: NetworkResponse?
    public var error: Error?

    public init(url: URL, method: String, headers: [String: String] = [:], body: Data? = nil) {
        self.id = UUID()
        self.url = url
        self.method = method
        self.headers = headers
        self.body = body
        self.timestamp = Date()
    }
}

/// Network response record
public struct NetworkResponse {
    public let statusCode: Int
    public let headers: [String: String]
    public let data: Data?
    public let timestamp: Date

    public init(statusCode: Int, headers: [String: String] = [:], data: Data? = nil) {
        self.statusCode = statusCode
        self.headers = headers
        self.data = data
        self.timestamp = Date()
    }
}

/// Network inspector delegate for receiving request events
public protocol NetworkInspectorDelegate: AnyObject {
    func networkInspector(_ inspector: NetworkInspector, didStartRequest request: NetworkRequest)
    func networkInspector(_ inspector: NetworkInspector, didFinishRequest request: NetworkRequest)
    func networkInspector(_ inspector: NetworkInspector, didFailRequest request: NetworkRequest, error: Error)
}

/// Network inspector for capturing and inspecting network traffic
public final class NetworkInspector {

    public static let shared = NetworkInspector()

    public weak var delegate: NetworkInspectorDelegate?

    private var requests: [UUID: NetworkRequest] = [:]
    private let lock = NSLock()

    public var isEnabled: Bool = false

    private init() {}

    /// Enable network inspection
    public func enable() {
        isEnabled = true
    }

    /// Disable network inspection
    public func disable() {
        isEnabled = false
    }

    /// Record a new network request
    public func recordRequest(_ request: NetworkRequest) {
        guard isEnabled else { return }

        lock.lock()
        requests[request.id] = request
        lock.unlock()

        delegate?.networkInspector(self, didStartRequest: request)
    }

    /// Record a network response
    public func recordResponse(requestID: UUID, response: NetworkResponse) {
        guard isEnabled else { return }

        lock.lock()
        var request = requests[requestID]
        request?.response = response
        if let request = request {
            requests[requestID] = request
        }
        lock.unlock()

        if let request = request {
            delegate?.networkInspector(self, didFinishRequest: request)
        }
    }

    /// Record a network error
    public func recordError(requestID: UUID, error: Error) {
        guard isEnabled else { return }

        lock.lock()
        var request = requests[requestID]
        request?.error = error
        if let request = request {
            requests[requestID] = request
        }
        lock.unlock()

        if let request = request {
            delegate?.networkInspector(self, didFailRequest: request, error: error)
        }
    }

    /// Get all recorded requests
    public func getAllRequests() -> [NetworkRequest] {
        lock.lock()
        defer { lock.unlock() }
        return Array(requests.values).sorted { $0.timestamp > $1.timestamp }
    }

    /// Clear all recorded requests
    public func clearRequests() {
        lock.lock()
        requests.removeAll()
        lock.unlock()
    }

    /// Get request by ID
    public func getRequest(id: UUID) -> NetworkRequest? {
        lock.lock()
        defer { lock.unlock() }
        return requests[id]
    }

    /// Get requests filtered by criteria
    public func getRequests(
        host: String? = nil,
        method: String? = nil,
        statusCode: Int? = nil,
        failed: Bool? = nil,
        since: Date? = nil,
        limit: Int? = nil
    ) -> [NetworkRequest] {
        lock.lock()
        var result = Array(requests.values)
        lock.unlock()

        if let host = host {
            result = result.filter { $0.url.host?.contains(host) == true }
        }

        if let method = method {
            result = result.filter { $0.method.uppercased() == method.uppercased() }
        }

        if let statusCode = statusCode {
            result = result.filter { $0.response?.statusCode == statusCode }
        }

        if let failed = failed {
            if failed {
                result = result.filter { $0.error != nil || ($0.response?.statusCode ?? 0) >= 400 }
            } else {
                result = result.filter { $0.error == nil && ($0.response?.statusCode ?? 0) < 400 }
            }
        }

        if let since = since {
            result = result.filter { $0.timestamp >= since }
        }

        result.sort { $0.timestamp > $1.timestamp }

        if let limit = limit, result.count > limit {
            result = Array(result.prefix(limit))
        }

        return result
    }

    /// Get network statistics
    public func getStats() -> NetworkStats {
        lock.lock()
        let allRequests = Array(requests.values)
        lock.unlock()

        var totalRequests = 0
        var successfulRequests = 0
        var failedRequests = 0
        var pendingRequests = 0
        var totalBytesSent: Int64 = 0
        var totalBytesReceived: Int64 = 0
        var byHost: [String: Int] = [:]
        var byMethod: [String: Int] = [:]
        var byStatusCode: [Int: Int] = [:]

        for request in allRequests {
            totalRequests += 1

            if let error = request.error {
                _ = error
                failedRequests += 1
            } else if let response = request.response {
                if response.statusCode < 400 {
                    successfulRequests += 1
                } else {
                    failedRequests += 1
                }
                byStatusCode[response.statusCode, default: 0] += 1
                totalBytesReceived += Int64(response.data?.count ?? 0)
            } else {
                pendingRequests += 1
            }

            totalBytesSent += Int64(request.body?.count ?? 0)

            if let host = request.url.host {
                byHost[host, default: 0] += 1
            }

            byMethod[request.method, default: 0] += 1
        }

        return NetworkStats(
            totalRequests: totalRequests,
            successfulRequests: successfulRequests,
            failedRequests: failedRequests,
            pendingRequests: pendingRequests,
            totalBytesSent: totalBytesSent,
            totalBytesReceived: totalBytesReceived,
            byHost: byHost,
            byMethod: byMethod,
            byStatusCode: byStatusCode
        )
    }
}

/// Network statistics
public struct NetworkStats: Codable {
    public let totalRequests: Int
    public let successfulRequests: Int
    public let failedRequests: Int
    public let pendingRequests: Int
    public let totalBytesSent: Int64
    public let totalBytesReceived: Int64
    public let byHost: [String: Int]
    public let byMethod: [String: Int]
    public let byStatusCode: [Int: Int]
}
