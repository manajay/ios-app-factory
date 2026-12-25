import Foundation

public protocol Message {
    static var name: String { get }
}

public extension Message {
    static var name: String { String(describing: Self.self) }
}
