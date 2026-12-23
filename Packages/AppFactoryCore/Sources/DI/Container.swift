import Foundation

/// Object lifetime used by ``Container``.
public enum ServiceLifetime: Sendable, Equatable {
    /// One cached instance per container.
    case single
    /// A new instance on every resolution.
    case transient

    /// Alias for `.single`.
    public static let singleton = ServiceLifetime.single
}

/// Resolution failures exposed by the dependency container.
public enum DIError: Error, Equatable, LocalizedError {
    case serviceNotRegistered(String)
    case typeMismatch(expected: String, actual: String)

    public var errorDescription: String? {
        switch self {
        case .serviceNotRegistered(let service):
            return "No registration found for \(service)"
        case .typeMismatch(let expected, let actual):
            return "Expected \(expected), but factory returned \(actual)"
        }
    }
}

/// A small thread-safe service container. Factories receive the container so
/// dependencies can be resolved recursively. The recursive lock permits a
/// factory to resolve another service on the same thread.
public final class Container: @unchecked Sendable {
    public static let shared = Container()

    private struct Registration {
        let lifetime: ServiceLifetime
        let factory: (Container) throws -> Any
    }

    private let lock = NSRecursiveLock()
    private var registrations: [ObjectIdentifier: Registration] = [:]
    private var singletonInstances: [ObjectIdentifier: Any] = [:]

    public init() {}

    public func register<Service>(
        _ type: Service.Type = Service.self,
        lifetime: ServiceLifetime = .single,
        factory: @escaping (Container) throws -> Service
    ) {
        let key = ObjectIdentifier(Service.self)
        lock.lock()
        registrations[key] = Registration(lifetime: lifetime, factory: factory)
        singletonInstances.removeValue(forKey: key)
        lock.unlock()
    }

    public func register<Service>(
        _ type: Service.Type = Service.self,
        instance: Service
    ) {
        register(type, lifetime: .single) { _ in instance }
    }

    public func registerSingleton<Service>(
        _ type: Service.Type = Service.self,
        factory: @escaping (Container) throws -> Service
    ) {
        register(type, lifetime: .single, factory: factory)
    }

    public func registerTransient<Service>(
        _ type: Service.Type = Service.self,
        factory: @escaping (Container) throws -> Service
    ) {
        register(type, lifetime: .transient, factory: factory)
    }

    public func resolve<Service>(
        _ type: Service.Type = Service.self
    ) throws -> Service {
        let key = ObjectIdentifier(Service.self)
        let expectedName = String(describing: Service.self)
        lock.lock()
        defer { lock.unlock() }

        guard let registration = registrations[key] else {
            throw DIError.serviceNotRegistered(expectedName)
        }

        if registration.lifetime == .single,
           let cached = singletonInstances[key] as? Service {
            return cached
        }

        let value = try registration.factory(self)
        guard let service = value as? Service else {
            throw DIError.typeMismatch(
                expected: expectedName,
                actual: String(describing: type(of: value))
            )
        }

        if registration.lifetime == .single {
            singletonInstances[key] = service
        }
        return service
    }

    public func resolveOptional<Service>(
        _ type: Service.Type = Service.self
    ) -> Service? {
        try? resolve(type)
    }

    public func isRegistered<Service>(_ type: Service.Type = Service.self) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return registrations[ObjectIdentifier(Service.self)] != nil
    }

    public func remove<Service>(_ type: Service.Type = Service.self) {
        lock.lock()
        let key = ObjectIdentifier(Service.self)
        registrations.removeValue(forKey: key)
        singletonInstances.removeValue(forKey: key)
        lock.unlock()
    }

    public func removeAll() {
        lock.lock()
        registrations.removeAll()
        singletonInstances.removeAll()
        lock.unlock()
    }
}

public typealias DIContainer = Container
public typealias Lifetime = ServiceLifetime
