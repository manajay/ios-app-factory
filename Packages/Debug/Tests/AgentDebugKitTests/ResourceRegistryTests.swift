// ResourceRegistryTests.swift
// Tests for MCP Resource Registry

import XCTest
@testable import AgentDebugKit

final class ResourceRegistryTests: XCTestCase {
    
    var registry: MCPResourceRegistry!
    
    override func setUp() {
        super.setUp()
        registry = MCPResourceRegistry()
    }
    
    // MARK: - Registration Tests
    
    func testRegisterResource() {
        let resource = MockResource(uri: "test://resource")
        registry.register(resource)
        
        let resources = registry.listResources()
        XCTAssertEqual(resources.count, 1)
        XCTAssertEqual(resources.first?.uri, "test://resource")
    }
    
    func testRegisterMultipleResources() {
        let resource1 = MockResource(uri: "test://resource1")
        let resource2 = MockResource(uri: "test://resource2")
        let resource3 = MockResource(uri: "test://resource3")
        
        registry.register(resource1)
        registry.register(resource2)
        registry.register(resource3)
        
        let resources = registry.listResources()
        XCTAssertEqual(resources.count, 3)
        
        // Should be sorted by URI
        XCTAssertEqual(resources[0].uri, "test://resource1")
        XCTAssertEqual(resources[1].uri, "test://resource2")
        XCTAssertEqual(resources[2].uri, "test://resource3")
    }
    
    func testUnregisterResource() {
        let resource = MockResource(uri: "test://resource")
        registry.register(resource)
        
        XCTAssertEqual(registry.listResources().count, 1)
        
        registry.unregister(uri: "test://resource")
        
        XCTAssertEqual(registry.listResources().count, 0)
    }
    
    // MARK: - Read Tests
    
    func testReadResource() {
        let resource = MockResource(uri: "test://resource", content: "test content")
        registry.register(resource)
        
        let result = registry.read(uri: "test://resource")
        
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.uri, "test://resource")
        XCTAssertEqual(result?.text, "test content")
        XCTAssertEqual(result?.mimeType, "text/plain")
    }
    
    func testReadNonexistentResource() {
        let result = registry.read(uri: "nonexistent://resource")
        XCTAssertNil(result)
    }
    
    // MARK: - Resource Definition Tests
    
    func testResourceDefinition() {
        let resource = MockResource(
            uri: "test://resource",
            name: "Test Resource",
            description: "A test resource",
            mimeType: "application/json"
        )
        registry.register(resource)
        
        let resources = registry.listResources()
        XCTAssertEqual(resources.first?.uri, "test://resource")
        XCTAssertEqual(resources.first?.name, "Test Resource")
        XCTAssertEqual(resources.first?.description, "A test resource")
        XCTAssertEqual(resources.first?.mimeType, "application/json")
    }
    
    // MARK: - Subscription Tests
    
    func testSubscribableResource() {
        let resource = MockResource(uri: "test://resource", subscribable: true)
        registry.register(resource)
        
        let resources = registry.listResources()
        XCTAssertTrue(resources.first?.subscribable ?? false)
    }
    
    func testNonSubscribableResource() {
        let resource = MockResource(uri: "test://resource", subscribable: false)
        registry.register(resource)
        
        let resources = registry.listResources()
        XCTAssertFalse(resources.first?.subscribable ?? true)
    }
}

// MARK: - Mock Resource

private class MockResource: MCPResourceHandler {
    let resourceURI: String
    let resourceName: String
    let resourceDescription: String
    let resourceMimeType: String
    let resourceContent: String
    let isSubscribable: Bool
    
    init(
        uri: String,
        name: String = "Mock Resource",
        description: String = "A mock resource",
        mimeType: String = "text/plain",
        content: String = "mock content",
        subscribable: Bool = false
    ) {
        self.resourceURI = uri
        self.resourceName = name
        self.resourceDescription = description
        self.resourceMimeType = mimeType
        self.resourceContent = content
        self.isSubscribable = subscribable
    }
    
    var definition: MCPResource {
        MCPResource(
            uri: resourceURI,
            name: resourceName,
            description: resourceDescription,
            mimeType: resourceMimeType
        )
    }
    
    var subscribable: Bool { isSubscribable }
    
    func read() -> MCPResourceContent? {
        MCPResourceContent(
            uri: resourceURI,
            mimeType: resourceMimeType,
            text: resourceContent
        )
    }
}
