import Alamofire
import Foundation
import XCTest
@testable import Networking

final class NetworkPipelineTests: XCTestCase {
    func testAuthenticationAndLoggingInterceptorsObserveRequestAndResponse() async throws {
        var loggedStatusCode: Int?
        let logging = NetworkLoggingInterceptor { event in
            loggedStatusCode = event.httpResponse?.statusCode
        }
        let authentication = AuthenticationInterceptor(tokenProvider: { "secret-token" })
        let client = makeClient(interceptors: [authentication, logging])

        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer secret-token")
            let body = Data("{}".utf8)
            return (HTTPURLResponse(url: request.url!, statusCode: 201, httpVersion: nil, headerFields: nil)!, body)
        }

        let response = try await client.send(APIRequest(path: "/items"))

        XCTAssertEqual(response.statusCode, 201)
        XCTAssertEqual(loggedStatusCode, 201)
    }

    func testRetryInterceptorRetriesServiceUnavailableThenSucceeds() async throws {
        let counter = RequestCounter()
        let retry = RetryInterceptor(maxAttempts: 3, delay: 0)
        let client = makeClient(interceptors: [retry])

        MockURLProtocol.requestHandler = { request in
            let attempt = counter.increment()
            let statusCode = attempt == 1 ? 503 : 200
            return (HTTPURLResponse(url: request.url!, statusCode: statusCode, httpVersion: nil, headerFields: nil)!, Data())
        }

        let response = try await client.send(APIRequest(path: "/retry"))

        XCTAssertEqual(response.statusCode, 200)
        XCTAssertEqual(counter.value, 2)
    }

    func testRetryInterceptorDoesNotRetryClientError() async throws {
        let counter = RequestCounter()
        let retry = RetryInterceptor(maxAttempts: 3, delay: 0)
        let client = makeClient(interceptors: [retry])

        MockURLProtocol.requestHandler = { request in
            counter.increment()
            return (HTTPURLResponse(url: request.url!, statusCode: 400, httpVersion: nil, headerFields: nil)!, Data())
        }

        do {
            _ = try await client.send(APIRequest(path: "/bad-request"))
            XCTFail("Expected HTTP 400")
        } catch let NetworkError.http(statusCode, _) {
            XCTAssertEqual(statusCode, 400)
        }
        XCTAssertEqual(counter.value, 1)
    }

    func testCachePolicyIsAppliedToOutgoingRequest() async throws {
        let client = makeClient(interceptors: [])
        var request = APIRequest(path: "/cached")
        request.cachePolicy = .reloadIgnoringLocalCacheData

        MockURLProtocol.requestHandler = { outgoing in
            XCTAssertEqual(outgoing.cachePolicy, .reloadIgnoringLocalCacheData)
            return (HTTPURLResponse(url: outgoing.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data())
        }

        _ = try await client.send(request)
    }

    private func makeClient(interceptors: [NetworkInterceptor]) -> DefaultAPIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return DefaultAPIClient(
            baseURL: URL(string: "https://api.example.com")!,
            session: Session(configuration: configuration),
            interceptors: interceptors
        )
    }
}

private final class RequestCounter {
    private let lock = NSLock()
    private var attempts = 0

    @discardableResult
    func increment() -> Int {
        lock.lock()
        defer { lock.unlock() }
        attempts += 1
        return attempts
    }

    var value: Int {
        lock.lock()
        defer { lock.unlock() }
        return attempts
    }
}
