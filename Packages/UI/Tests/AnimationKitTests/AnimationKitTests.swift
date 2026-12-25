import XCTest
@testable import AnimationKit

#if canImport(UIKit)
import UIKit

final class AnimationKitTests: XCTestCase {

    // MARK: - AnimationConfig Tests

    func testAnimationConfigDefaults() {
        let config = AnimationConfig()
        XCTAssertEqual(config.duration, 0.3)
        XCTAssertEqual(config.delay, 0)
    }

    func testAnimationConfigCustomValues() {
        let config = AnimationConfig(duration: 1.0, delay: 0.5, options: [.curveLinear])
        XCTAssertEqual(config.duration, 1.0)
        XCTAssertEqual(config.delay, 0.5)
    }

    // MARK: - SpringAnimation Tests

    func testSpringAnimationCreation() {
        let animation = SpringAnimation(duration: 0.5, dampingRatio: 0.7, velocity: 0.5) { view in
            view.alpha = 1.0
        }
        XCTAssertEqual(animation.config.duration, 0.5)
    }

    func testSpringAnimationDefaults() {
        let animation = SpringAnimation { _ in }
        XCTAssertEqual(animation.config.duration, 0.5)
        XCTAssertEqual(animation.config.delay, 0)
    }

    // MARK: - KeyframeAnimation Tests

    func testKeyframeAnimationCreation() {
        let animation = KeyframeAnimation(duration: 1.0) { _ in
            UIView.addKeyframe(withRelativeStartTime: 0, relativeDuration: 0.5) {
                // keyframe
            }
        }
        XCTAssertEqual(animation.config.duration, 1.0)
    }

    func testShakePreset() {
        let animation = KeyframeAnimation.shake(distance: 15, repetitions: 2)
        XCTAssertEqual(animation.config.duration, 0.5)
    }

    func testPulsePreset() {
        let animation = KeyframeAnimation.pulse(scale: 1.3)
        XCTAssertEqual(animation.config.duration, 0.4)
    }

    // MARK: - TransitionStyle Tests

    func testTransitionStyleFlipOptions() {
        let style = TransitionStyle.flip(from: .transitionFlipFromLeft)
        XCTAssertTrue(style.animationOptions.contains(.transitionFlipFromLeft))
    }

    func testTransitionStyleCrossDissolveOptions() {
        let style = TransitionStyle.crossDissolve
        XCTAssertTrue(style.animationOptions.contains(.transitionCrossDissolve))
    }

    func testTransitionStyleCurlOptions() {
        let style = TransitionStyle.curl(from: .transitionCurlUp)
        XCTAssertTrue(style.animationOptions.contains(.transitionCurlUp))
    }

    func testTransitionStyleCustomOptions() {
        let style = TransitionStyle.custom([.curveEaseIn, .allowUserInteraction])
        XCTAssertTrue(style.animationOptions.contains(.curveEaseIn))
        XCTAssertTrue(style.animationOptions.contains(.allowUserInteraction))
    }

    // MARK: - Transition Tests

    func testTransitionCreation() {
        let transition = Transition(
            style: .crossDissolve,
            duration: 0.5,
            animations: { }
        )
        XCTAssertEqual(transition.config.duration, 0.5)
    }

    func testTransitionFlipLeft() {
        let transition = Transition.flipLeft { }
        XCTAssertTrue(transition.config.duration == 0.3)
    }

    func testTransitionFlipRight() {
        let transition = Transition.flipRight(duration: 0.5) { }
        XCTAssertEqual(transition.config.duration, 0.5)
    }

    func testTransitionCurlUp() {
        let transition = Transition.curlUp { }
        XCTAssertEqual(transition.config.duration, 0.3)
    }

    func testTransitionCurlDown() {
        let transition = Transition.curlDown { }
        XCTAssertEqual(transition.config.duration, 0.3)
    }

    func testTransitionCrossDissolve() {
        let transition = Transition.crossDissolve(duration: 0.2) { }
        XCTAssertEqual(transition.config.duration, 0.2)
    }
}
#endif
