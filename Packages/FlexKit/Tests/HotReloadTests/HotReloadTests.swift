import Testing
import Foundation
@testable import HotReload
@testable import FlexRenderer

@Suite("IRDiff Tests")
struct IRDiffTests {
    @Test("Empty diff is empty")
    func testEmptyDiff() {
        let diff = IRDiff()
        #expect(diff.isEmpty)
        #expect(diff.added.isEmpty)
        #expect(diff.removed.isEmpty)
        #expect(diff.updated.isEmpty)
    }

    @Test("Diff with added nodes is not empty")
    func testDiffWithAdded() {
        let node = NodeDescriptor(type: "Text")
        let diff = IRDiff(added: [node])
        #expect(!diff.isEmpty)
        #expect(diff.added.count == 1)
    }

    @Test("Diff with removed nodes is not empty")
    func testDiffWithRemoved() {
        let diff = IRDiff(removed: ["root.0"])
        #expect(!diff.isEmpty)
        #expect(diff.removed.count == 1)
    }

    @Test("Diff with updated nodes is not empty")
    func testDiffWithUpdated() {
        let node = NodeDescriptor(type: "Button")
        let diff = IRDiff(updated: ["root.0": node])
        #expect(!diff.isEmpty)
        #expect(diff.updated.count == 1)
    }
}

@Suite("IRDiffer Tests")
struct IRDifferTests {
    @Test("Identical IRs produce empty diff")
    func testIdenticalIRs() {
        let root = NodeDescriptor(type: "View")
        let ir = FlexKitIR(name: "Test", root: root)
        let diff = IRDiffer.diff(old: ir, new: ir)
        #expect(diff.isEmpty)
    }

    @Test("Different root type produces updated diff")
    func testDifferentRootType() {
        let oldRoot = NodeDescriptor(type: "View")
        let newRoot = NodeDescriptor(type: "Stack")
        let oldIR = FlexKitIR(name: "Test", root: oldRoot)
        let newIR = FlexKitIR(name: "Test", root: newRoot)
        let diff = IRDiffer.diff(old: oldIR, new: newIR)
        #expect(!diff.isEmpty)
        #expect(diff.updated["root"] != nil)
    }

    @Test("Added child produces added diff")
    func testAddedChild() {
        let oldRoot = NodeDescriptor(type: "View", children: [])
        let newChild = NodeDescriptor(type: "Text", props: ["text": .string("Hello")])
        let newRoot = NodeDescriptor(type: "View", children: [.node(newChild)])
        let oldIR = FlexKitIR(name: "Test", root: oldRoot)
        let newIR = FlexKitIR(name: "Test", root: newRoot)
        let diff = IRDiffer.diff(old: oldIR, new: newIR)
        #expect(!diff.isEmpty)
        #expect(diff.added.count == 1)
    }

    @Test("Removed child produces removed diff")
    func testRemovedChild() {
        let child = NodeDescriptor(type: "Text")
        let oldRoot = NodeDescriptor(type: "View", children: [.node(child)])
        let newRoot = NodeDescriptor(type: "View", children: [])
        let oldIR = FlexKitIR(name: "Test", root: oldRoot)
        let newIR = FlexKitIR(name: "Test", root: newRoot)
        let diff = IRDiffer.diff(old: oldIR, new: newIR)
        #expect(!diff.isEmpty)
        #expect(diff.removed.count == 1)
    }

    @Test("Updated child props produce updated diff")
    func testUpdatedChildProps() {
        let oldChild = NodeDescriptor(type: "Text", props: ["text": .string("Old")])
        let newChild = NodeDescriptor(type: "Text", props: ["text": .string("New")])
        let oldRoot = NodeDescriptor(type: "View", children: [.node(oldChild)])
        let newRoot = NodeDescriptor(type: "View", children: [.node(newChild)])
        let oldIR = FlexKitIR(name: "Test", root: oldRoot)
        let newIR = FlexKitIR(name: "Test", root: newRoot)
        let diff = IRDiffer.diff(old: oldIR, new: newIR)
        #expect(!diff.isEmpty)
        #expect(diff.updated["root.0"] != nil)
    }
}

@Suite("HotReloadEngine Tests")
struct HotReloadEngineTests {
    @Test("Engine can be created")
    func testEngineCreation() {
        let engine = HotReloadEngine()
        #expect(engine.watchedPaths.isEmpty)
    }

    @Test("Shared instance exists")
    func testSharedInstance() {
        let engine = HotReloadEngine.shared
        #expect(engine != nil)
    }

    @Test("Watch throws for non-existent file")
    func testWatchNonExistentFile() {
        let engine = HotReloadEngine()
        do {
            try engine.watch(path: "/non/existent/file.json") { }
            Issue.record("Should have thrown")
        } catch {
            #expect(error is HotReloadError)
        }
    }

    @Test("Reload throws for non-existent file")
    func testReloadNonExistentFile() async {
        let engine = HotReloadEngine()
        do {
            _ = try await engine.reload(componentPath: "/non/existent/file.json")
            Issue.record("Should have thrown")
        } catch {
            #expect(error is HotReloadError)
        }
    }

    @Test("Reload parses valid JSON IR file")
    func testReloadValidFile() async throws {
        let engine = HotReloadEngine()
        let tempDir = FileManager.default.temporaryDirectory
        let fileURL = tempDir.appendingPathComponent("test-\(UUID().uuidString).json")

        let ir = FlexKitIR(
            name: "TestComponent",
            root: NodeDescriptor(type: "Text", props: ["text": .string("Hello")])
        )
        let data = try JSONEncoder().encode(ir)
        try data.write(to: fileURL)

        let diff = try await engine.reload(componentPath: fileURL.path)
        #expect(!diff.isEmpty)
        #expect(diff.added.count == 1)

        try? FileManager.default.removeItem(at: fileURL)
    }

    @Test("Reload detects changes between versions")
    func testReloadDetectsChanges() async throws {
        let engine = HotReloadEngine()
        let tempDir = FileManager.default.temporaryDirectory
        let fileURL = tempDir.appendingPathComponent("test-\(UUID().uuidString).json")

        // First version
        let ir1 = FlexKitIR(
            name: "Test",
            root: NodeDescriptor(type: "Text", props: ["text": .string("V1")])
        )
        try JSONEncoder().encode(ir1).write(to: fileURL)
        _ = try await engine.reload(componentPath: fileURL.path)

        // Second version
        let ir2 = FlexKitIR(
            name: "Test",
            root: NodeDescriptor(type: "Text", props: ["text": .string("V2")])
        )
        try JSONEncoder().encode(ir2).write(to: fileURL)
        let diff = try await engine.reload(componentPath: fileURL.path)
        #expect(!diff.isEmpty)
        #expect(diff.updated["root"] != nil)

        try? FileManager.default.removeItem(at: fileURL)
    }

    @Test("Unwatch removes watcher")
    func testUnwatch() async throws {
        let engine = HotReloadEngine()
        let tempDir = FileManager.default.temporaryDirectory
        let fileURL = tempDir.appendingPathComponent("test-\(UUID().uuidString).json")

        let ir = FlexKitIR(name: "Test", root: NodeDescriptor(type: "View"))
        try JSONEncoder().encode(ir).write(to: fileURL)

        try engine.watch(path: fileURL.path) { }
        #expect(engine.watchedPaths.count == 1)

        engine.unwatch(path: fileURL.path)
        #expect(engine.watchedPaths.isEmpty)

        try? FileManager.default.removeItem(at: fileURL)
    }

    @Test("Incremental update invokes onReload")
    func testIncrementalUpdate() async throws {
        let engine = HotReloadEngine()
        var called = false
        engine.onReload = { path, diff in
            called = true
        }

        let node = NodeDescriptor(type: "Text")
        let diff = IRDiff(added: [node])
        try await engine.incrementalUpdate(diff: diff)
        #expect(called)
    }
}

@Suite("HotReloadError Tests")
struct HotReloadErrorTests {
    @Test("Error descriptions are correct")
    func testErrorDescriptions() {
        #expect(HotReloadError.fileNotFound("/path").errorDescription?.contains("/path") == true)
        #expect(HotReloadError.readError("msg").errorDescription?.contains("Read") == true)
        #expect(HotReloadError.parseError("msg").errorDescription?.contains("Parse") == true)
        #expect(HotReloadError.reloadError("msg").errorDescription?.contains("Reload") == true)
        #expect(HotReloadError.notSupported.errorDescription?.contains("not supported") == true)
    }
}
