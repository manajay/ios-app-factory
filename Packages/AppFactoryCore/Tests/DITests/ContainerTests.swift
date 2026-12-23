import XCTest
@testable import DI

final class ContainerTests: XCTestCase {
    func testTransientRegistrationCreatesNewInstanceEachTime() throws {
        let container = Container()
        let counter = FactoryCounter()
        container.register(Service.self, lifetime: .transient) { _ in
            counter.make()
            return Service()
        }

        let first = try container.resolve(Service.self)
        let second = try container.resolve(Service.self)

        XCTAssertFalse(first === second)
        XCTAssertEqual(counter.count, 2)
    }

    func testSingletonRegistrationReusesInstance() throws {
        let container = Container()
        let counter = FactoryCounter()
        container.register(Service.self, lifetime: .singleton) { _ in
            counter.make()
            return Service()
        }

        let first = try container.resolve(Service.self)
        let second = try container.resolve(Service.self)

        XCTAssertTrue(first === second)
        XCTAssertEqual(counter.count, 1)
    }

    func testInstanceRegistrationReturnsTheSameInstance() throws {
        let container = Container()
        let existing = Service()
        container.register(Service.self, instance: existing)

        XCTAssertTrue(try container.resolve(Service.self) === existing)
    }

    func testFactoryCanResolveDependencies() throws {
        let container = Container()
        container.register(Repository.self) { resolver in
            Repository(service: try resolver.resolve(Service.self))
        }
        container.register(Service.self) { _ in Service() }

        let repository = try container.resolve(Repository.self)

        XCTAssertTrue(repository.service === (try container.resolve(Service.self)))
    }

    func testMissingRegistrationThrowsDescriptiveError() {
        let container = Container()

        XCTAssertThrowsError(try container.resolve(Service.self)) { error in
            guard case DIError.serviceNotRegistered(let name) = error else {
                return XCTFail("Expected serviceNotRegistered, got \(error)")
            }
            XCTAssertTrue(name.contains("Service"))
        }
        XCTAssertNil(container.resolveOptional(Service.self))
    }

    func testRemoveAndRemoveAllClearRegistrationsAndSingletons() throws {
        let container = Container()
        container.register(Service.self) { _ in Service() }
        let first = try container.resolve(Service.self)

        container.remove(Service.self)
        XCTAssertFalse(container.isRegistered(Service.self))
        XCTAssertThrowsError(try container.resolve(Service.self))

        container.register(Service.self) { _ in Service() }
        let second = try container.resolve(Service.self)
        XCTAssertFalse(first === second)

        container.removeAll()
        XCTAssertFalse(container.isRegistered(Service.self))
    }
}

private final class Service {
    init() {}
}

private final class Repository {
    let service: Service

    init(service: Service) {
        self.service = service
    }
}

private final class FactoryCounter {
    private(set) var count = 0

    func make() {
        count += 1
    }
}
