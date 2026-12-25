import Foundation

/// `UserDefaults` implementation of ``KeyValueStore``.
public final class UserDefaultsStore: KeyValueStore {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Creates a store backed by an isolated named suite.
    public convenience init?(suiteName: String) {
        guard let defaults = UserDefaults(suiteName: suiteName) else { return nil }
        self.init(defaults: defaults)
    }

    public func string(forKey key: String) -> String? { defaults.string(forKey: key) }
    public func data(forKey key: String) -> Data? { defaults.data(forKey: key) }
    public func bool(forKey key: String) -> Bool { defaults.bool(forKey: key) }
    public func integer(forKey key: String) -> Int { defaults.integer(forKey: key) }
    public func double(forKey key: String) -> Double { defaults.double(forKey: key) }

    public func set(_ value: String?, forKey key: String) { defaults.set(value, forKey: key) }
    public func set(_ value: Data?, forKey key: String) { defaults.set(value, forKey: key) }
    public func set(_ value: Bool?, forKey key: String) { defaults.set(value, forKey: key) }
    public func set(_ value: Int?, forKey key: String) { defaults.set(value, forKey: key) }
    public func set(_ value: Double?, forKey key: String) { defaults.set(value, forKey: key) }

    public func contains(key: String) -> Bool { defaults.object(forKey: key) != nil }
    public func removeValue(forKey key: String) { defaults.removeObject(forKey: key) }

    public func removeAll() {
        for key in defaults.dictionaryRepresentation().keys {
            defaults.removeObject(forKey: key)
        }
    }
}
