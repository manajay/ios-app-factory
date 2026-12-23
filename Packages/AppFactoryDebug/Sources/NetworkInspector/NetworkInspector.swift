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
}
