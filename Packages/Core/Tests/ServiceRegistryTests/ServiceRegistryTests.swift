import XCTest
@testable import ServiceRegistry

// MARK: - Mock Types (must be at file level for protocol conformance)

protocol MockServiceProtocol: ServiceProtocol {
    func doSomething() -> String
}

final class MockServiceImpl: MockServiceProtocol {
    func doSomething() -> String { "done" }
}

final class ServiceRegistryTests: XCTestCase {
    
    override func setUp() {
        super.setUp()
        ServiceRegistry.shared.resetAll()
    }
    
    override func tearDown() {
        ServiceRegistry.shared.resetAll()
        super.tearDown()
    }
    
    // MARK: - 基础注册和解析
    
    func testRegisterAndResolveSingleton() {
        // Given
        ServiceRegistry.shared.register(MockServiceProtocol.self, lifecycle: .singleton) {
            MockServiceImpl()
        }
        
        // When
        let service1 = ServiceRegistry.shared.resolve(MockServiceProtocol.self)
        let service2 = ServiceRegistry.shared.resolve(MockServiceProtocol.self)
        
        // Then
        XCTAssertNotNil(service1)
        XCTAssertNotNil(service2)
        XCTAssertTrue(service1 === service2, "Singleton should return same instance")
    }
    
    func testRegisterAndResolveTransient() {
        // Given
        ServiceRegistry.shared.register(MockServiceProtocol.self, lifecycle: .transient) {
            MockServiceImpl()
        }
        
        // When
        let service1 = ServiceRegistry.shared.resolve(MockServiceProtocol.self)
        let service2 = ServiceRegistry.shared.resolve(MockServiceProtocol.self)
        
        // Then
        XCTAssertNotNil(service1)
        XCTAssertNotNil(service2)
        XCTAssertFalse(service1 === service2, "Transient should return different instances")
    }
    
    func testRegisterAndResolveUserScoped() {
        // Given
        ServiceRegistry.shared.register(MockServiceProtocol.self, lifecycle: .userScoped) {
            MockServiceImpl()
        }
        
        // When
        let service1 = ServiceRegistry.shared.resolve(MockServiceProtocol.self)
        let service2 = ServiceRegistry.shared.resolve(MockServiceProtocol.self)
        
        // Then
        XCTAssertNotNil(service1)
        XCTAssertTrue(service1 === service2, "UserScoped should return same instance within session")
    }
    
    func testClearUserScoped() {
        // Given
        ServiceRegistry.shared.register(MockServiceProtocol.self, lifecycle: .userScoped) {
            MockServiceImpl()
        }
        let service1 = ServiceRegistry.shared.resolve(MockServiceProtocol.self)
        XCTAssertNotNil(service1)
        
        // When
        ServiceRegistry.shared.clearUserScoped()
        
        // Then
        // 清空后重新解析应该返回 nil（因为 userScoped 服务被清空了）
        let service2 = ServiceRegistry.shared.resolve(MockServiceProtocol.self)
        XCTAssertNil(service2, "UserScoped service should be nil after clear")
    }
    
    // MARK: - 未注册服务
    
    func testResolveUnregisteredService() {
        // When
        let service = ServiceRegistry.shared.resolve(MockServiceProtocol.self)
        
        // Then
        XCTAssertNil(service)
    }
    
    func testResolveOrThrowUnregisteredService() {
        // When & Then
        XCTAssertThrowsError(try ServiceRegistry.shared.resolveOrThrow(MockServiceProtocol.self))
    }
    
    // MARK: - 实例注册
    
    func testRegisterInstance() {
        // Given
        let instance = MockServiceImpl()
        ServiceRegistry.shared.register(MockServiceProtocol.self, instance: instance)
        
        // When
        let resolved = ServiceRegistry.shared.resolve(MockServiceProtocol.self)
        
        // Then
        XCTAssertTrue(resolved === instance)
    }
    
    // MARK: - 检查
    
    func testIsRegistered() {
        // Given
        XCTAssertFalse(ServiceRegistry.shared.isRegistered(MockServiceProtocol.self))
        
        // When
        ServiceRegistry.shared.register(MockServiceProtocol.self) {
            MockServiceImpl()
        }
        
        // Then
        XCTAssertTrue(ServiceRegistry.shared.isRegistered(MockServiceProtocol.self))
    }
}
