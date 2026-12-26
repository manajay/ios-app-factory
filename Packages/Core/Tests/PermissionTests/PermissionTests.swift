import XCTest
@testable import Permission

final class PermissionTests: XCTestCase {
    
    func testDefaultPermissions() {
        let manager = PermissionManager.shared
        let permissions = manager.getPermissions()
        
        XCTAssertEqual(permissions.readCode, .allow)
        XCTAssertEqual(permissions.writeCode, .ask)
        XCTAssertEqual(permissions.runTests, .allow)
        XCTAssertEqual(permissions.build, .allow)
        XCTAssertEqual(permissions.deploy, .never)
        XCTAssertEqual(permissions.network, .ask)
        XCTAssertEqual(permissions.fileSystem, .ask)
    }
    
    func testCheckPermission() {
        let manager = PermissionManager.shared
        
        XCTAssertEqual(manager.checkPermission("read_code"), .allow)
        XCTAssertEqual(manager.checkPermission("write_code"), .ask)
        XCTAssertEqual(manager.checkPermission("run_tests"), .allow)
        XCTAssertEqual(manager.checkPermission("build"), .allow)
        XCTAssertEqual(manager.checkPermission("deploy"), .never)
        XCTAssertEqual(manager.checkPermission("network"), .ask)
        XCTAssertEqual(manager.checkPermission("file_system"), .ask)
        XCTAssertEqual(manager.checkPermission("unknown_action"), .never)
    }
    
    func testRequestPermissionAllow() {
        let manager = PermissionManager.shared
        let expectation = XCTestExpectation(description: "Permission granted")
        
        manager.requestPermission("read_code") { granted in
            XCTAssertTrue(granted)
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 1.0)
    }
    
    func testRequestPermissionNever() {
        let manager = PermissionManager.shared
        let expectation = XCTestExpectation(description: "Permission denied")
        
        manager.requestPermission("deploy") { granted in
            XCTAssertFalse(granted)
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 1.0)
    }
    
    func testUpdatePermissions() {
        let manager = PermissionManager.shared
        var newPermissions = AgentPermissions()
        newPermissions.writeCode = .allow
        newPermissions.deploy = .ask
        
        manager.updatePermissions(newPermissions)
        
        XCTAssertEqual(manager.checkPermission("write_code"), .allow)
        XCTAssertEqual(manager.checkPermission("deploy"), .ask)
        
        // Reset to default
        manager.updatePermissions(AgentPermissions())
    }
    
    func testPermissionLevelCodable() throws {
        let level = PermissionLevel.allow
        let data = try JSONEncoder().encode(level)
        let decoded = try JSONDecoder().decode(PermissionLevel.self, from: data)
        
        XCTAssertEqual(level, decoded)
    }
    
    func testAgentPermissionsCodable() throws {
        var permissions = AgentPermissions()
        permissions.writeCode = .never
        permissions.deploy = .allow
        
        let data = try JSONEncoder().encode(permissions)
        let decoded = try JSONDecoder().decode(AgentPermissions.self, from: data)
        
        XCTAssertEqual(decoded.writeCode, .never)
        XCTAssertEqual(decoded.deploy, .allow)
    }
}
