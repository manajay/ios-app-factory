import Foundation

/// URLProtocol for intercepting network requests
public final class NetworkInspectorProtocol: URLProtocol {

    private static let handledKey = "NetworkInspectorHandled"

    private var dataTask: URLSessionDataTask?
    private var responseData: Data?
    private var response: HTTPURLResponse?

    public override class func canInit(with request: URLRequest) -> Bool {
        // Avoid infinite loops
        if URLProtocol.property(forKey: handledKey, in: request) != nil {
            return false
        }
        return NetworkInspector.shared.isEnabled
    }

    public override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        return request
    }

    public override func startLoading() {
        // Mark request as handled
        let mutableRequest = (request as NSURLRequest).mutableCopy() as! NSMutableURLRequest
        URLProtocol.setProperty(true, forKey: NetworkInspectorProtocol.handledKey, in: mutableRequest)

        // Record request start
        let networkRequest = NetworkRequest(
            url: request.url!,
            method: request.httpMethod ?? "GET",
            headers: request.allHTTPHeaderFields ?? [:],
            body: request.httpBody
        )
        NetworkInspector.shared.recordRequest(networkRequest)

        // Create new task
        dataTask = URLSession.shared.dataTask(with: mutableRequest as URLRequest)
        dataTask?.resume()
    }

    public override func stopLoading() {
        dataTask?.cancel()
    }

    public override class func requestIsCacheEquivalent(_ a: URLRequest, to b: URLRequest) -> Bool {
        return super.requestIsCacheEquivalent(a, to: b)
    }
}

extension NetworkInspectorProtocol: URLSessionDataDelegate, URLSessionTaskDelegate {

    public func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        responseData = (responseData ?? Data()) + data
        client?.urlProtocol(self, didLoad: data)
    }

    public func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse) {
        self.response = response as? HTTPURLResponse
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    }

    public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error {
            client?.urlProtocol(self, didFailWithError: error)
        } else {
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    public func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        client?.urlProtocol(self, wasRedirectedTo: request, redirectResponse: response)
        completionHandler(request)
    }
}

/// Helper to install the network inspector protocol
public extension NetworkInspector {

    /// Install the URLProtocol to intercept all network requests
    static func install() {
        URLProtocol.registerClass(NetworkInspectorProtocol.self)
    }

    /// Uninstall the URLProtocol
    static func uninstall() {
        URLProtocol.unregisterClass(NetworkInspectorProtocol.self)
    }
}
