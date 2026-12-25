#if canImport(UIKit)
import UIKit

/// Spring-based animation using UIView spring animations
public struct SpringAnimation: Animation {
    public let config: AnimationConfig

    private let dampingRatio: CGFloat
    private let velocity: CGFloat
    private let animations: (UIView) -> Void

    /// Create a spring animation
    /// - Parameters:
    ///   - duration: Animation duration
    ///   - delay: Delay before animation starts
    ///   - dampingRatio: Spring damping (0 = bouncy, 1 = no bounce)
    ///   - velocity: Initial spring velocity
    ///   - animations: Closure that performs the animated property changes
    public init(
        duration: TimeInterval = 0.5,
        delay: TimeInterval = 0,
        dampingRatio: CGFloat = 0.7,
        velocity: CGFloat = 0.5,
        animations: @escaping (UIView) -> Void
    ) {
        self.config = AnimationConfig(duration: duration, delay: delay, options: [])
        self.dampingRatio = dampingRatio
        self.velocity = velocity
        self.animations = animations
    }

    public func apply(to view: UIView, completion: @escaping (Bool) -> Void) {
        UIView.animate(
            withDuration: config.duration,
            delay: config.delay,
            usingSpringWithDamping: dampingRatio,
            initialSpringVelocity: velocity,
            options: config.options
        ) {
            self.animations(view)
        } completion: { finished in
            completion(finished)
        }
    }
}
#endif
