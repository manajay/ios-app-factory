import Foundation

public protocol MessageHandler: AnyObject {
    associatedtype M: Message
    func handle(_ message: M)
}
