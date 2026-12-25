import Foundation

/// WebSocket message types.
public enum WebSocketMessage: Equatable, Sendable {
    /// Text message.
    case text(String)

    /// Binary data message.
    case data(Data)

    /// Ping message (heartbeat).
    case ping

    /// Pong message (heartbeat response).
    case pong

    /// Extract text content if this is a text message.
    public var text: String? {
        if case .text(let text) = self { return text }
        return nil
    }

    /// Extract data content if this is a data message.
    public var data: Data? {
        if case .data(let data) = self { return data }
        return nil
    }

    /// Whether this is a ping message.
    public var isPing: Bool {
        if case .ping = self { return true }
        return false
    }

    /// Whether this is a pong message.
    public var isPong: Bool {
        if case .pong = self { return true }
        return false
    }
}

// MARK: - WebSocketMessageConvertible

/// Protocol for types that can be converted to WebSocket messages.
public protocol WebSocketMessageConvertible {
    /// Convert to a WebSocket message.
    func toWebSocketMessage() -> WebSocketMessage
}

extension String: WebSocketMessageConvertible {
    public func toWebSocketMessage() -> WebSocketMessage {
        return .text(self)
    }
}

extension Data: WebSocketMessageConvertible {
    public func toWebSocketMessage() -> WebSocketMessage {
        return .data(self)
    }
}

// MARK: - JSONMessage

/// Wrapper for JSON-encodable messages.
public struct JSONMessage<T: Encodable & Sendable>: WebSocketMessageConvertible, Sendable {
    public let value: T
    public let encoder: JSONEncoder

    public init(_ value: T, encoder: JSONEncoder = JSONEncoder()) {
        self.value = value
        self.encoder = encoder
    }

    public func toWebSocketMessage() -> WebSocketMessage {
        do {
            let data = try encoder.encode(value)
            if let string = String(data: data, encoding: .utf8) {
                return .text(string)
            }
            return .data(data)
        } catch {
            // Fallback to empty text on encoding failure
            return .text("{}")
        }
    }
}
