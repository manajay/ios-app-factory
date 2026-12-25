import Foundation

/// A type-safe, hierarchical environment for passing typed values through the view tree.
///
/// Environment uses type names as keys internally, providing compile-time type safety
/// at the API level. Child environments inherit parent values and can override locally.
///
/// Usage:
/// ```swift
/// // Create and populate
/// let env = Environment()
/// env.set(String.self, "Alice")
/// env.set(Int.self, 42)
///
/// // Read
/// let name: String? = env[String.self]  // "Alice"
///
/// // Immutable update — returns new child, original unchanged
/// let modified = env.withUpdated(Int.self, 99)
/// modified[String.self]  // "Alice" (inherited)
/// modified[Int.self]     // 99 (overridden)
/// env[Int.self]          // 42 (unchanged)
/// ```
///
/// Integration with DI Container:
/// ```swift
/// let env = Environment(resolving: ChatService.self, ThemeManager.self, from: container)
/// let chatService: ChatService? = env[ChatService.self]
/// ```
public final class Environment: @unchecked Sendable {

    // MARK: - Storage

    private var storage: [String: Any]
    private let parent: Environment?
    private let lock = NSLock()

    /// Empty environment with no values and no parent.
    public static let empty = Environment()

    /// Root environment (no parent, no values).
    public init() {
        self.storage = [:]
        self.parent = nil
    }

    /// Child environment with local overrides and a parent for fallback lookups.
    private init(storage: [String: Any], parent: Environment?) {
        self.storage = storage
        self.parent = parent
    }

    // MARK: - Type-safe Access

    /// Get a typed value. Lookup order: local → parent chain → nil.
    public subscript<Value>(type: Value.Type) -> Value? {
        value(for: type)
    }

    /// Get a typed value.
    public func value<Value>(for type: Value.Type) -> Value? {
        let key = String(describing: type)
        lock.lock()
        let local = storage[key]
        lock.unlock()
        if let local = local {
            return local as? Value
        }
        return parent?.value(for: type)
    }

    /// Set a typed value (mutating). Only affects local storage.
    @discardableResult
    public func set<Value>(_ type: Value.Type, _ value: Value) -> Self {
        let key = String(describing: type)
        lock.lock()
        storage[key] = value
        lock.unlock()
        return self
    }

    /// Non-mutating update — returns a new environment with the override.
    /// The original is unchanged for values not in the override.
    /// Parent mutations remain visible through the child's parent reference.
    ///
    /// ```swift
    /// let base = Environment().set(String.self, "Alice")
    /// let modified = base.withUpdated(Int.self, 42)
    ///
    /// base[Int.self]       // nil
    /// modified[Int.self]    // 42
    /// modified[String.self] // "Alice"
    ///
    /// // Parent changes visible to child:
    /// base.set(Double.self, 3.14)
    /// modified[Double.self] // 3.14
    /// ```
    public func withUpdated<Value>(_ type: Value.Type, _ value: Value) -> Environment {
        let child = Environment(storage: [:], parent: self)
        let key = String(describing: type)
        child.storage[key] = value
        return child
    }

    /// Remove a typed value from local storage.
    @discardableResult
    public func removeValue<Value>(for type: Value.Type) -> Self {
        let key = String(describing: type)
        lock.lock()
        storage.removeValue(forKey: key)
        lock.unlock()
        return self
    }

    /// Whether a value exists for the given type (local or inherited).
    public func contains<Value>(_ type: Value.Type) -> Bool {
        return value(for: type) != nil
    }

    // MARK: - Bulk Access

    /// All resolved values (local overrides take precedence over parent).
    public var all: [String: Any] {
        if let parent = parent {
            var merged = parent.all
            lock.lock()
            let localSnapshot = storage
            lock.unlock()
            for (key, value) in localSnapshot {
                merged[key] = value
            }
            return merged
        }
        lock.lock()
        defer { lock.unlock() }
        return storage
    }

    /// Whether this environment has any values (local or inherited).
    public var isEmpty: Bool {
        lock.lock()
        let localEmpty = storage.isEmpty
        lock.unlock()
        if !localEmpty { return false }
        return parent?.isEmpty ?? true
    }

    /// Total count of resolved values.
    public var count: Int {
        return all.count
    }

    // MARK: - Merge

    /// Merge another environment's local values into a new environment.
    /// Values from `other` take precedence.
    public func merging(_ other: Environment) -> Environment {
        lock.lock()
        var newStorage = storage
        lock.unlock()
        for (key, value) in other.localValues {
            newStorage[key] = value
        }
        return Environment(storage: newStorage, parent: parent)
    }

    /// Local values only (no parent).
    private var localValues: [String: Any] {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }

    // MARK: - DI Container Integration

    /// Create an environment pre-populated with services from a DI Container.
    ///
    /// ```swift
    /// let env = Environment(resolving: ChatService.self, ThemeManager.self, from: container)
    /// ```
    public convenience init<Service>(
        resolving serviceType: Service.Type,
        from container: Container
    ) {
        self.init()
        if let service = container.resolveOptional(serviceType) {
            set(serviceType, service)
        }
    }

    /// Create an environment pre-populated with two services from a DI Container.
    public convenience init<S1, S2>(
        resolving type1: S1.Type, _ type2: S2.Type,
        from container: Container
    ) {
        self.init()
        if let s1 = container.resolveOptional(type1) { set(type1, s1) }
        if let s2 = container.resolveOptional(type2) { set(type2, s2) }
    }

    /// Create an environment pre-populated with three services from a DI Container.
    public convenience init<S1, S2, S3>(
        resolving type1: S1.Type, _ type2: S2.Type, _ type3: S3.Type,
        from container: Container
    ) {
        self.init()
        if let s1 = container.resolveOptional(type1) { set(type1, s1) }
        if let s2 = container.resolveOptional(type2) { set(type2, s2) }
        if let s3 = container.resolveOptional(type3) { set(type3, s3) }
    }
}
