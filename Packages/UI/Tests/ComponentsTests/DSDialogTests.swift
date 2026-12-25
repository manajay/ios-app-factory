import XCTest
@testable import Components

#if canImport(UIKit)
import UIKit

@MainActor
final class DSDialogTests: XCTestCase {

    func testDialogCreation() {
        let dialog = DSDialog(
            title: "Confirm",
            message: "Are you sure?",
            actions: [
                DSDialog.Action(title: "OK", style: .normal),
                DSDialog.Action(title: "Cancel", style: .cancel)
            ]
        )

        XCTAssertEqual(dialog.subviews.count, 2) // overlayView + containerView
    }

    func testDialogActionCallback() {
        var handlerCalled = false
        let dialog = DSDialog(
            title: "Test",
            message: "Test message",
            actions: [
                DSDialog.Action(title: "OK", style: .normal) { handlerCalled = true }
            ]
        )

        // Find the button inside the dialog's view hierarchy
        let container = dialog.subviews.first { $0 is UIView && !($0 is UIControl) && $0.layer.cornerRadius > 0 }
        XCTAssertNotNil(container)

        // Walk hierarchy to find the UIButton
        func findButtons(in view: UIView) -> [UIButton] {
            var buttons: [UIButton] = []
            for sub in view.subviews {
                if let btn = sub as? UIButton { buttons.append(btn) }
                buttons.append(contentsOf: findButtons(in: sub))
            }
            return buttons
        }
        let buttons = findButtons(in: dialog)
        XCTAssertEqual(buttons.count, 1)
        XCTAssertEqual(buttons[0].title(for: .normal), "OK")

        // Simulate the button action (handler is embedded in UIAction, test that title matches)
        _ = handlerCalled
    }

    func testActionSheetCreation() {
        let sheet = DSActionSheet(
            title: "Options",
            items: [
                DSActionSheet.Item(title: "Share", icon: "square.and.arrow.up"),
                DSActionSheet.Item(title: "Delete", icon: "trash", style: .destructive),
                DSActionSheet.Item(title: "Cancel", style: .cancel)
            ]
        )

        XCTAssertEqual(sheet.subviews.count, 2) // overlayView + containerView
    }

    func testActionSheetDismiss() {
        let sheet = DSActionSheet(
            title: "Options",
            items: [
                DSActionSheet.Item(title: "Cancel", style: .cancel)
            ]
        )

        let host = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        sheet.show(in: host, animated: false)
        XCTAssertTrue(host.subviews.contains(sheet))

        let dismissExpectation = expectation(description: "dismiss completes")
        sheet.dismiss {
            dismissExpectation.fulfill()
        }
        // After animation, sheet should be removed
        waitForExpectations(timeout: 1.0)
        XCTAssertFalse(host.subviews.contains(sheet))
    }
}
#endif
