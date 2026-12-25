import Foundation
import XCTest
@testable import FileSystem

final class FileSystemTests: XCTestCase {
    private var root: URL!
    private var fileSystem: DefaultFileSystem!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("AppFactoryCore-FS-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let rootURL = root!
        fileSystem = DefaultFileSystem { _ in rootURL }
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    func testSandboxWriteCreatesParentDirectoriesAndReadsTextAndData() throws {
        let fileURL = try fileSystem.write("hello", to: "notes/today.txt", in: .documents)

        XCTAssertEqual(fileURL, root.appendingPathComponent("notes/today.txt"))
        XCTAssertTrue(fileSystem.fileExists(at: fileURL))
        XCTAssertEqual(try fileSystem.readString(at: fileURL), "hello")

        let dataURL = try fileSystem.write(Data([0xAA, 0xBB]), to: "blob.bin", in: .caches)
        XCTAssertEqual(try fileSystem.readData(at: dataURL), Data([0xAA, 0xBB]))
    }

    func testCreateListAndRemoveDirectoryAndFile() throws {
        let directory = try fileSystem.createDirectory("images/avatars", in: .applicationSupport)
        var isDirectory: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory))
        XCTAssertTrue(isDirectory.boolValue)

        let file = try fileSystem.write("avatar", to: "images/avatars/a.txt", in: .applicationSupport)
        let contents = try fileSystem.contentsOfDirectory(at: directory)
        XCTAssertEqual(contents, [file])

        try fileSystem.removeItem(at: file)
        XCTAssertFalse(fileSystem.fileExists(at: file))
        try fileSystem.removeItem(at: directory)
        XCTAssertFalse(fileSystem.fileExists(at: directory))
    }

    func testPathEscapingSandboxIsRejected() {
        XCTAssertThrowsError(
            try fileSystem.url(for: .documents, appending: "../outside.txt")
        ) { error in
            XCTAssertEqual(error as? FileSystemError, .invalidPath("../outside.txt"))
        }
    }

    func testMissingFileReadThrows() {
        let missing = root.appendingPathComponent("missing.txt")
        XCTAssertThrowsError(try fileSystem.readData(at: missing))
    }
}
