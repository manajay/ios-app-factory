import Foundation

/// Type-safe key/value persistence. Getters return zero values for absent
/// booleans/numbers, matching `UserDefaults`; use `contains(key:)` when
/// presence matters.
public protocol KeyValueStore {
    func string(forKey key: String) -> String?
    func data(forKey key: String) -> Data?
    func bool(forKey key: String) -> Bool
    func integer(forKey key: String) -> Int
    func double(forKey key: String) -> Double

    func set(_ value: String?, forKey key: String)
    func set(_ value: Data?, forKey key: String)
    func set(_ value: Bool?, forKey key: String)
    func set(_ value: Int?, forKey key: String)
    func set(_ value: Double?, forKey key: String)

    func contains(key: String) -> Bool
    func removeValue(forKey key: String)
    func removeAll()
}
