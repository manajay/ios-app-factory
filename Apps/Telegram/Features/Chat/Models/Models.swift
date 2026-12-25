import Foundation

/// Represents a chat conversation
struct Conversation: Identifiable, Codable, Equatable {
    let id: String
    var title: String
    var lastMessage: String?
    var lastMessageDate: Date?
    var unreadCount: Int
    var avatarURL: URL?
    var isGroup: Bool
    var memberCount: Int?

    init(
        id: String,
        title: String,
        lastMessage: String? = nil,
        lastMessageDate: Date? = nil,
        unreadCount: Int = 0,
        avatarURL: URL? = nil,
        isGroup: Bool = false,
        memberCount: Int? = nil
    ) {
        self.id = id
        self.title = title
        self.lastMessage = lastMessage
        self.lastMessageDate = lastMessageDate
        self.unreadCount = unreadCount
        self.avatarURL = avatarURL
        self.isGroup = isGroup
        self.memberCount = memberCount
    }
}

/// Represents a chat message
struct Message: Identifiable, Codable, Equatable {
    let id: String
    let conversationId: String
    let senderId: String
    let senderName: String
    var text: String?
    var mediaURL: URL?
    var mediaType: MediaType?
    let timestamp: Date
    var isRead: Bool
    var isEdited: Bool

    enum MediaType: String, Codable {
        case image
        case video
        case audio
        case file
        case sticker
    }

    init(
        id: String = UUID().uuidString,
        conversationId: String,
        senderId: String,
        senderName: String,
        text: String? = nil,
        mediaURL: URL? = nil,
        mediaType: MediaType? = nil,
        timestamp: Date = Date(),
        isRead: Bool = false,
        isEdited: Bool = false
    ) {
        self.id = id
        self.conversationId = conversationId
        self.senderId = senderId
        self.senderName = senderName
        self.text = text
        self.mediaURL = mediaURL
        self.mediaType = mediaType
        self.timestamp = timestamp
        self.isRead = isRead
        self.isEdited = isEdited
    }
}

/// Represents a chat participant
struct ChatParticipant: Identifiable, Codable, Equatable {
    let id: String
    var name: String
    var avatarURL: URL?
    var role: Role

    enum Role: String, Codable {
        case owner
        case admin
        case member
    }

    init(id: String, name: String, avatarURL: URL? = nil, role: Role = .member) {
        self.id = id
        self.name = name
        self.avatarURL = avatarURL
        self.role = role
    }
}
