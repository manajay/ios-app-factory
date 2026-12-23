#if canImport(UIKit)
import UIKit

/// A single keyframe within a keyframe animation
public struct Keyframe<T> {
    public let relativeStartTime: Double
    public let duration: Double
    public let value: T
    public let options: UIViewKeyframeAnimationOptions

    public init(
        relativeStartTime: Double,
        duration: Double,
        value: T,
        options: UIViewKeyframeAnimationOptions = []
    ) {
        self.relativeStartTime = relativeStartTime
        self.duration = duration
        self.value = value
        self.options = options
    }
}

/// Keyframe-based animation using UIViewKeyframeAnimation
public struct KeyframeAnimation: Animation {
    public let config: AnimationConfig

    private let keyframes: (UIView) -> Void

    /// Create a keyframe animation
    /// - Parameters:
    ///   - duration: Total animation duration
    ///   - delay: Delay before animation starts
    ///   - options: Animation options
    ///   - keyframes: Closure that adds keyframes to the animation
    public init(
        duration: TimeInterval = 1.0,
        delay: TimeInterval = 0,
        options: UIView.AnimationOptions = [],
        keyframes: @escaping (UIView) -> Void
    ) {
        self.config = AnimationConfig(duration: duration, delay: delay, options: options)
        self.keyframes = keyframes
    }

    public func apply(to view: UIView, completion: @escaping (Bool) -> Void) {
        UIView.animateKeyframes(
            withDuration: config.duration,
            delay: config.delay,
            options: UIView.KeyframeAnimationOptions(rawValue: config.options.rawValue)
        ) {
            self.keyframes(view)
        } completion: { finished in
            completion(finished)
        }
    }
}

// MARK: - Preset Keyframe Animations

extension KeyframeAnimation {
    /// Create a shake animation (horizontal oscillation)
    public static func shake(distance: CGFloat = 10, repetitions: Int = 3) -> KeyframeAnimation {
        let segmentDuration = 1.0 / Double(repetitions * 2)
        return KeyframeAnimation(duration: 0.5) { view in
            for i in 0..<(repetitions * 2) {
                let offset: CGFloat = i % 2 == 0 ? distance : -distance
                UIView.addKeyframe(
                    withRelativeStartTime: Double(i) * segmentDuration,
                    relativeDuration: segmentDuration
                ) {
                    view.transform = CGAffineTransform(translationX: offset, y: 0)
                }
            }
            UIView.addKeyframe(
                withRelativeStartTime: 1.0 - segmentDuration,
                relativeDuration: segmentDuration
            ) {
                view.transform = .identity
            }
        }
    }

    /// Create a pulse animation (scale up then down)
    public static func pulse(scale: CGFloat = 1.2) -> KeyframeAnimation {
        return KeyframeAnimation(duration: 0.4) { view in
            UIView.addKeyframe(
                withRelativeStartTime: 0,
                relativeDuration: 0.5
            ) {
                view.transform = CGAffineTransform(scaleX: scale, y: scale)
            }
            UIView.addKeyframe(
                withRelativeStartTime: 0.5,
                relativeDuration: 0.5
            ) {
                view.transform = .identity
            }
        }
    }
}
#endif
