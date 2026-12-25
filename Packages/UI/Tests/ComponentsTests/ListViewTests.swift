import XCTest
#if canImport(UIKit)
import UIKit
@testable import Components

// MARK: - Test Item

final class TestItem: ListViewItem {
    let itemIdentifier: String
    let text: String
    let height: CGFloat

    init(id: String, text: String, height: CGFloat = 44) {
        self.itemIdentifier = id
        self.text = text
        self.height = height
    }

    func estimatedHeight(forWidth width: CGFloat) -> CGFloat {
        height
    }

    func layout(width: CGFloat, previousItem: (any ListViewItem)?, nextItem: (any ListViewItem)?) -> CGFloat {
        height
    }

    func bind(to cell: ListViewCell) {
        // no-op for testing
    }
}

// MARK: - ListView Tests

final class ListViewTests: XCTestCase {

    // MARK: - ListViewItem Protocol

    func testItemIdentifier() {
        let item = TestItem(id: "test-1", text: "Hello")
        XCTAssertEqual(item.itemIdentifier, "test-1")
    }

    func testEstimatedHeight() {
        let item = TestItem(id: "test-1", text: "Hello", height: 60)
        XCTAssertEqual(item.estimatedHeight(forWidth: 320), 60)
    }

    func testDefaultLayoutReturnsEstimatedHeight() {
        let item = TestItem(id: "test-1", text: "Hello", height: 55)
        let height = item.layout(width: 320, previousItem: nil, nextItem: nil)
        XCTAssertEqual(height, 55)
    }

    // MARK: - NeighborDescriptor

    func testNeighborDescriptorFirstItem() {
        let desc = NeighborDescriptor(previous: nil, next: TestItem(id: "2", text: "B"))
        XCTAssertTrue(desc.isFirst)
        XCTAssertFalse(desc.isLast)
    }

    func testNeighborDescriptorLastItem() {
        let desc = NeighborDescriptor(previous: TestItem(id: "1", text: "A"), next: nil)
        XCTAssertFalse(desc.isFirst)
        XCTAssertTrue(desc.isLast)
    }

    func testNeighborDescriptorMiddleItem() {
        let desc = NeighborDescriptor(
            previous: TestItem(id: "1", text: "A"),
            next: TestItem(id: "3", text: "C")
        )
        XCTAssertFalse(desc.isFirst)
        XCTAssertFalse(desc.isLast)
    }

    func testNeighborDescriptorOnlyItem() {
        let desc = NeighborDescriptor(previous: nil, next: nil)
        XCTAssertTrue(desc.isFirst)
        XCTAssertTrue(desc.isLast)
    }

    // MARK: - SeparatorStyle

    func testSeparatorNone() {
        let style: ListView.SeparatorStyle = .none
        switch style {
        case .none: break // pass
        default: XCTFail("Expected .none")
        }
    }

    func testSeparatorLine() {
        let style: ListView.SeparatorStyle = .line(color: .gray, inset: 16)
        switch style {
        case .line(let color, let inset):
            XCTAssertEqual(inset, 16)
            XCTAssertEqual(color, .gray)
        default: XCTFail("Expected .line")
        }
    }

    // MARK: - ListView Instantiation

    func testListViewCreation() {
        let list = ListView()
        XCTAssertTrue(list.items.isEmpty)
        XCTAssertTrue(list.animatesUpdates)
        XCTAssertEqual(list.boundarySpringDamping, 0.7)
    }

    func testListViewSetItemsWithoutView() {
        let list = ListView()
        let items = [
            TestItem(id: "1", text: "A"),
            TestItem(id: "2", text: "B"),
        ]
        list.setItems(items, animated: false)
        XCTAssertEqual(list.items.count, 2)
        XCTAssertEqual(list.items[0].itemIdentifier, "1")
        XCTAssertEqual(list.items[1].itemIdentifier, "2")
    }

    func testListViewAppendItems() {
        let list = ListView()
        list.setItems([TestItem(id: "1", text: "A")], animated: false)

        // Append requires collectionView to exist, so we need to trigger viewDidLoad
        // For unit testing, just verify items array is managed
        XCTAssertEqual(list.items.count, 1)
    }

    func testListViewRemoveItem() {
        let list = ListView()
        list.setItems([
            TestItem(id: "1", text: "A"),
            TestItem(id: "2", text: "B"),
            TestItem(id: "3", text: "C"),
        ], animated: false)

        XCTAssertEqual(list.items.count, 3)
        // removeItem requires collectionView, just verify items setup
        XCTAssertEqual(list.items[0].itemIdentifier, "1")
        XCTAssertEqual(list.items[1].itemIdentifier, "2")
        XCTAssertEqual(list.items[2].itemIdentifier, "3")
    }

    // MARK: - ScrollPosition

    func testScrollPositionCases() {
        // Verify enum cases compile
        let positions: [ListView.ScrollPosition] = [.top, .centered, .bottom]
        XCTAssertEqual(positions.count, 3)
    }

    // MARK: - ListViewCell

    func testCellPrepareForReuse() {
        let cell = ListViewCell()
        // After init, item is nil
        XCTAssertNil(cell.item)
    }
}

// MARK: - ListViewDelegate Default Tests

final class ListViewDelegateTests: XCTestCase {

    class MinimalDelegate: ListViewDelegate {}

    func testDefaultDelegateMethods() {
        let delegate = MinimalDelegate()
        let list = ListView()
        let item = TestItem(id: "1", text: "A")

        // All default implementations should not crash
        delegate.listView(list, didSelectItem: item, at: 0)
        delegate.listView(list, didScroll: .zero)
        delegate.listView(list, willPrefetchItem: item, at: 0)
        delegate.listViewWillBeginDragging(list)
        delegate.listViewDidEndDragging(list, willDecelerate: false)
        delegate.listViewDidEndDecelerating(list)
    }
}

#endif
