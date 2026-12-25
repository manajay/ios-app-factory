import Foundation

/// WebSocket connection state.
///
/// State transitions:
/// ```
/// disconnected → connecting → connected → disconnected
///                                     ↓
///                              reconnecting → connecting → connected
/// ```
public enum ConnectionState: Equatable, CustomStringConvertible {
    /// Not connected, not attempting to connect.
    case disconnected(reason: DisconnectReason)

    /// Attempting to establish connection.
    case connecting

    /// Connected and ready to send/receive messages.
    case connected

    /// Connection lost, attempting to reconnect.
    case reconnecting(attempt: Int)

    public var description: String {
        switch self {
        case .disconnected(let reason):
            return "disconnected(\(reason))"
        case .connecting:
            return "connecting"
        case .connected:
            return "connected"
        case .reconnecting(let attempt):
            return "reconnecting(attempt: \(attempt))"
        }
    }

    /// Whether the connection is active and ready for messaging.
    public var isConnected: Bool {
        if case .connected = self { return true }
        return false
    }

    /// Whether attempting to connect (initial or reconnect).
    public var isConnecting: Bool {
        switch self {
        case .connecting, .reconnecting:
            return true
        default:
            return false
        }
    }
}

// MARK: - DisconnectReason

/// Reason for disconnection.
public enum DisconnectReason: Equatable, CustomStringConvertible {
    /// Normal closure by client or server.
    case normal

    /// Connection lost unexpectedly.
    case lost

    /// Server closed the connection with a code.
    case serverClosed(code: Int)

    /// Client explicitly disconnected.
    case clientClosed

    /// Connection timeout.
    case timeout

    /// Error occurred.
    case error(String)

    public var description: String {
        switch self {
        case .normal:
            return "normal"
        case .lost:
            return "lost"
        case .serverClosed(let code):
            return "serverClosed(\(code))"
        case .clientClosed:
            return "clientClosed"
        case .timeout:
            return "timeout"
        case .error(let message):
            return "error(\(message))"
        }
    }
}

// MARK: - WebSocketError

/// Errors that can occur during WebSocket operations.
public enum WebSocketError: Error, Equatable {
    /// Invalid URL provided.
    case invalidURL

    /// Connection attempt failed.
    case connectionFailed(String)

    /// Send operation failed.
    case sendFailed(String)

    /// Not connected when operation requires connection.
    case notConnected

    /// Connection timeout.
    case timeout

    /// Already connected or connecting.
    case alreadyConnected
}
