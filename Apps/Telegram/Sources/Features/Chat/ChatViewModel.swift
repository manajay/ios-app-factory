import Foundation
import ReactiveKit
import MessageBus

struct Conversation: Identifiable, Equatable {
    let id: String
    let name: String
    let lastMessage: String
    let timestamp: Date
    var unreadCount: Int
}

struct ChatMessage: Identifiable, Equatable {
    let id: String
    let conversationId: String
    let senderId: String
    let text: String
    let timestamp: Date
    let isOutgoing: Bool
}

final class ChatViewModel {
    let conversations = Observable<[Conversation]>([])
    let messages = Observable<[ChatMessage]>([])
    let activeConversationId = Observable<String?>(nil)
    let searchQuery = Observable<String>("")

    private let network: NetworkService
    private let sync: SyncService
    private var busDisposable: Disposable?

    init(network: NetworkService, sync: SyncService) {
        self.network = network
        self.sync = sync

        Task {
            let disposable = await MessageBus.shared.subscribe(AppEvent.self) { [weak self] event in
                guard case AppEvent.didReceiveMessage(let conversationId) = event else { return }
                self?.reloadConversation(conversationId)
            }
            self.busDisposable = disposable
        }
    }

    deinit {
        busDisposable?.dispose()
    }

    var filteredConversations: [Conversation] {
        let query = searchQuery.value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return conversations.value }
        return conversations.value.filter {
            $0.name.localizedCaseInsensitiveContains(query) ||
            $0.lastMessage.localizedCaseInsensitiveContains(query)
        }
    }

    func loadConversations() {
        conversations.value = (1...8).map { i in
            Conversation(
                id: "conv-\(i)",
                name: "Chat \(i)",
                lastMessage: "Last message in chat \(i)",
                timestamp: Date().addingTimeInterval(Double(-i * 3600)),
                unreadCount: i % 3
            )
        }
    }

    func openConversation(_ id: String) {
        activeConversationId.value = id
        messages.value = (1...12).map { i in
            ChatMessage(
                id: "msg-\(id)-\(i)",
                conversationId: id,
                senderId: i.isMultiple(of: 2) ? "me" : "peer",
                text: "Message \(i) in \(id)",
                timestamp: Date().addingTimeInterval(Double(-i * 60)),
                isOutgoing: i.isMultiple(of: 2)
            )
        }.sorted { $0.timestamp < $1.timestamp }
    }

    func send(text: String) {
        guard let conversationId = activeConversationId.value else { return }
        let msg = ChatMessage(
            id: "msg-\(UUID().uuidString)",
            conversationId: conversationId,
            senderId: "me",
            text: text,
            timestamp: Date(),
            isOutgoing: true
        )
        var current = messages.value
        current.append(msg)
        messages.value = current
        Task { try? await network.sendMessage(text, to: conversationId) }
    }

    func reloadConversation(_ conversationId: String) {
        if activeConversationId.value == conversationId {
            openConversation(conversationId)
        }
    }
}
