#if canImport(UIKit)
import UIKit

// MARK: - Associated Object Key

private var environmentKey: UInt8 = 0

// MARK: - UIViewController + Environment

extension UIViewController {

    /// The environment for this view controller. Set to propagate typed values
    /// through the view hierarchy.
    ///
    /// When read, falls back to the parent view controller's environment if not set locally.
    /// This creates a chain: child → parent → grandparent → ... → root.
    public var environment: Environment {
        get {
            if let env = objc_getAssociatedObject(self, &environmentKey) as? Environment {
                return env
            }
            // Fallback to parent's environment
            if let parent = parent ?? navigationController?.parent {
                return parent.environment
            }
            return .empty
        }
        set {
            objc_setAssociatedObject(self, &environmentKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    /// Whether this view controller has a locally-set environment (not inherited).
    public var hasLocalEnvironment: Bool {
        objc_getAssociatedObject(self, &environmentKey) is Environment
    }
}

// MARK: - Navigation Propagation

extension UINavigationController {

    /// Push a view controller and propagate the current environment to it.
    /// The pushed VC receives a child environment that inherits from the current top VC's environment.
    public func pushWithEnvironment(
        _ viewController: UIViewController,
        configure: ((Environment) -> Void)? = nil,
        animated: Bool = true
    ) {
        let parentEnv = topViewController?.environment ?? environment
        let childEnv = parentEnv.withUpdated(type(of: viewController), viewController)
        configure?(childEnv)
        viewController.environment = childEnv
        pushViewController(viewController, animated: animated)
    }
}

// MARK: - Convenience

extension UIViewController {

    /// Set a typed value in this view controller's environment.
    /// If no local environment exists, creates one inheriting from parent.
    @discardableResult
    public func setEnvironmentValue<Value>(_ type: Value.Type, _ value: Value) -> Self {
        if !hasLocalEnvironment {
            environment = parent?.environment.withUpdated(type, value) ?? Environment().set(type, value)
        } else {
            environment.set(type, value)
        }
        return self
    }

    /// Get a typed value from this view controller's environment.
    public func environmentValue<Value>(_ type: Value.Type) -> Value? {
        return environment[type]
    }
}

#endif
