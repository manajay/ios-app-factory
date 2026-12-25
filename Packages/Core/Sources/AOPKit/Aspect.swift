import Foundation

public protocol Aspect: AnyObject {
    func before(_ target: AnyObject, selector: Selector, arguments: [Any]?)
    func after(_ target: AnyObject, selector: Selector, result: Any?)
}

public extension Aspect {
    func before(_ target: AnyObject, selector: Selector, arguments: [Any]?) {}
    func after(_ target: AnyObject, selector: Selector, result: Any?) {}
}
