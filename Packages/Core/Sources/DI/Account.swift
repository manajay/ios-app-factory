import Foundation
import Combine

/// Represents a user account in the application.
///
/// Accounts are identified by a stable `id` and carry profile info (name, avatar).
/// The `state` tracks whether the account is active, logged out, or expired.
public struct Account: Identifiable, Equatable, Codable {

    /// Stable unique identifier (e.g. user ID from backend).
    public let id: String

    /// Display name.
    public var displayName: String

    /// Avatar URL (optional).
    public var avatarURL: URL?

    /// Account state.
    public var state: State

    /// When the account was last active.
    public var lastActiveAt: Date

    /// Display order (lower = earlier).
    public var order: Int

    /// Custom metadata (app-specific).
    public var metadata: [String: String]

    /// Account lifecycle state.
    public enum State: String, Codable, Equatable {
        /// Account is active and authenticated.
        case active
        /// User logged out — credentials removed but data preserved.
        case loggedOut
        /// Session expired — needs re-authentication.
        case expired
    }

    public init(
        id: String,
        displayName: String,
        avatarURL: URL? = nil,
        state: State = .active,
        lastActiveAt: Date = Date(),
        order: Int = 0,
        metadata: [String: String] = [:]
    ) {
        self.id = id
        self.displayName = displayName
        self.avatarURL = avatarURL
        self.state = state
        self.lastActiveAt = lastActiveAt
        self.order = order
        self.metadata = metadata
    }
}
