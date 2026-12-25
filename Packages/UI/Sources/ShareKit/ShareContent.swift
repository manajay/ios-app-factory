import Foundation

/// Types of content that can be shared.
public enum ShareContent: Sendable {
    /// Plain text content.
    case text(String)

    /// URL to share.
    case url(URL)

    /// Image data with optional filename.
    case image(data: Data, filename: String?)

    /// Image file URL.
    case imageURL(URL)

    /// Video file URL.
    case video(URL)

    /// Multiple items (mixed types).
    case items([ShareContent])

    /// File URL (generic file).
    case file(URL)

    /// Custom items conforming to NSItemProvider.
    case custom(items: [Any])

    /// Extract text if this is text content.
    public var text: String? {
        if case .text(let text) = self { return text }
        return nil
    }

    /// Extract URL if this is URL content.
    public var url: URL? {
        switch self {
        case .url(let url), .imageURL(let url), .video(let url), .file(let url):
            return url
        default:
            return nil
        }
    }

    /// Whether this contains image data.
    public var isImage: Bool {
        switch self {
        case .image, .imageURL:
            return true
        default:
            return false
        }
    }

    /// Whether this contains video.
    public var isVideo: Bool {
        if case .video = self { return true }
        return false
    }

    /// All URLs in this content (for items collection).
    public var allURLs: [URL] {
        switch self {
        case .url(let url), .imageURL(let url), .video(let url), .file(let url):
            return [url]
        case .items(let items):
            return items.flatMap { $0.allURLs }
        default:
            return []
        }
    }
}

// MARK: - ShareResult

/// Result of a share operation.
public enum ShareResult: Sendable, Equatable {
    /// Share completed successfully.
    case completed

    /// Share was cancelled by the user.
    case cancelled

    /// Share failed with an error.
    case failed(String)

    /// Share not supported on this platform/provider.
    case notSupported
}

// MARK: - SharePlatform

/// Supported sharing platforms.
public enum SharePlatform: String, CaseIterable, Sendable {
    case system       // iOS share sheet
    case weChat       // 微信
    case weChatMoments // 微信朋友圈
    case qq           // QQ
    case qzone        // QQ空间
    case weibo        // 微博
    case facebook
    case twitter
    case whatsapp
    case line
    case telegram
    case email
    case sms
    case copyToClipboard

    public var displayName: String {
        switch self {
        case .system: return "More"
        case .weChat: return "WeChat"
        case .weChatMoments: return "Moments"
        case .qq: return "QQ"
        case .qzone: return "QZone"
        case .weibo: return "Weibo"
        case .facebook: return "Facebook"
        case .twitter: return "Twitter"
        case .whatsapp: return "WhatsApp"
        case .line: return "Line"
        case .telegram: return "Telegram"
        case .email: return "Email"
        case .sms: return "SMS"
        case .copyToClipboard: return "Copy"
        }
    }
}
