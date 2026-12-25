import Foundation
import Networking

/// API service — sends signed requests through the SSL-pinned session.
///
/// Demonstrates how RequestSigner plugs into the NetworkInterceptor pipeline.
/// Every outgoing request gets:
/// 1. X-Signature header (HMAC-SHA256)
/// 2. X-Timestamp header (anti-replay)
/// 3. X-Nonce header (unique per request)
final class APIService {

    private let session: URLSession
    private let securityService: SecurityService

    init(securityService: SecurityService) {
        self.securityService = securityService
        self.session = securityService.createSecureSession()
    }

    /// Send a signed API request.
    ///
    /// The request passes through RequestSigner.adapt() which adds
    /// cryptographic headers before transmission.
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        // Sign the request (adds X-Signature, X-Timestamp, X-Nonce)
        let signedRequest = try securityService.requestSigner.sign(request)

        let (data, response) = try await session.data(for: signedRequest)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }

        // Check HTTP status
        guard (200...299).contains(httpResponse.statusCode) else {
            throw APIError.httpError(httpResponse.statusCode)
        }

        return (data, httpResponse)
    }

    /// Convenience: GET request with path.
    func get(path: String) async throws -> Data {
        let url = URL(string: "https://api.bank.example.com\(path)")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        let (data, _) = try await send(request)
        return data
    }

    /// Convenience: POST request with JSON body.
    func post(path: String, body: [String: Any]) async throws -> Data {
        let url = URL(string: "https://api.bank.example.com\(path)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let (data, _) = try await send(request)
        return data
    }

    enum APIError: Error {
        case httpError(Int)
        case decodingError
    }
}
