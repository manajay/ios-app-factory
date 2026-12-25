import Foundation

/// Data contract between the main app and Widget extensions.
///
/// The main app populates `WidgetData` and writes it to the `SharedContainer`.
/// The Widget extension reads it via `TimelineProvider` to display content.
///
/// All models are `Codable` for seamless serialization across the App Group boundary.
///
/// ```swift
/// // Main app:
/// let data = WidgetData(
///     lastUpdated: Date(),
///     items: [WidgetItem(id: "1", title: "Hello", subtitle: "World")],
///     unreadCount: 5
/// )
/// try container.save(data, forKey: WidgetData.storageKey)
///
/// // Widget extension:
/// let data = try container.load(WidgetData.self, forKey: WidgetData.storageKey)
/// ```
public struct WidgetData: Codable, Equatable {

    /// When this data was last updated by the main app.
    public var lastUpdated: Date

    /// Display items for the widget.
    public var items: [WidgetItem]

    /// Unread/badge count to display.
    public var unreadCount: Int

    /// Optional deep link URL when the widget is tapped.
    public var tapActionURL: URL?

    /// Custom metadata for app-specific use.
    public var metadata: [String: String]

    /// UserDefaults key for storing widget data.
    public static let storageKey = "widget-data"

    public init(
        lastUpdated: Date = Date(),
        items: [WidgetItem] = [],
        unreadCount: Int = 0,
        tapActionURL: URL? = nil,
        metadata: [String: String] = [:]
    ) {
        self.lastUpdated = lastUpdated
        self.items = items
        self.unreadCount = unreadCount
        self.tapActionURL = tapActionURL
        self.metadata = metadata
    }

    /// Empty/default widget data.
    public static let empty = WidgetData()
}

// MARK: - WidgetItem

/// A single displayable item in a widget.
public struct WidgetItem: Codable, Equatable, Identifiable {

    /// Stable identifier.
    public let id: String

    /// Primary text (e.g. conversation name, message preview).
    public var title: String

    /// Secondary text (e.g. last message, timestamp).
    public var subtitle: String?

    /// Optional image URL (avatar, thumbnail).
    public var imageURL: URL?

    /// Optional deep link for this specific item.
    public var actionURL: URL?

    /// When this item was last updated.
    public var updatedAt: Date

    /// Custom metadata.
    public var metadata: [String: String]

    public init(
        id: String,
        title: String,
        subtitle: String? = nil,
        imageURL: URL? = nil,
        actionURL: URL? = nil,
        updatedAt: Date = Date(),
        metadata: [String: String] = [:]
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.imageURL = imageURL
        self.actionURL = actionURL
        self.updatedAt = updatedAt
        self.metadata = metadata
    }
}

// MARK: - WidgetConfiguration

/// Configuration for widget behavior, shared between app and extension.
public struct WidgetConfiguration: Codable, Equatable {

    /// Maximum number of items to display.
    public var maxItems: Int

    /// Whether to show the unread badge.
    public var showsBadge: Bool

    /// Refresh interval in seconds (hint — system may throttle).
    public var refreshInterval: TimeInterval

    /// Widget display style.
    public var style: Style

    /// UserDefaults key for storing widget configuration.
    public static let storageKey = "widget-config"

    public enum Style: String, Codable, Equatable {
        case list
        case compact
        case expanded
    }

    public init(
        maxItems: Int = 5,
        showsBadge: Bool = true,
        refreshInterval: TimeInterval = 900, // 15 minutes
        style: Style = .list
    ) {
        self.maxItems = maxItems
        self.showsBadge = showsBadge
        self.refreshInterval = refreshInterval
        self.style = style
    }

    /// Default configuration.
    public static let `default` = WidgetConfiguration()
}
