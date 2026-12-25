import Foundation
import MessageBus
import Persistence

/// Message synchronization service — keeps local cache in sync with server.
///
/// Demonstrates:
/// - Background sync via WebSocket real-time updates
/// - MessageBus publishing for cross-module notifications
/// - Persistence for local message cache
final class SyncService {

    private let network: NetworkService
    private var isRunning = false

    init(network: NetworkService) {
        self.network = network
    }

    /// Start the sync service — connects WebSocket and listens for messages.
    func start() throws {
        guard !isRunning else { return }
        isRunning = true

        network.connectWebSocket { [weak self] rawMessage in
            self?.handleIncomingMessage(rawMessage)
        }
    }

    /// Stop the sync service.
    func stop() {
        isRunning = false
        network.disconnectWebSocket()
    }

    /// Sync a specific conversation's history from the server.
    func syncConversation(_ id: String) async {
        do {
            _ = try await network.fetchMessages(conversationId: id)
            // In production: parse response, update local DB, publish events.
        } catch {
            print("[SyncService] Failed to sync conversation \(id): \(error)")
        }
    }

    // MARK: - Private

    private func handleIncomingMessage(_ raw: String) {
        // Parse the raw WebSocket message.
        // In production: decode JSON, extract conversationId, update local DB.
        guard let data = raw.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let conversationId = json["conversationId"] as? String else {
            return
        }

        // Publish on the message bus so ChatViewModel can react.
        Task { await MessageBus.shared.publish(AppEvent.didReceiveMessage(conversationId: conversationId)) }
    }
}