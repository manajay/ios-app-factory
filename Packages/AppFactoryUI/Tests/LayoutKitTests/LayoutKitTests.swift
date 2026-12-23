import XCTest
@testable import LayoutKit

#if canImport(UIKit)
import UIKit

final class LayoutKitTests: XCTestCase {

    // MARK: - LayoutProxy Tests

    func testLayoutSetsTranslatesAutoresizingMaskIntoConstraintsFalse() {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = true

        view.layout { _ in }

        XCTAssertFalse(view.translatesAutoresizingMaskIntoConstraints)
    }

    func testLayoutReturnsSelf() {
        let view = UIView()
        let result: UIView = view.layout { _ in }
        XCTAssertTrue(result === view)
    }

    func testEdgeConstraints() {
        let superview = UIView()
        let subview = UIView()
        superview.addSubview(subview)

        subview.layout {
            $0.edges.equal(to: superview)
        }

        let constraints = superview.constraints
        // edges.equal creates 4 constraints between the views
        XCTAssertTrue(constraints.count >= 4)
    }

    func testEdgeConstraintsWithInsets() {
        let superview = UIView()
        let subview = UIView()
        superview.addSubview(subview)

        let insets = UIEdgeInsets(top: 10, left: 20, bottom: 30, right: 40)
        subview.layout {
            $0.edges.equal(to: superview, insets: insets)
        }

        // Verify constraints were created
        XCTAssertFalse(subview.constraints.isEmpty || superview.constraints.isEmpty)
    }

    func testSizeConstraintWithConstant() {
        let view = UIView()
        let superview = UIView()
        superview.addSubview(view)

        view.layout {
            $0.size.equal(to: CGSize(width: 100, height: 50))
        }

        // Should create width and height constraints
        XCTAssertFalse(view.constraints.isEmpty)
    }

    func testSizeConstraintWithSingleValue() {
        let view = UIView()
        let superview = UIView()
        superview.addSubview(view)

        view.layout {
            $0.size.equal(to: 80)
        }

        XCTAssertFalse(view.constraints.isEmpty)
    }

    func testCenterConstraints() {
        let superview = UIView()
        let subview = UIView()
        superview.addSubview(subview)

        subview.layout {
            $0.center.equal(to: superview)
        }

        XCTAssertFalse(superview.constraints.isEmpty)
    }

    func testDimensionEqual() {
        let view1 = UIView()
        let view2 = UIView()
        let superview = UIView()
        superview.addSubview(view1)
        superview.addSubview(view2)

        view1.layout {
            $0.width.equal(to: LayoutAnchor(item: view2, attribute: .width))
        }

        XCTAssertFalse(superview.constraints.isEmpty)
    }

    func testOffsetConstraint() {
        let superview = UIView()
        let subview = UIView()
        superview.addSubview(subview)

        subview.layout {
            $0.top.equal(to: LayoutAnchor(item: superview, attribute: .top), offset: 16)
        }

        let constraint = superview.constraints.first(where: { $0.constant == 16 })
        XCTAssertNotNil(constraint)
    }

    // MARK: - LayoutAnchor Tests

    func testGreaterThanOrEqual() {
        let view = UIView()
        let superview = UIView()
        superview.addSubview(view)

        view.layout {
            $0.width.greaterThanOrEqual(to: LayoutAnchor(item: view, attribute: .width), offset: 0)
        }

        XCTAssertFalse(view.constraints.isEmpty || superview.constraints.isEmpty)
    }

    func testLessThanOrEqual() {
        let view = UIView()
        let superview = UIView()
        superview.addSubview(view)

        view.layout {
            $0.height.lessThanOrEqual(to: LayoutAnchor(item: view, attribute: .height), offset: 0)
        }

        XCTAssertFalse(view.constraints.isEmpty || superview.constraints.isEmpty)
    }

    func testDimensionConstantConstraint() {
        let view = UIView()

        view.layout {
            $0.width.equal(to: 200)
            $0.height.equal(to: 100)
        }

        let widthConstraints = view.constraints.filter { $0.firstAttribute == .width }
        let heightConstraints = view.constraints.filter { $0.firstAttribute == .height }

        XCTAssertEqual(widthConstraints.count, 1)
        XCTAssertEqual(widthConstraints.first?.constant, 200)
        XCTAssertEqual(heightConstraints.count, 1)
        XCTAssertEqual(heightConstraints.first?.constant, 100)
    }

    // MARK: - LayoutContainer Tests

    func testVerticalContainer() {
        let container = LayoutContainer.vertical(spacing: 8, insets: UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10))
        let v1 = UIView()
        let v2 = UIView()
        let v3 = UIView()

        container.arrange(v1, v2, v3)

        XCTAssertTrue(container.subviews.contains(v1))
        XCTAssertTrue(container.subviews.contains(v2))
        XCTAssertTrue(container.subviews.contains(v3))
        XCTAssertFalse(container.translatesAutoresizingMaskIntoConstraints)
    }

    func testHorizontalContainer() {
        let container = LayoutContainer.horizontal(spacing: 12)
        let v1 = UIView()
        let v2 = UIView()

        container.arrange([v1, v2])

        XCTAssertTrue(container.subviews.contains(v1))
        XCTAssertTrue(container.subviews.contains(v2))
    }

    func testContainerAddReturnsView() {
        let container = LayoutContainer.vertical()
        let view = UIView()
        let returned = container.add(view)

        XCTAssertTrue(returned === view)
        XCTAssertTrue(container.subviews.contains(view))
    }

    func testFactoryMethods() {
        let vertical = LayoutContainer.vertical(spacing: 4)
        let horizontal = LayoutContainer.horizontal(spacing: 4, insets: UIEdgeInsets(top: 1, left: 2, bottom: 3, right: 4))

        XCTAssertFalse(vertical.translatesAutoresizingMaskIntoConstraints)
        XCTAssertFalse(horizontal.translatesAutoresizingMaskIntoConstraints)
    }

    func testArrangeEmptyViews() {
        let container = LayoutContainer.vertical()
        container.arrange([])
        XCTAssertTrue(container.subviews.isEmpty)
    }
}
#endif
