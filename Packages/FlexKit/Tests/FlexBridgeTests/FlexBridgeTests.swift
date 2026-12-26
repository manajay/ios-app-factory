import Testing
import Foundation
import GRDB
@testable import FlexBridge
@testable import FlexRuntime

@Suite("DatabaseBridge Tests")
struct DatabaseBridgeTests {
    private func makeBridge() throws -> (DatabaseBridge, FlexRuntime) {
        let bridge = try DatabaseBridge.inMemory()
        let runtime = FlexRuntime()
        runtime.start()
        return (bridge, runtime)
    }

    @Test("Database can execute SQL")
    func testExecute() async throws {
        let (bridge, _) = try makeBridge()
        try await bridge.execute(sql: "CREATE TABLE test (id INTEGER PRIMARY KEY, name TEXT)", params: nil)
        try await bridge.execute(sql: "INSERT INTO test (name) VALUES (?)", params: ["Alice"])
    }

    @Test("Database can query SQL")
    func testQuery() async throws {
        let (bridge, _) = try makeBridge()
        try await bridge.execute(sql: "CREATE TABLE test (id INTEGER PRIMARY KEY, name TEXT)", params: nil)
        try await bridge.execute(sql: "INSERT INTO test (name) VALUES (?)", params: ["Alice"])
        try await bridge.execute(sql: "INSERT INTO test (name) VALUES (?)", params: ["Bob"])

        let results = try await bridge.query(sql: "SELECT * FROM test ORDER BY id", params: nil)
        #expect(results.count == 2)
        #expect(results[0]["name"] as? String == "Alice")
        #expect(results[1]["name"] as? String == "Bob")
    }

    @Test("Database can migrate")
    func testMigrate() async throws {
        let (bridge, _) = try makeBridge()
        try await bridge.migrate(version: 1, up: "CREATE TABLE users (id INTEGER PRIMARY KEY, name TEXT)")
        try await bridge.execute(sql: "INSERT INTO users (name) VALUES (?)", params: ["Test"])

        let results = try await bridge.query(sql: "SELECT * FROM users", params: nil)
        #expect(results.count == 1)
    }

    @Test("Database migration is idempotent")
    func testMigrateIdempotent() async throws {
        let (bridge, _) = try makeBridge()
        try await bridge.migrate(version: 1, up: "CREATE TABLE users (id INTEGER PRIMARY KEY)")
        // Running same migration again should not fail
        try await bridge.migrate(version: 1, up: "CREATE TABLE users (id INTEGER PRIMARY KEY)")
    }

    @Test("Database bridge registers with runtime")
    func testRegister() async throws {
        let (bridge, runtime) = try makeBridge()
        bridge.register(with: runtime)

        // Execute via JS
        let createResult = try runtime.evaluate(script: """
            FlexKit.Database.execute('CREATE TABLE test (id INTEGER PRIMARY KEY, value TEXT)')
        """)
        #expect(createResult != nil)

        // Wait for promise to resolve
        try await Task.sleep(nanoseconds: 100_000_000)

        let insertResult = try runtime.evaluate(script: """
            FlexKit.Database.execute("INSERT INTO test (value) VALUES ('hello')")
        """)
        #expect(insertResult != nil)
    }
}

@Suite("NetworkBridge Tests")
struct NetworkBridgeTests {
    @Test("NetworkBridge can be created")
    func testCreate() {
        let bridge = NetworkBridge()
        #expect(bridge != nil)
    }

    @Test("NetworkBridge registers with runtime")
    func testRegister() {
        let bridge = NetworkBridge()
        let runtime = FlexRuntime()
        runtime.start()
        bridge.register(with: runtime)

        // Verify the functions are registered
        let httpGet = runtime.get(path: "FlexKit.Network.httpGet")
        #expect(httpGet != nil)

        let httpPost = runtime.get(path: "FlexKit.Network.httpPost")
        #expect(httpPost != nil)
    }
}

@Suite("FileSystemBridge Tests")
struct FileSystemBridgeTests {
    private func makeBridge() -> (FileSystemBridge, URL) {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let bridge = FileSystemBridge(baseDirectory: tempDir)
        return (bridge, tempDir)
    }

    @Test("FileSystem can write and read file")
    func testWriteRead() async throws {
        let (bridge, _) = makeBridge()
        try await bridge.writeFile(path: "test.txt", data: "Hello, World!")
        let content = try await bridge.readFile(path: "test.txt")
        #expect(content == "Hello, World!")
    }

    @Test("FileSystem can list directory")
    func testListDir() async throws {
        let (bridge, _) = makeBridge()
        try await bridge.writeFile(path: "file1.txt", data: "1")
        try await bridge.writeFile(path: "file2.txt", data: "2")
        let files = try await bridge.listDir(path: "")
        #expect(files.contains("file1.txt"))
        #expect(files.contains("file2.txt"))
    }

    @Test("FileSystem can check existence")
    func testExists() async throws {
        let (bridge, _) = makeBridge()
        let existsBefore = try await bridge.exists(path: "test.txt")
        #expect(!existsBefore)

        try await bridge.writeFile(path: "test.txt", data: "test")
        let existsAfter = try await bridge.exists(path: "test.txt")
        #expect(existsAfter)
    }

    @Test("FileSystem can delete file")
    func testDelete() async throws {
        let (bridge, _) = makeBridge()
        try await bridge.writeFile(path: "test.txt", data: "test")
        try await bridge.delete(path: "test.txt")
        let exists = try await bridge.exists(path: "test.txt")
        #expect(!exists)
    }

    @Test("FileSystem throws on path traversal")
    func testPathTraversal() async {
        let (bridge, _) = makeBridge()
        await #expect(throws: FileSystemBridgeError.self) {
            try await bridge.readFile(path: "../etc/passwd")
        }
    }

    @Test("FileSystem throws on absolute path")
    func testAbsolutePath() async {
        let (bridge, _) = makeBridge()
        await #expect(throws: FileSystemBridgeError.self) {
            try await bridge.readFile(path: "/etc/passwd")
        }
    }

    @Test("FileSystem bridge registers with runtime")
    func testRegister() {
        let (bridge, _) = makeBridge()
        let runtime = FlexRuntime()
        runtime.start()
        bridge.register(with: runtime)

        let readFile = runtime.get(path: "FlexKit.FileSystem.readFile")
        #expect(readFile != nil)
    }
}

@Suite("SystemBridge Tests")
struct SystemBridgeTests {
    @Test("SystemBridge can log")
    func testLog() {
        let bridge = SystemBridge()
        var loggedMessage = ""
        var loggedLevel: LogLevel?
        bridge.logHandler = { message, level in
            loggedMessage = message
            loggedLevel = level
        }
        bridge.log(message: "test", level: .info)
        #expect(loggedMessage == "test")
        #expect(loggedLevel == .info)
    }

    @Test("SystemBridge can sleep")
    func testSleep() async {
        let bridge = SystemBridge()
        let start = Date()
        await bridge.sleep(ms: 100)
        let elapsed = Date().timeIntervalSince(start)
        #expect(elapsed >= 0.1)
    }

    @Test("SystemBridge can get device info")
    func testGetDeviceInfo() {
        let bridge = SystemBridge()
        let info = bridge.getDeviceInfo()
        #expect(info["systemName"] != nil)
        #expect(info["systemVersion"] != nil)
    }

    @Test("SystemBridge registers with runtime")
    func testRegister() {
        let bridge = SystemBridge()
        let runtime = FlexRuntime()
        runtime.start()
        bridge.register(with: runtime)

        let log = runtime.get(path: "FlexKit.System.log")
        #expect(log != nil)

        let getDeviceInfo = runtime.get(path: "FlexKit.System.getDeviceInfo")
        #expect(getDeviceInfo != nil)
    }
}

@Suite("UIBridge Tests")
struct UIBridgeTests {
    @Test("UIBridge can be created")
    func testCreate() {
        let bridge = UIBridge()
        #expect(bridge != nil)
    }

    @Test("UIBridge can render component")
    func testRender() {
        let bridge = UIBridge()
        var renderedComponent: [String: Any]?
        bridge.renderHandler = { component in
            renderedComponent = component
        }
        bridge.render(component: ["type": "text", "text": "Hello"])
        // Wait for async dispatch
        Thread.sleep(forTimeInterval: 0.1)
        #expect(renderedComponent?["type"] as? String == "text")
    }

    @Test("UIBridge registers with runtime")
    func testRegister() {
        let bridge = UIBridge()
        let runtime = FlexRuntime()
        runtime.start()
        bridge.register(with: runtime)

        let render = runtime.get(path: "FlexKit.UI.render")
        #expect(render != nil)

        let showToast = runtime.get(path: "FlexKit.UI.showToast")
        #expect(showToast != nil)
    }
}

@Suite("FlexBridgeRegistry Tests")
struct FlexBridgeRegistryTests {
    @Test("Registry can register all bridges")
    func testRegisterAll() throws {
        let runtime = FlexRuntime()
        runtime.start()
        let registry = FlexBridgeRegistry(runtime: runtime)
        try registry.registerAll()

        #expect(registry.database != nil)
        #expect(registry.network != nil)
        #expect(registry.fileSystem != nil)
        #expect(registry.system != nil)
        #expect(registry.ui != nil)
    }

    @Test("Registry can register individual bridges")
    func testRegisterIndividual() throws {
        let runtime = FlexRuntime()
        runtime.start()
        let registry = FlexBridgeRegistry(runtime: runtime)

        try registry.registerSystem()
        #expect(registry.system != nil)
        #expect(registry.database == nil)
    }
}
