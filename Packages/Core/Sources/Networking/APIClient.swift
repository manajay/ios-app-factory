import Alamofire
import Foundation

/// Public interface for replacing the network stack in tests or previews.
public protocol APIClient {
    func send<Value: Decodable>(
        _ request: APIRequest,
        decoding type: Value.Type
    ) async throws -> APIResponse<Value>

    func send(_ request: APIRequest) async throws -> APIResponse<Data>
}

/// Alamofire-backed implementation of `APIClient`.
public final class DefaultAPIClient: APIClient {
    private let baseURL: URL
    private let session: Session
    private let decoder: JSONDecoder
    private let interceptors: [NetworkInterceptor]

    public init(
        baseURL: URL,
        session: Session = .default,
        decoder: JSONDecoder = JSONDecoder(),
        interceptors: [NetworkInterceptor] = []
    ) {
        self.baseURL = baseURL
        self.session = session
        self.decoder = decoder
        self.interceptors = interceptors
    }

    public func send<Value: Decodable>(
        _ request: APIRequest,
        decoding type: Value.Type
    ) async throws -> APIResponse<Value> {
        let response = try await send(request)
        do {
            let value = try decoder.decode(Value.self, from: response.value)
            return APIResponse(value: value, statusCode: response.statusCode, headers: response.headers)
        } catch {
            throw NetworkError.decodingFailed(error, response.value)
        }
    }

    public func send(_ request: APIRequest) async throws -> APIResponse<Data> {
        let baseRequest = try makeURLRequest(from: request)
        var attempt = 1

        while true {
            var urlRequest = baseRequest
            for interceptor in interceptors {
                urlRequest = try await interceptor.adapt(urlRequest)
            }

            // The client performs its own status validation, so an empty body
            // must remain available for both successful and failed responses.
            let response = await session.request(urlRequest)
                .serializingData(emptyResponseCodes: Set(100...599))
                .response
            for interceptor in interceptors {
                await interceptor.didReceive(
                    response: response.response,
                    data: response.data,
                    error: response.error,
                    for: urlRequest
                )
            }

            var retryDelay: TimeInterval?
            for interceptor in interceptors {
                if await interceptor.shouldRetry(
                    response: response.response,
                    data: response.data,
                    error: response.error,
                    attempt: attempt
                ) {
                    let delay = await interceptor.retryDelay(attempt: attempt)
                    retryDelay = max(retryDelay ?? 0, delay)
                }
            }

            if let retryDelay {
                if retryDelay > 0 {
                    let nanoseconds = UInt64(retryDelay * 1_000_000_000)
                    try await Task.sleep(nanoseconds: nanoseconds)
                }
                attempt += 1
                continue
            }

            if let error = response.error {
                throw NetworkError.underlying(error)
            }
            guard let httpResponse = response.response else {
                throw NetworkError.noData
            }
            let data = response.value ?? response.data ?? Data()
            guard (200..<300).contains(httpResponse.statusCode) else {
                throw NetworkError.http(statusCode: httpResponse.statusCode, data: data)
            }

            let headers = httpResponse.allHeaderFields.reduce(into: [String: String]()) { result, item in
                if let key = item.key as? String, let value = item.value as? String {
                    result[key] = value
                }
            }
            return APIResponse(value: data, statusCode: httpResponse.statusCode, headers: headers)
        }
    }

    private func makeURLRequest(from request: APIRequest) throws -> URLRequest {
        let url: URL
        if let absoluteURL = URL(string: request.path), absoluteURL.scheme != nil {
            url = absoluteURL
        } else {
            let relativePath = request.path.hasPrefix("/") ? String(request.path.dropFirst()) : request.path
            url = baseURL.appendingPathComponent(relativePath)
        }

        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw NetworkError.invalidURL(request.path)
        }
        if !request.queryItems.isEmpty {
            components.queryItems = request.queryItems
        }
        guard let finalURL = components.url else {
            throw NetworkError.invalidURL(request.path)
        }

        var urlRequest = URLRequest(url: finalURL, timeoutInterval: request.timeoutInterval)
        urlRequest.httpMethod = request.method.rawValue
        urlRequest.cachePolicy = request.cachePolicy
        urlRequest.allHTTPHeaderFields = request.headers
        urlRequest.httpBody = request.body
        return urlRequest
    }
}
