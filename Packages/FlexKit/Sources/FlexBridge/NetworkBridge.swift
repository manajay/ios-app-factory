import Foundation
import Alamofire
import JavaScriptCore
import FlexRuntime

/// Errors that can occur during network operations.
public enum NetworkBridgeError: Error, Sendable {
    case invalidURL(String)
    case requestFailed(String)
    case decodingFailed(String)
}

/// Bridge API for network operations using Alamofire.
///
/// Provides JavaScript-callable methods for HTTP requests.
///
/// TypeScript interface:
/// ```typescript
/// interface NetworkAPI {
///   httpGet(url: string, options?: RequestOptions): Promise<Response>;
///   httpPost(url: string, options?: RequestOptions): Promise<Response>;
/// }
/// ```
public final class NetworkBridge: @unchecked Sendable {
    /// The underlying Alamofire session.
    private let session: Session

    /// Default timeout interval.
    private let timeoutInterval: TimeInterval

    /// Creates a new NetworkBridge.
    ///
    /// - Parameters:
    ///   - session: The Alamofire session to use. Defaults to `.default`.
    ///   - timeoutInterval: The default timeout interval. Defaults to 30 seconds.
    public init(session: Session = .default, timeoutInterval: TimeInterval = 30) {
        self.session = session
        self.timeoutInterval = timeoutInterval
    }

    /// Performs an HTTP GET request.
    ///
    /// - Parameters:
    ///   - url: The URL to request.
    ///   - options: Optional request options (headers, timeout, etc.).
    /// - Returns: A dictionary containing the response data.
    public func httpGet(url: String, options: [String: Any]?) async throws -> [String: Any] {
        return try await performRequest(method: .get, url: url, body: nil, options: options)
    }

    /// Performs an HTTP POST request.
    ///
    /// - Parameters:
    ///   - url: The URL to request.
    ///   - body: The request body as a dictionary.
    ///   - options: Optional request options (headers, timeout, etc.).
    /// - Returns: A dictionary containing the response data.
    public func httpPost(url: String, body: [String: Any]?, options: [String: Any]?) async throws -> [String: Any] {
        return try await performRequest(method: .post, url: url, body: body, options: options)
    }

    /// Performs an HTTP request.
    ///
    /// - Parameters:
    ///   - method: The HTTP method.
    ///   - url: The URL to request.
    ///   - body: Optional request body.
    ///   - options: Optional request options.
    /// - Returns: A dictionary containing the response data.
    public func performRequest(
        method: HTTPMethod,
        url: String,
        body: [String: Any]?,
        options: [String: Any]?
    ) async throws -> [String: Any] {
        guard let requestURL = URL(string: url) else {
            throw NetworkBridgeError.invalidURL(url)
        }

        var request = URLRequest(url: requestURL)
        request.httpMethod = method.rawValue
        request.timeoutInterval = (options?["timeout"] as? TimeInterval) ?? timeoutInterval

        // Set headers
        if let headers = options?["headers"] as? [String: String] {
            for (key, value) in headers {
                request.setValue(value, forHTTPHeaderField: key)
            }
        }

        // Set body
        if let body = body {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            if request.value(forHTTPHeaderField: "Content-Type") == nil {
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }

        return try await withCheckedThrowingContinuation { continuation in
            session.request(request)
                .validate()
                .response { response in
                    switch response.result {
                    case .success(let data):
                        var result: [String: Any] = [
                            "statusCode": response.response?.statusCode ?? 0,
                            "data": data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                        ]

                        // Try to parse JSON response
                        if let data = data,
                           let json = try? JSONSerialization.jsonObject(with: data) {
                            result["json"] = json
                        }

                        // Add headers
                        if let headers = response.response?.allHeaderFields as? [String: String] {
                            result["headers"] = headers
                        }

                        continuation.resume(returning: result)

                    case .failure(let error):
                        continuation.resume(throwing: NetworkBridgeError.requestFailed(error.localizedDescription))
                    }
                }
        }
    }

    /// Registers the Network bridge with the FlexRuntime.
    ///
    /// - Parameter runtime: The FlexRuntime to register with.
    public func register(with runtime: FlexRuntime) {
        // FlexKit.Network.httpGet(url, options)
        runtime.register(at: "FlexKit.Network.httpGet") { [weak self] args in
            guard let self = self, let args = args else { return nil }
            let url = args[0] as? String ?? ""
            let options = args.count > 1 ? args[1] as? [String: Any] : nil

            return self.createPromise(in: runtime.jsContext) { resolve, reject in
                Task {
                    do {
                        let result = try await self.httpGet(url: url, options: options)
                        resolve(result)
                    } catch {
                        reject(error.localizedDescription)
                    }
                }
            }
        }

        // FlexKit.Network.httpPost(url, body, options)
        runtime.register(at: "FlexKit.Network.httpPost") { [weak self] args in
            guard let self = self, let args = args else { return nil }
            let url = args[0] as? String ?? ""
            let body = args.count > 1 ? args[1] as? [String: Any] : nil
            let options = args.count > 2 ? args[2] as? [String: Any] : nil

            return self.createPromise(in: runtime.jsContext) { resolve, reject in
                Task {
                    do {
                        let result = try await self.httpPost(url: url, body: body, options: options)
                        resolve(result)
                    } catch {
                        reject(error.localizedDescription)
                    }
                }
            }
        }
    }

    // MARK: - Private

    private func createPromise(
        in context: JSContext,
        executor: @escaping (@escaping (Any?) -> Void, @escaping (String) -> Void) -> Void
    ) -> JSValue {
        let promiseConstructor = context.objectForKeyedSubscript("Promise")
        let executorBlock: @convention(block) (JSValue, JSValue) -> Void = { resolve, reject in
            executor(
                { value in
                    if let value = value {
                        _ = resolve.call(withArguments: [JSValue.from(value, in: context)])
                    } else {
                        _ = resolve.call(withArguments: [JSValue(nullIn: context)])
                    }
                },
                { error in
                    _ = reject.call(withArguments: [JSValue(object: error, in: context)])
                }
            )
        }
        return promiseConstructor?.construct(withArguments: [executorBlock]) ?? JSValue(nullIn: context)
    }
}
