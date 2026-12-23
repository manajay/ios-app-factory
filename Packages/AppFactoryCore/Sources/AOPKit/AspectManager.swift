import Foundation
#if canImport(ObjectiveC)
import ObjectiveC

public final class AspectManager: @unchecked Sendable {
    public static let shared = AspectManager()
    private let lock = NSLock()
    private var aspects: [(aspect: Aspect, cls: AnyClass, selector: Selector)] = []

    public init() {}

    public func register(aspect: Aspect, for cls: AnyClass, selector: Selector) {
        lock.lock()
        aspects.append((aspect, cls, selector))
        lock.unlock()
    }

    public func unregister(aspect: Aspect) {
        lock.lock()
        aspects.removeAll { $0.aspect === aspect }
        lock.unlock()
    }

    public func aspects(for cls: AnyClass, selector: Selector) -> [Aspect] {
        lock.lock()
        defer { lock.unlock() }
        return aspects.filter { $0.cls == cls && $0.selector == selector }.map(\.aspect)
    }
}
#endif
