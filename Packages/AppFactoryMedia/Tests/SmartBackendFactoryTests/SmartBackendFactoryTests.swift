import XCTest
@testable import SmartBackendFactory
@testable import VideoPlayerBackend

final class SmartBackendFactoryTests: XCTestCase {
    func testDefaultEnvironmentIsDetected() {
        let factory = SmartBackendFactory()
        #if targetEnvironment(simulator)
        XCTAssertEqual(factory.environment, .simulator)
        #else
        XCTAssertEqual(factory.environment, .device)
        #endif
    }

    func testCustomEnvironmentProviderIsUsed() {
        let factory = SmartBackendFactory(environmentProvider: { .simulator })
        XCTAssertEqual(factory.environment, .simulator)

        let factory2 = SmartBackendFactory(environmentProvider: { .device })
        XCTAssertEqual(factory2.environment, .device)
    }

    func testCreateBackendReturnsAVPlayerBackend() {
        let factory = SmartBackendFactory()
        let backend = factory.createBackend()
        // In Phase 1, the factory always returns an AVPlayerBackend.
        XCTAssertTrue(backend is AVPlayerBackend)
    }

    func testCreateBackendReturnsNewInstanceEachTime() {
        let factory = SmartBackendFactory()
        let backend1 = factory.createBackend()
        let backend2 = factory.createBackend()
        XCTAssertFalse(backend1 === backend2)
    }
}
