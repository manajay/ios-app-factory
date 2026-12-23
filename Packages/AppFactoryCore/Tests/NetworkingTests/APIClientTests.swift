import Foundation
import XCTest
import Alamofire
@testable import Networking

final class APIClientTests: XCTestCase {
    func testSendDecodesResponseAndBuildsRequest() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        let session = Session(configuration: configuration)
        let baseURL = URL(string: "https://api.example.com/v1")!
        let client = DefaultAPIClient(baseURL: baseURL, session: session)

        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.example.com/v1/users?page=1")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Test"), "yes")
            let body = Data(#"{"id":42,"name":"Ada"}"#.utf8)
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: ["X-Response": "ok"])!, body)
        }

        var request = APIRequest(path: "/users", method: .post)
        request.queryItems = [URLQueryItem(name: "page", value: "1")]
        request.headers = ["X-Test": "yes"]

        let response = try await client.send(request, decoding: User.self)

        XCTAssertEqual(response.value, User(id: 42, name: "Ada"))
        XCTAssertEqual(response.statusCode, 200)
        XCTAssertEqual(response.headers["X-Response"], "ok")
    }

    func testHTTPFailurePreservesStatusCodeAndResponseData() async throws {
        let client = makeClient()
        MockURLProtocol.requestHandler = { request in
            let body = Data(#"{"message":"boom"}"#.utf8)
            return (HTTPURLResponse(url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!, body)
        }

        do {
            _ = try await client.send(APIRequest(path: "/failure"))
            XCTFail("Expected an HTTP error")
        } catch let error as NetworkError {
            guard case .http(let statusCode, let data) = error else {
                return XCTFail("Expected .http, got \(error)")
            }
            XCTAssertEqual(statusCode, 500)
            XCTAssertEqual(String(decoding: data, as: UTF8.self), #"{"message":"boom"}"#)
        }
    }

    private func makeClient() -> DefaultAPIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return DefaultAPIClient(
            baseURL: URL(string: "https://api.example.com/v1")!,
            session: Session(configuration: configuration)
        )
    }
}

private struct User: Decodable, Equatable {
    let id: Int
    let name: String
}

final class MockURLProtocol: URLProtocol {
    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
