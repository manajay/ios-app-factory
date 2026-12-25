import Foundation

/// Represents a feed item (video/image post)
struct FeedItem: Identifiable, Codable, Equatable {
    let id: String
    let author: FeedAuthor
    let mediaURL: URL
    let mediaType: MediaType
    var thumbnailURL: URL?
    var caption: String?
    var likeCount: Int
    var commentCount: Int
    var shareCount: Int
    var isLiked: Bool
    let createdAt: Date

    enum MediaType: String, Codable {
        case video
        case image
    }

    init(
        id: String = UUID().uuidString,
        author: FeedAuthor,
        mediaURL: URL,
        mediaType: MediaType = .video,
        thumbnailURL: URL? = nil,
        caption: String? = nil,
        likeCount: Int = 0,
        commentCount: Int = 0,
        shareCount: Int = 0,
        isLiked: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.author = author
        self.mediaURL = mediaURL
        self.mediaType = mediaType
        self.thumbnailURL = thumbnailURL
        self.caption = caption
        self.likeCount = likeCount
        self.commentCount = commentCount
        self.shareCount = shareCount
        self.isLiked = isLiked
        self.createdAt = createdAt
    }
}

/// Feed item author
struct FeedAuthor: Codable, Equatable {
    let id: String
    let name: String
    let avatarURL: URL?
    var isFollowing: Bool

    init(id: String, name: String, avatarURL: URL? = nil, isFollowing: Bool = false) {
        self.id = id
        self.name = name
        self.avatarURL = avatarURL
        self.isFollowing = isFollowing
    }
}
