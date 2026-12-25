#if canImport(UIKit)
import UIKit

/// Configuration for an animation
public struct AnimationConfig {
    public let duration: TimeInterval
    public let delay: TimeInterval
    public let options: UIView.AnimationOptions

    public init(
        duration: TimeInterval = 0.3,
        delay: TimeInterval = 0,
        options: UIView.AnimationOptions = [.curveEaseInOut]
    ) {
        self.duration = duration
        self.delay = delay
        self.options = options
    }
}

/// Protocol for animations that can be applied to a view
public protocol Animation {
    /// The animation configuration
    var config: AnimationConfig

    /// Apply the animation to a view
    /// - Parameters:
    ///   - view: The view to animate
    ///   - completion: Called when the animation completes
    func apply(to view: UIView, completion: @escaping (Bool) -> Void)
}

extension Animation {
    /// Apply the animation with no completion handler
    public func apply(to view: UIView) {
        apply(to: view, completion: { _ in })
    }
}
#endif
