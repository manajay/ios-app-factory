import Foundation

/// A code workspace for managing files and version history.
///
/// Usage:
/// ```swift
/// let workspace = CodeWorkspace(name: "MyProject")
/// try await workspace.createFile(path: "main.swift", content: "print(\"Hello\")")
/// let content = try await workspace.readFile(path: "main.swift")
/// let commit = try await workspace.commit(message: "Initial commit")
/// ```
public final class CodeWorkspace: @unchecked Sendable {
    /// The workspace name.
    public let name: String

    /// The root directory for the workspace.
    public let rootURL: URL

    /// The commits directory.
    private let commitsURL: URL

    /// Lock for thread-safe access.
    private let lock = NSLock()

    /// The commit history.
    private var commits: [Commit] = []

    /// Creates a new code workspace.
    ///
    /// - Parameters:
    ///   - name: The workspace name.
    ///   - baseURL: The base directory (defaults to Documents).
    /// - Throws: `CodeWorkspaceError` if initialization fails.
    public init(name: String, baseURL: URL? = nil) throws {
        self.name = name

        let base: URL
        if let baseURL = baseURL {
            base = baseURL
        } else {
            let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            base = documents
        }

        self.rootURL = base.appendingPathComponent("FlexKitWorkspaces").appendingPathComponent(name)
        self.commitsURL = rootURL.appendingPathComponent(".commits")

        try initializeWorkspace()
    }

    /// Creates a workspace with a custom root URL (for testing).
    ///
    /// - Parameters:
    ///   - name: The workspace name.
    ///   - rootURL: The root directory URL.
    /// - Throws: `CodeWorkspaceError` if initialization fails.
    public init(name: String, rootURL: URL) throws {
        self.name = name
        self.rootURL = rootURL
        self.commitsURL = rootURL.appendingPathComponent(".commits")
        try initializeWorkspace()
    }

    // MARK: - File Operations

    /// Creates a new file with the given content.
    ///
    /// - Parameters:
    ///   - path: The file path relative to the workspace root.
    ///   - content: The file content.
    /// - Throws: `CodeWorkspaceError` if the file already exists or creation fails.
    public func createFile(path: String, content: String) async throws {
        lock.lock()
        defer { lock.unlock() }

        let fileURL = rootURL.appendingPathComponent(path)
        let directory = fileURL.deletingLastPathComponent()

        // Create directory if needed
        if !FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }

        // Check if file exists
        if FileManager.default.fileExists(atPath: fileURL.path) {
            throw CodeWorkspaceError.fileAlreadyExists(path)
        }

        // Write file
        do {
            try content.write(to: fileURL, atomically: true, encoding: .utf8)
        } catch {
            throw CodeWorkspaceError.writeError(error.localizedDescription)
        }
    }

    /// Reads the content of a file.
    ///
    /// - Parameter path: The file path relative to the workspace root.
    /// - Returns: The file content as a string.
    /// - Throws: `CodeWorkspaceError` if the file is not found or read fails.
    public func readFile(path: String) async throws -> String {
        lock.lock()
        defer { lock.unlock() }

        let fileURL = rootURL.appendingPathComponent(path)

        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw CodeWorkspaceError.fileNotFound(path)
        }

        do {
            return try String(contentsOf: fileURL, encoding: .utf8)
        } catch {
            throw CodeWorkspaceError.readError(error.localizedDescription)
        }
    }

    /// Edits a file with the given changes.
    ///
    /// - Parameters:
    ///   - path: The file path relative to the workspace root.
    ///   - changes: The changes to apply.
    /// - Throws: `CodeWorkspaceError` if the file is not found or edit fails.
    public func editFile(path: String, changes: [FileChange]) async throws {
        lock.lock()
        defer { lock.unlock() }

        let fileURL = rootURL.appendingPathComponent(path)

        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw CodeWorkspaceError.fileNotFound(path)
        }

        var content: String
        do {
            content = try String(contentsOf: fileURL, encoding: .utf8)
        } catch {
            throw CodeWorkspaceError.readError(error.localizedDescription)
        }

        var lines = content.components(separatedBy: .newlines)

        // Apply changes in reverse order to maintain line numbers
        let sortedChanges = changes.sorted { $0.line > $1.line }

        for change in sortedChanges {
            let index = change.line - 1 // Convert to 0-indexed

            switch change.type {
            case .insert:
                guard let newContent = change.content else { continue }
                let newLines = newContent.components(separatedBy: .newlines)
                lines.insert(contentsOf: newLines, at: min(index, lines.count))

            case .delete:
                let endIndex = min(index + change.lineCount, lines.count)
                lines.removeSubrange(index..<endIndex)

            case .replace:
                guard let newContent = change.content else { continue }
                let endIndex = min(index + change.lineCount, lines.count)
                lines.replaceSubrange(index..<endIndex, with: newContent.components(separatedBy: .newlines))
            }
        }

        let newContent = lines.joined(separator: "\n")

        do {
            try newContent.write(to: fileURL, atomically: true, encoding: .utf8)
        } catch {
            throw CodeWorkspaceError.writeError(error.localizedDescription)
        }
    }

    /// Deletes a file.
    ///
    /// - Parameter path: The file path relative to the workspace root.
    /// - Throws: `CodeWorkspaceError` if the file is not found or deletion fails.
    public func deleteFile(path: String) async throws {
        lock.lock()
        defer { lock.unlock() }

        let fileURL = rootURL.appendingPathComponent(path)

        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw CodeWorkspaceError.fileNotFound(path)
        }

        do {
            try FileManager.default.removeItem(at: fileURL)
        } catch {
            throw CodeWorkspaceError.writeError(error.localizedDescription)
        }
    }

    /// Lists all files in the workspace.
    ///
    /// - Returns: An array of file metadata.
    /// - Throws: `CodeWorkspaceError` if listing fails.
    public func listFiles() async throws -> [FileMetadata] {
        lock.lock()
        defer { lock.unlock() }

        var results: [FileMetadata] = []
        let fileManager = FileManager.default

        guard let enumerator = fileManager.enumerator(at: rootURL, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]) else {
            return []
        }

        let rootPath = rootURL.resolvingSymlinksInPath().path

        while let url = enumerator.nextObject() as? URL {
            // Skip .commits directory
            if url.path.contains(".commits") {
                continue
            }

            // Check if it's a regular file
            let values = try url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey])
            guard values.isRegularFile == true else { continue }

            let filePath = url.resolvingSymlinksInPath().path
            let relativePath: String
            if filePath.hasPrefix(rootPath + "/") {
                relativePath = String(filePath.dropFirst(rootPath.count + 1))
            } else if filePath.hasPrefix(rootPath) {
                relativePath = String(filePath.dropFirst(rootPath.count))
            } else {
                continue
            }

            results.append(FileMetadata(
                path: relativePath,
                size: values.fileSize ?? 0,
                modifiedAt: values.contentModificationDate ?? Date()
            ))
        }

        return results
    }

    // MARK: - Version Control

    /// Creates a commit with the current file state.
    ///
    /// - Parameter message: The commit message.
    /// - Returns: The created commit.
    /// - Throws: `CodeWorkspaceError` if commit fails.
    public func commit(message: String) async throws -> Commit {
        lock.lock()
        defer { lock.unlock() }

        // Capture current file state
        var files: [String: String] = [:]
        let fileManager = FileManager.default

        guard let enumerator = fileManager.enumerator(at: rootURL, includingPropertiesForKeys: [.isRegularFileKey]) else {
            throw CodeWorkspaceError.writeError("Failed to enumerate files")
        }

        let rootPath = rootURL.resolvingSymlinksInPath().path

        while let url = enumerator.nextObject() as? URL {
            if url.path.contains(".commits") {
                continue
            }

            // Check if it's a regular file
            let values = try url.resourceValues(forKeys: [.isRegularFileKey])
            guard values.isRegularFile == true else { continue }

            // Calculate relative path
            let filePath = url.resolvingSymlinksInPath().path
            let relativePath: String
            if filePath.hasPrefix(rootPath + "/") {
                relativePath = String(filePath.dropFirst(rootPath.count + 1))
            } else if filePath.hasPrefix(rootPath) {
                relativePath = String(filePath.dropFirst(rootPath.count))
            } else {
                continue
            }

            if let content = try? String(contentsOf: url, encoding: .utf8) {
                files[relativePath] = content
            }
        }

        let commit = Commit(
            id: UUID().uuidString,
            message: message,
            timestamp: Date(),
            files: files
        )

        // Save commit to disk
        try saveCommit(commit)
        commits.append(commit)

        return commit
    }

    /// Rolls back to a previous commit.
    ///
    /// - Parameter commitId: The commit ID to roll back to.
    /// - Throws: `CodeWorkspaceError` if the commit is not found or rollback fails.
    public func rollback(commitId: String) async throws {
        lock.lock()
        defer { lock.unlock() }

        guard let commit = commits.first(where: { $0.id == commitId }) else {
            throw CodeWorkspaceError.commitNotFound(commitId)
        }

        // Delete all current files
        let fileManager = FileManager.default
        if let enumerator = fileManager.enumerator(at: rootURL, includingPropertiesForKeys: nil) {
            while let url = enumerator.nextObject() as? URL {
                if url.path.contains(".commits") {
                    continue
                }
                try? fileManager.removeItem(at: url)
            }
        }

        // Restore files from commit
        for (path, content) in commit.files {
            let fileURL = rootURL.appendingPathComponent(path)
            let directory = fileURL.deletingLastPathComponent()

            if !fileManager.fileExists(atPath: directory.path) {
                try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            }

            try content.write(to: fileURL, atomically: true, encoding: .utf8)
        }
    }

    /// Gets the commit history.
    ///
    /// - Returns: An array of commits, newest first.
    public func getHistory() async throws -> [Commit] {
        lock.lock()
        defer { lock.unlock() }

        return commits.reversed()
    }

    // MARK: - Private

    private func initializeWorkspace() throws {
        let fileManager = FileManager.default

        // Create workspace directory
        if !fileManager.fileExists(atPath: rootURL.path) {
            try fileManager.createDirectory(at: rootURL, withIntermediateDirectories: true)
        }

        // Create commits directory
        if !fileManager.fileExists(atPath: commitsURL.path) {
            try fileManager.createDirectory(at: commitsURL, withIntermediateDirectories: true)
        }

        // Load existing commits
        try loadCommits()
    }

    private func saveCommit(_ commit: Commit) throws {
        let commitURL = commitsURL.appendingPathComponent("\(commit.id).json")
        let data = try JSONEncoder().encode(commit)
        try data.write(to: commitURL)
    }

    private func loadCommits() throws {
        let fileManager = FileManager.default
        guard let files = try? fileManager.contentsOfDirectory(at: commitsURL, includingPropertiesForKeys: nil) else {
            return
        }

        for file in files where file.pathExtension == "json" {
            if let data = try? Data(contentsOf: file),
               let commit = try? JSONDecoder().decode(Commit.self, from: data) {
                commits.append(commit)
            }
        }

        // Sort by timestamp
        commits.sort { $0.timestamp < $1.timestamp }
    }
}
