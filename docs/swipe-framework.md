# 上下滑框架 (SwipeKit)

## 概述

SwipeKit 提供 TikTok/Reels 风格的垂直分页滑动容器，基于 UICollectionView 实现。

## 快速开始

### 1. 实现 SwipeContentCell

```swift
import SwipeKit

class VideoCell: UIView, SwipeContentCell {
    var contentView: UIView { self }

    func bindData(_ data: SwipeItemData) {
        let url: String = data.value(forKey: "url") ?? ""
        // 配置视频播放器
    }

    func onSwipeIn() {
        // 滑入可视区 → 开始播放
    }

    func onSwipeOut() {
        // 滑出可视区 → 暂停播放
    }

    func prepareForReuse() {
        // 重置状态
    }
}
```

### 2. 配置 SwipePageController

```swift
let config = SwipeConfiguration(
    preloadCount: 2,         // 预加载 2 个页面
    isInfinite: false,       // 不循环
    isRefreshEnabled: true,  // 支持下拉刷新
    isLoadMoreEnabled: true  // 支持上拉加载更多
)

let swipeController = SwipePageController(configuration: config)

// 注册 Cell 类型
swipeController.register(VideoCell.self, forCellType: "video")

// 设置数据源
swipeController.dataSource = self
```

### 3. 提供数据

```swift
extension FeedViewController: SwipePageDataSource {
    func swipeItems(for controller: SwipePageController) -> [SwipeItemData] {
        return items.map { item in
            SwipeItemData(
                id: item.id,
                cellType: "video",
                payload: ["url": item.videoURL.absoluteString]
            )
        }
    }
}
```

### 4. 处理回调

```swift
// 下拉刷新
swipeController.onRefresh = { completion in
    viewModel.refresh()
    completion()
}

// 加载更多
swipeController.onLoadMore = { completion in
    viewModel.loadMore { hasMore in
        completion(hasMore)
    }
}

// 页面切换
swipeController.onActivePageChanged = { index, item in
    print("Active page: \(index)")
}
```

## API 参考

### SwipeContentCell 协议

| 方法 | 说明 |
|------|------|
| `bindData(_:)` | 绑定数据到 Cell |
| `onSwipeIn()` | Cell 成为当前活动页时调用 |
| `onSwipeOut()` | Cell 不再是活动页时调用 |
| `prepareForReuse()` | Cell 被回收前调用 |

### SwipeConfiguration

| 属性 | 类型 | 默认值 | 说明 |
|------|------|--------|------|
| `preloadCount` | Int | 2 | 预加载页面数 |
| `isInfinite` | Bool | false | 无限循环 |
| `isRefreshEnabled` | Bool | true | 下拉刷新 |
| `isLoadMoreEnabled` | Bool | true | 上拉加载 |
| `pageSpacing` | CGFloat | 0 | 页面间距 |

### SwipeItemData

```swift
// 文本内容
SwipeItemData.text(id: "1", cellType: "text", text: "Hello")

// 媒体内容
SwipeItemData.media(id: "2", cellType: "video", url: videoURL)

// 自定义
SwipeItemData(id: "3", cellType: "custom", payload: ["key": value])
```

## 与 Telegram Feed 参考实现的集成

参考 `Apps/Telegram/Features/Feed/`：
- `FeedViewController` - 集成 SwipePageController
- `FeedCell` - 实现 SwipeContentCell
- `FeedViewModel` - 数据管理 + 分页加载
