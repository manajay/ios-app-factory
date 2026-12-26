import Testing
import Foundation
@testable import CodeWorkspace

@Suite("CodeWorkspace Tests")
struct CodeWorkspaceTests {
    private func makeWorkspace() throws -> CodeWorkspace {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("FlexKitTests")
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        return try CodeWorkspace(name: "TestWorkspace", rootURL: tempDir)
    }

    private func cleanup(_ workspace: CodeWorkspace) {
        try? FileManager.default.removeItem(at: workspace.rootURL)
    }

    @Test("Workspace can be created")
    func testCreate() throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        #expect(workspace.name == "TestWorkspace")
        #expect(FileManager.default.fileExists(atPath: workspace.rootURL.path))
    }

    @Test("File can be created")
    func testCreateFile() async throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        try await workspace.createFile(path: "test.txt", content: "Hello, World!")

        let content = try await workspace.readFile(path: "test.txt")
        #expect(content == "Hello, World!")
    }

    @Test("File creation throws when file exists")
    func testCreateFileExists() async throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        try await workspace.createFile(path: "test.txt", content: "First")

        do {
            try await workspace.createFile(path: "test.txt", content: "Second")
            Issue.record("Should have thrown")
        } catch {
            #expect(error is CodeWorkspaceError)
        }
    }

    @Test("File can be read")
    func testReadFile() async throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        try await workspace.createFile(path: "test.txt", content: "Content")
        let content = try await workspace.readFile(path: "test.txt")
        #expect(content == "Content")
    }

    @Test("File read throws when not found")
    func testReadFileNotFound() async throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        do {
            _ = try await workspace.readFile(path: "nonexistent.txt")
            Issue.record("Should have thrown")
        } catch {
            #expect(error is CodeWorkspaceError)
        }
    }

    @Test("File can be edited with insert")
    func testEditFileInsert() async throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        try await workspace.createFile(path: "test.txt", content: "Line 1\nLine 3")
        try await workspace.editFile(path: "test.txt", changes: [
            .insert(at: 2, content: "Line 2")
        ])

        let content = try await workspace.readFile(path: "test.txt")
        #expect(content.contains("Line 2"))
    }

    @Test("File can be edited with delete")
    func testEditFileDelete() async throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        try await workspace.createFile(path: "test.txt", content: "Line 1\nLine 2\nLine 3")
        try await workspace.editFile(path: "test.txt", changes: [
            .delete(at: 2, count: 1)
        ])

        let content = try await workspace.readFile(path: "test.txt")
        #expect(!content.contains("Line 2"))
    }

    @Test("File can be edited with replace")
    func testEditFileReplace() async throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        try await workspace.createFile(path: "test.txt", content: "Line 1\nOld Line\nLine 3")
        try await workspace.editFile(path: "test.txt", changes: [
            .replace(at: 2, count: 1, with: "New Line")
        ])

        let content = try await workspace.readFile(path: "test.txt")
        #expect(content.contains("New Line"))
        #expect(!content.contains("Old Line"))
    }

    @Test("File can be deleted")
    func testDeleteFile() async throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        try await workspace.createFile(path: "test.txt", content: "Content")
        try await workspace.deleteFile(path: "test.txt")

        do {
            _ = try await workspace.readFile(path: "test.txt")
            Issue.record("Should have thrown")
        } catch {
            #expect(error is CodeWorkspaceError)
        }
    }

    @Test("Delete throws when file not found")
    func testDeleteFileNotFound() async throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        do {
            try await workspace.deleteFile(path: "nonexistent.txt")
            Issue.record("Should have thrown")
        } catch {
            #expect(error is CodeWorkspaceError)
        }
    }

    @Test("Files can be listed")
    func testListFiles() async throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        try await workspace.createFile(path: "file1.txt", content: "Content 1")
        try await workspace.createFile(path: "file2.txt", content: "Content 2")

        let files = try await workspace.listFiles()
        #expect(files.count == 2)
    }

    @Test("Commit can be created")
    func testCommit() async throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        try await workspace.createFile(path: "test.txt", content: "Content")
        let commit = try await workspace.commit(message: "Initial commit")

        #expect(!commit.id.isEmpty)
        #expect(commit.message == "Initial commit")
        #expect(commit.files["test.txt"] == "Content")
    }

    @Test("History can be retrieved")
    func testHistory() async throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        try await workspace.createFile(path: "test.txt", content: "V1")
        _ = try await workspace.commit(message: "First")

        try await workspace.editFile(path: "test.txt", changes: [
            .replace(at: 1, count: 1, with: "V2")
        ])
        _ = try await workspace.commit(message: "Second")

        let history = try await workspace.getHistory()
        #expect(history.count == 2)
        #expect(history[0].message == "Second") // Newest first
    }

    @Test("Rollback restores files")
    func testRollback() async throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        try await workspace.createFile(path: "test.txt", content: "Original")
        let commit = try await workspace.commit(message: "First")

        try await workspace.editFile(path: "test.txt", changes: [
            .replace(at: 1, count: 1, with: "Modified")
        ])

        try await workspace.rollback(commitId: commit.id)

        let content = try await workspace.readFile(path: "test.txt")
        #expect(content == "Original")
    }

    @Test("Rollback throws for unknown commit")
    func testRollbackUnknownCommit() async throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        do {
            try await workspace.rollback(commitId: "nonexistent")
            Issue.record("Should have thrown")
        } catch {
            #expect(error is CodeWorkspaceError)
        }
    }

    @Test("Files in subdirectories can be created")
    func testSubdirectoryFiles() async throws {
        let workspace = try makeWorkspace()
        defer { cleanup(workspace) }

        try await workspace.createFile(path: "src/main.swift", content: "print(\"Hello\")")
        let content = try await workspace.readFile(path: "src/main.swift")
        #expect(content == "print(\"Hello\")")
    }
}

@Suite("FileChange Tests")
struct FileChangeTests {
    @Test("Insert change can be created")
    func testInsert() {
        let change = FileChange.insert(at: 5, content: "New line")
        #expect(change.type == .insert)
        #expect(change.line == 5)
        #expect(change.content == "New line")
    }

    @Test("Delete change can be created")
    func testDelete() {
        let change = FileChange.delete(at: 3, count: 2)
        #expect(change.type == .delete)
        #expect(change.line == 3)
        #expect(change.lineCount == 2)
    }

    @Test("Replace change can be created")
    func testReplace() {
        let change = FileChange.replace(at: 1, count: 1, with: "Replacement")
        #expect(change.type == .replace)
        #expect(change.content == "Replacement")
    }
}

@Suite("Commit Tests")
struct CommitTests {
    @Test("Commit can be created")
    func testCreation() {
        let commit = Commit(
            id: "abc123",
            message: "Test commit",
            timestamp: Date(),
            files: ["test.txt": "content"]
        )
        #expect(commit.id == "abc123")
        #expect(commit.message == "Test commit")
        #expect(commit.files["test.txt"] == "content")
    }

    @Test("Commit is Equatable")
    func testEquatable() {
        let date = Date()
        let commit1 = Commit(id: "1", message: "Test", timestamp: date, files: [:])
        let commit2 = Commit(id: "1", message: "Test", timestamp: date, files: [:])
        #expect(commit1 == commit2)
    }
}

@Suite("CodeWorkspaceError Tests")
struct CodeWorkspaceErrorTests {
    @Test("Error descriptions are correct")
    func testErrorDescriptions() {
        #expect(CodeWorkspaceError.fileNotFound("test.txt").errorDescription?.contains("test.txt") == true)
        #expect(CodeWorkspaceError.fileAlreadyExists("test.txt").errorDescription?.contains("test.txt") == true)
        #expect(CodeWorkspaceError.directoryNotFound("dir").errorDescription?.contains("dir") == true)
        #expect(CodeWorkspaceError.readError("error").errorDescription?.contains("Read") == true)
        #expect(CodeWorkspaceError.writeError("error").errorDescription?.contains("Write") == true)
        #expect(CodeWorkspaceError.commitNotFound("id").errorDescription?.contains("id") == true)
        #expect(CodeWorkspaceError.notInitialized.errorDescription?.contains("not initialized") == true)
    }
}
