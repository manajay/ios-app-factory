import Foundation
import Combine
import WebSocketKit

/// Socket service — manages WebSocketKit connection for real-time events.
///
/// Demonstrates:
/// - WebSocketClient with auto-reconnect and heartbeat
/// - State observation via Combine publishers
/// - Message handling for real-time notifications
final class SocketService {

    private var client: WebSocketClient?
    private var cancellables = Set<AnyCancellable>()

    /// Publishes incoming notification messages.
    let notifications = PassthroughSubject<String, Never>()

    /// Current connection state.
    var connectionState: ConnectionState {
        return client?.state ?? .disconnected(reason: .clientClosed)
    }

    func connect() {
        guard let url = URL(string: "wss://api.shortvideo.example.com/ws") else { return }

        let config = WebSocketClient.Configuration(url: url)
        // Auto-reconnect with exponential backoff
        // Heartbeat every 30s
        let client = WebSocketClient(configuration: config)
        self.client = client

        // Observe connection state
        client.distinctStatePublisher
            .sink { [weak self] state in
                print("[SocketService] State: \(state)")
                _ = self
            }
            .store(in: &cancellables)

        // Handle incoming messages
        client.messagePublisher
            .sink { [weak self] message in
                switch message {
                case .text(let text):
                    self?.notifications.send(text)
                case .data:
                    break  // Binary messages not used in this demo
                case .ping, .pong:
                    break  // Handled by WebSocketClient automatically
                }
            }
            .store(in: &cancellables)

        client.connect()
    }

    func disconnect() {
        client?.disconnect()
    }

    /// Send a message to the server.
    func send(_ text: String) {
        Task {
            try await client?.send(.text(text))
        }
    }
}
