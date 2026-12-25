import UIKit
import SwipeKit

/// Main feed view controller using SwipeKit
class FeedViewController: SwipePageController {

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "PROJECT_NAME"

        // Register cell type
        register(FeedCell.self, forCellType: "feed")

        // Setup data source
        dataSource = self

        // Setup refresh
        onRefresh = { [weak self] completion in
            self?.reloadData()
            completion()
        }

        // Load initial data
        loadDemoData()
    }

    private func loadDemoData() {
        var items: [SwipeItemData] = []
        for i in 1...10 {
            items.append(SwipeItemData.text(
                id: "item_\(i)",
                cellType: "feed",
                text: "Feed Item #\(i)\nSwipe up/down to navigate"
            ))
        }
        setItems(items)
    }
}

extension FeedViewController: SwipePageDataSource {
    func swipeItems(for controller: SwipePageController) -> [SwipeItemData] {
        return []
    }
}
