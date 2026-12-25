import Foundation

/// Protocol for chat service - provides chat operations
protocol ChatService {
    /// Load all conversations
    func loadConversations() async throws -> [Conversation]

    /// Load messages for a conversation
    func loadMessages(conversationId: String, before: Date?) async throws -> [Message]

    /// Send a message
    func sendMessage(conversationId: String, text: String) async throws -> Message

    /// Mark messages as read
    func markAsRead(conversationId: String) async throws

    /// Search conversations
    func searchConversations(query: String) async throws -> [Conversation]
}

/// Chat service implementation
final class ChatServiceImpl: ChatService {
    private var conversations: [Conversation] = []
    private var messages: [String: [Message]] = [:]

    init() {
        // Seed with demo data
        seedDemoData()
    }

    func loadConversations() async throws -> [Conversation] {
        try await Task.sleep(nanoseconds: 300_000_000) // Simulate network delay
        return conversations.sorted { ($0.lastMessageDate ?? .distantPast) > ($1.lastMessageDate ?? .distantPast) }
    }

    func loadMessages(conversationId: String, before: Date?) async throws -> [Message] {
        try await Task.sleep(nanoseconds: 200_000_000)
        guard let allMessages = messages[conversationId] else { return [] }

        if let before = before {
            return allMessages.filter { $0.timestamp < before }
        }
        return allMessages.sorted { $0.timestamp < $1.timestamp }
    }

    func sendMessage(conversationId: String, text: String) async throws -> Message {
        try await Task.sleep(nanoseconds: 100_000_000)

        let message = Message(
            conversationId: conversationId,
            senderId: "current_user",
            senderName: "Me",
            text: text,
            timestamp: Date()
        )

        var existingMessages = messages[conversationId] ?? []
        existingMessages.append(message)
        messages[conversationId] = existingMessages

        // Update conversation
        if let index = conversations.firstIndex(where: { $0.id == conversationId }) {
            conversations[index].lastMessage = text
            conversations[index].lastMessageDate = Date()
        }

        return message
    }

    func markAsRead(conversationId: String) async throws {
        if let index = conversations.firstIndex(where: { $0.id == conversationId }) {
            conversations[index].unreadCount = 0
        }
    }

    func searchConversations(query: String) async throws -> [Conversation] {
        try await Task.sleep(nanoseconds: 200_000_000)
        let lowered = query.lowercased()
        return conversations.filter { $0.title.lowercased().contains(lowered) }
    }

    // MARK: - Demo Data

    private func seedDemoData() {
        let now = Date()

        conversations = [
            Conversation(id: "1", title: "Alice", lastMessage: "Hey, how are you?", lastMessageDate: now.addingTimeInterval(-60), unreadCount: 2),
            Conversation(id: "2", title: "Bob", lastMessage: "Let's meet tomorrow", lastMessageDate: now.addingTimeInterval(-3600), unreadCount: 0),
            Conversation(id: "3", title: "Work Group", lastMessage: "Meeting at 3pm", lastMessageDate: now.addingTimeInterval(-7200), unreadCount: 5, isGroup: true, memberCount: 12),
            Conversation(id: "4", title: "Charlie", lastMessage: "Thanks!", lastMessageDate: now.addingTimeInterval(-86400), unreadCount: 0),
            Conversation(id: "5", title: "Family", lastMessage: "See you at dinner", lastMessageDate: now.addingTimeInterval(-172800), unreadCount: 1, isGroup: true, memberCount: 6),
        ]

        messages = [
            "1": [
                Message(id: "m1", conversationId: "1", senderId: "alice", senderName: "Alice", text: "Hi there!", timestamp: now.addingTimeInterval(-120)),
                Message(id: "m2", conversationId: "1", senderId: "current_user", senderName: "Me", text: "Hey Alice!", timestamp: now.addingTimeInterval(-90)),
                Message(id: "m3", conversationId: "1", senderId: "alice", senderName: "Alice", text: "Hey, how are you?", timestamp: now.addingTimeInterval(-60)),
            ],
            "2": [
                Message(id: "m4", conversationId: "2", senderId: "current_user", senderName: "Me", text: "Are you free tomorrow?", timestamp: now.addingTimeInterval(-7200)),
                Message(id: "m5", conversationId: "2", senderId: "bob", senderName: "Bob", text: "Let's meet tomorrow", timestamp: now.addingTimeInterval(-3600)),
            ]
        ]
    }
}
