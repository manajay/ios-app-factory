#if canImport(UIKit)
import UIKit

/// Transition style for view changes
public enum TransitionStyle {
    case flip(from: UIView.AnimationOptions)
    case curl(from: UIView.AnimationOptions)
    case crossDissolve
    case fade
    case custom(UIView.AnimationOptions)

    var animationOptions: UIView.AnimationOptions {
        switch self {
        case .flip(let options): return options
        case .curl(let options): return options
        case .crossDissolve: return .transitionCrossDissolve
        case .fade: return .transitionCrossDissolve
        case .custom(let options): return options
        }
    }
}

/// View transition animation
public struct Transition: Animation {
    public let config: AnimationConfig

    private let style: TransitionStyle
    private let animations: () -> Void

    /// Create a transition animation
    /// - Parameters:
    ///   - view: The container view for the transition
    ///   - style: The transition style
    ///   - duration: Animation duration
    ///   - animations: Closure that performs the view changes
    public init(
        style: TransitionStyle,
        duration: TimeInterval = 0.3,
        animations: @escaping () -> Void
    ) {
        self.style = style
        self.config = AnimationConfig(duration: duration)
        self.animations = animations
    }

    public func apply(to view: UIView, completion: @escaping (Bool) -> Void) {
        UIView.transition(
            with: view,
            duration: config.duration,
            options: style.animationOptions
        ) {
            self.animations()
        } completion: { finished in
            completion(finished)
        }
    }
}

// MARK: - Convenience Static Methods

extension Transition {
    /// Flip transition from left
    public static func flipLeft(duration: TimeInterval = 0.3, animations: @escaping () -> Void) -> Transition {
        Transition(style: .flip(from: .transitionFlipFromLeft), duration: duration, animations: animations)
    }

    /// Flip transition from right
    public static func flipRight(duration: TimeInterval = 0.3, animations: @escaping () -> Void) -> Transition {
        Transition(style: .flip(from: .transitionFlipFromRight), duration: duration, animations: animations)
    }

    /// Curl up transition
    public static func curlUp(duration: TimeInterval = 0.3, animations: @escaping () -> Void) -> Transition {
        Transition(style: .curl(from: .transitionCurlUp), duration: duration, animations: animations)
    }

    /// Curl down transition
    public static func curlDown(duration: TimeInterval = 0.3, animations: @escaping () -> Void) -> Transition {
        Transition(style: .curl(from: .transitionCurlDown), duration: duration, animations: animations)
    }

    /// Cross dissolve transition
    public static func crossDissolve(duration: TimeInterval = 0.3, animations: @escaping () -> Void) -> Transition {
        Transition(style: .crossDissolve, duration: duration, animations: animations)
    }
}
#endif
