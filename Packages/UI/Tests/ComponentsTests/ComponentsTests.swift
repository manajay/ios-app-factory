import XCTest
@testable import Components

#if canImport(UIKit)
import UIKit

@MainActor
final class ComponentsTests: XCTestCase {

    func testButtonStoresConfigurationAndTitle() {
        let button = DSButton(style: .secondary, size: .large, title: "Continue")

        XCTAssertEqual(button.style, .secondary)
        XCTAssertEqual(button.size, .large)
        XCTAssertEqual(button.title(for: .normal), "Continue")
        XCTAssertEqual(button.layer.cornerRadius, 8)

        button.isEnabled = false
        XCTAssertFalse(button.isEnabled)
        XCTAssertEqual(button.layer.borderWidth, 1)
    }

    func testCardAddsArrangedContent() {
        let card = DSCard()
        let first = UILabel()
        let second = UILabel()

        card.addContent(first)
        card.addContent(second)

        XCTAssertEqual(card.contentStackView.arrangedSubviews.count, 2)
        XCTAssertIdentical(card.contentStackView.arrangedSubviews[0], first)
        XCTAssertIdentical(card.contentStackView.arrangedSubviews[1], second)
    }

    func testLoadingStartsAndStops() {
        let loading = DSLoadingView(message: "Loading")
        XCTAssertTrue(loading.messageLabel.isHidden == false)
        XCTAssertTrue(loading.isHidden)

        loading.startLoading()
        XCTAssertFalse(loading.isHidden)
        XCTAssertTrue(loading.activityIndicator.isAnimating)

        loading.stopLoading()
        XCTAssertTrue(loading.isHidden)
        XCTAssertFalse(loading.activityIndicator.isAnimating)
    }

    func testToastReplacesExistingToastInSameView() {
        let host = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))

        DSToast.show("Saved", in: host, duration: 60)
        XCTAssertEqual(host.subviews.count, 1)
        XCTAssertEqual(host.subviews.first?.accessibilityLabel, "Saved")

        DSToast.show("Updated", in: host, duration: 60)
        XCTAssertEqual(host.subviews.count, 1)
        XCTAssertEqual(host.subviews.first?.accessibilityLabel, "Updated")

        host.subviews.forEach { $0.removeFromSuperview() }
    }
}
#endif
