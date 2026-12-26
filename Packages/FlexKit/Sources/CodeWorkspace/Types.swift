import Foundation

/// Errors that can occur during CodeWorkspace operations.
public enum CodeWorkspaceError: Error, LocalizedError, Sendable {
    /// The file was not found.
    case fileNotFound(String)
    /// The file already exists.
    case fileAlreadyExists(String)
    /// The directory does not exist.
    case directoryNotFound(String)
    /// Failed to read the file.
    case readError(String)
    /// Failed to write the file.
    case writeError(String)
    /// The commit was not found.
    case commitNotFound(String)
    /// The workspace is not initialized.
    case notInitialized

    public var errorDescription: String? {
        switch self {
        case .fileNotFound(let path): return "File not found: \(path)"
        case .fileAlreadyExists(let path): return "File already exists: \(path)"
        case .directoryNotFound(let path): return "Directory not found: \(path)"
        case .readError(let msg): return "Read error: \(msg)"
        case .writeError(let msg): return "Write error: \(msg)"
        case .commitNotFound(let id): return "Commit not found: \(id)"
        case .notInitialized: return "Workspace not initialized"
        }
    }
}

/// A change to be applied to a file.
public struct FileChange: Codable, Sendable {
    /// The type of change.
    public enum ChangeType: String, Codable, Sendable {
        case insert
        case delete
        case replace
    }

    /// The type of change.
    public let type: ChangeType

    /// The line number where the change starts (1-indexed).
    public let line: Int

    /// The number of lines affected.
    public let lineCount: Int

    /// The new content (for insert/replace).
    public let content: String?

    /// Creates a new file change.
    public init(type: ChangeType, line: Int, lineCount: Int = 1, content: String? = nil) {
        self.type = type
        self.line = line
        self.lineCount = lineCount
        self.content = content
    }

    /// Creates an insert change.
    public static func insert(at line: Int, content: String) -> FileChange {
        FileChange(type: .insert, line: line, lineCount: 0, content: content)
    }

    /// Creates a delete change.
    public static func delete(at line: Int, count: Int = 1) -> FileChange {
        FileChange(type: .delete, line: line, lineCount: count, content: nil)
    }

    /// Creates a replace change.
    public static func replace(at line: Int, count: Int = 1, with content: String) -> FileChange {
        FileChange(type: .replace, line: line, lineCount: count, content: content)
    }
}

/// A commit in the version history.
public struct Commit: Codable, Sendable, Identifiable, Equatable {
    /// The unique identifier for the commit.
    public let id: String

    /// The commit message.
    public let message: String

    /// The timestamp of the commit.
    public let timestamp: Date

    /// The file snapshots at this commit.
    public let files: [String: String]

    /// Creates a new commit.
    public init(id: String, message: String, timestamp: Date, files: [String: String]) {
        self.id = id
        self.message = message
        self.timestamp = timestamp
        self.files = files
    }
}

/// Metadata about a file in the workspace.
public struct FileMetadata: Codable, Sendable {
    /// The file path relative to the workspace root.
    public let path: String

    /// The file size in bytes.
    public let size: Int

    /// The last modified date.
    public let modifiedAt: Date

    /// Creates new file metadata.
    public init(path: String, size: Int, modifiedAt: Date) {
        self.path = path
        self.size = size
        self.modifiedAt = modifiedAt
    }
}
