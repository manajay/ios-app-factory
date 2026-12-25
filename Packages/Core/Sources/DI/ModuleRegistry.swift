import Foundation

/// Manages feature module registration, dependency resolution, and lifecycle.
///
/// The ModuleRegistry handles:
/// - Module registration with dependency ordering
/// - Lazy activation (modules activate on first access)
/// - Service registration
///
/// Inspired by Telegram iOS's AccountContext pattern.
public final class ModuleRegistry {
    public static let shared = ModuleRegistry()

    private let container: Container
    private let lock = NSLock()
    private var modules: [String: FeatureModule] = [:]
    private var activatedModules: Set<String> = []
    private var registrationOrder: [String] = []

    public init(container: Container = .shared) {
        self.container = container
    }

    /// Register a feature module
    /// - Parameter module: The module to register
    /// - Throws: If a module with the same identifier is already registered
    public func register(_ module: FeatureModule) throws {
        lock.lock()
        defer { lock.unlock() }

        let identifier = type(of: module).identifier
        guard modules[identifier] == nil else {
            throw ModuleError.duplicateRegistration(identifier)
        }

        modules[identifier] = module
        registrationOrder.append(identifier)
    }

    /// Activate a specific module and its dependencies
    /// - Parameter identifier: The module identifier to activate
    /// - Parameter routeRegistry: Optional route registry for module route registration
    /// - Throws: If module not found or dependencies cannot be resolved
    public func activate(_ identifier: String, routeRegistry: RouteRegistering? = nil) throws {
        lock.lock()
        defer { lock.unlock() }

        guard !activatedModules.contains(identifier) else { return }
        guard let module = modules[identifier] else {
            throw ModuleError.notFound(identifier)
        }

        // Activate dependencies first
        for depId in type(of: module).dependencies {
            guard !activatedModules.contains(depId) else { continue }
            guard let depModule = modules[depId] else {
                throw ModuleError.dependencyNotFound(identifier, depId)
            }
            depModule.registerServices(in: container)
            if let registry = routeRegistry {
                depModule.registerRoutes(in: registry)
            }
            depModule.onActivate()
            activatedModules.insert(depId)
        }

        // Activate this module
        module.registerServices(in: container)
        if let registry = routeRegistry {
            module.registerRoutes(in: registry)
        }
        module.onActivate()
        activatedModules.insert(identifier)
    }

    /// Activate all registered modules in dependency order
    /// - Parameter routeRegistry: Optional route registry for module route registration
    /// - Throws: If any module cannot be activated
    public func activateAll(routeRegistry: RouteRegistering? = nil) throws {
        for identifier in registrationOrder {
            try activate(identifier, routeRegistry: routeRegistry)
        }
    }

    /// Check if a module is registered
    public func isRegistered(_ identifier: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return modules[identifier] != nil
    }

    /// Check if a module is activated
    public func isActivated(_ identifier: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return activatedModules.contains(identifier)
    }

    /// Get all registered module identifiers
    public var registeredModules: [String] {
        lock.lock()
        defer { lock.unlock() }
        return registrationOrder
    }

    /// Get all activated module identifiers
    public var activatedModulesList: [String] {
        lock.lock()
        defer { lock.unlock() }
        return Array(activatedModules)
    }

    /// Deactivate a module
    public func deactivate(_ identifier: String) {
        lock.lock()
        defer { lock.unlock() }

        guard activatedModules.contains(identifier),
              let module = modules[identifier] else { return }

        module.onDeactivate()
        activatedModules.remove(identifier)
    }
}

// MARK: - Errors

public enum ModuleError: Error, Equatable {
    case duplicateRegistration(String)
    case notFound(String)
    case dependencyNotFound(String, String)
}

extension ModuleError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .duplicateRegistration(let id):
            return "Module '\(id)' is already registered"
        case .notFound(let id):
            return "Module '\(id)' not found"
        case .dependencyNotFound(let module, let dep):
            return "Module '\(module)' requires dependency '\(dep)' which is not registered"
        }
    }
}
