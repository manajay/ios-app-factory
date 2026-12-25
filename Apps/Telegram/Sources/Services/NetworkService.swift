import Foundation
import Combine
import Networking
import SecurityKit
import WebSocketKit

/// Network service — demonstrates SSLPinningDelegate (F1) and WebSocketClient (G1).
///
/// Provides two capabilities:
/// 1. HTTP requests with SSL certificate pinning for secure transport.
/// 2. WebSocket connection for real-time messaging.
final class NetworkService {

    private let session: URLSession
    private let webSocket: WebSocketClient
    private var webSocketCancellables = Set<AnyCancellable>()

    init() {
        // SSL pinning — load bundled CA certificates (F1).
        let pinningDelegate = SSLPinningDelegate.fromBundledCertificates(
            names: ["telegram-ca"], extension: "cer"
        )
        let config = URLSessionConfiguration.default
        config.requestCachePolicy = .reloadRevalidatingCacheData
        session = URLSession(configuration: config, delegate: pinningDelegate, delegateQueue: nil)

        // WebSocket for real-time messaging (G1).
        webSocket = WebSocketClient(url: URL(string: "wss://api.telegram.example.com/ws")!)
    }

    // MARK: - HTTP

    /// Send a text message to a conversation.
    func sendMessage(_ text: String, to conversationId: String) async throws {
        let url = URL(string: "https://api.telegram.example.com/conversations/\(conversationId)/messages")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = ["text": text, "timestamp": Date().timeIntervalSince1970]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (_, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
            throw NetworkError.requestFailed
        }
    }

    /// Fetch conversation history.
    func fetchMessages(conversationId: String) async throws -> Data {
        let url = URL(string: "https://api.telegram.example.com/conversations/\(conversationId)/messages")!
        let (data, response) = try await session.data(for: URLRequest(url: url))
        guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
            throw NetworkError.requestFailed
        }
        return data
    }

    // MARK: - WebSocket

    /// Connect the WebSocket for real-time updates.
    func connectWebSocket(onMessage: @escaping (String) -> Void) {
        webSocket.messagePublisher
            .sink { message in
                if case .text(let text) = message {
                    onMessage(text)
                }
            }
            .store(in: &webSocketCancellables)
        webSocket.connect()
    }

    /// Disconnect the WebSocket.
    func disconnectWebSocket() {
        webSocketCancellables.removeAll()
        webSocket.disconnect()
    }

    enum NetworkError: Error {
        case requestFailed
    }
}