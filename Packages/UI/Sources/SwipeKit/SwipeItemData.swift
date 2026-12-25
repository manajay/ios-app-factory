#if canImport(UIKit)
import Foundation

/// Data model for a swipe page item.
///
/// Each SwipeItemData represents one page in the SwipePageController.
/// It contains an identifier, a type name for cell resolution, and arbitrary payload data.
public struct SwipeItemData: Identifiable, Equatable {
    /// Unique identifier for this item
    public let id: String

    /// The cell type name used to resolve the appropriate SwipeContentCell
    public let cellType: String

    /// Arbitrary payload data for the cell
    public let payload: [String: Any]

    /// Optional timestamp for ordering
    public let timestamp: Date?

    public init(
        id: String = UUID().uuidString,
        cellType: String,
        payload: [String: Any] = [:],
        timestamp: Date? = nil
    ) {
        self.id = id
        self.cellType = cellType
        self.payload = payload
        self.timestamp = timestamp
    }

    /// Type-safe payload access
    public func value<T>(forKey key: String) -> T? {
        return payload[key] as? T
    }

    public static func == (lhs: SwipeItemData, rhs: SwipeItemData) -> Bool {
        return lhs.id == rhs.id && lhs.cellType == rhs.cellType
    }
}

/// Convenience initializer for common payload types
extension SwipeItemData {
    /// Create item with a URL (e.g., video/image URL)
    public static func media(id: String = UUID().uuidString, cellType: String, url: URL, metadata: [String: Any] = [:]) -> SwipeItemData {
        var payload = metadata
        payload["url"] = url.absoluteString
        return SwipeItemData(id: id, cellType: cellType, payload: payload)
    }

    /// Create item with text content
    public static func text(id: String = UUID().uuidString, cellType: String, text: String, metadata: [String: Any] = [:]) -> SwipeItemData {
        var payload = metadata
        payload["text"] = text
        return SwipeItemData(id: id, cellType: cellType, payload: payload)
    }
}
#endif
