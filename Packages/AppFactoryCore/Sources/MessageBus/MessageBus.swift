import Foundation
import ReactiveKit

public actor MessageBus {
    public static let shared = MessageBus()

    private var handlers: [String: [UUID: (Any) -> Void]] = [:]

    public init() {}

    public func subscribe<M: Message>(_ type: M.Type, handler: @escaping (M) -> Void) -> Disposable {
        let name = M.name
        let id = UUID()
        handlers[name, default: [:]][id] = { any in
            if let msg = any as? M { handler(msg) }
        }
        return AnonymousDisposable { [weak self] in
            Task { await self?.removeHandler(name: name, id: id) }
        }
    }

    public func publish<M: Message>(_ message: M) {
        let name = M.name
        guard let map = handlers[name] else { return }
        for handler in map.values {
            handler(message)
        }
    }

    private func removeHandler(name: String, id: UUID) {
        handlers[name]?.removeValue(forKey: id)
    }
}
