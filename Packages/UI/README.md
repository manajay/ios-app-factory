# AppFactoryUI

可复用的 UI 组件库。提供四个模块：
- **DesignSystem**：颜色、字体、间距、圆角与亮/暗主题管理，支持 iOS 15+ 与 macOS 12+
- **Components**：UIKit 的 Button、Card、Loading、Toast
- **ImageLoader**：基于 Kingfisher 的图片加载与缓存
- **Router**：URL 路由管理与页面导航

DesignSystem 的颜色和主题 API 同时适配 UIKit、AppKit 与 SwiftUI。

## 模块

| 模块 | 能力 |
| --- | --- |
| `DesignSystem` | 颜色、字体、间距、圆角与亮/暗主题管理 |
| `Components` | UIKit 的 Button、Card、Loading、Toast；依赖 `DesignSystem` |
| `ImageLoader` | 图片加载与缓存，基于 Kingfisher；依赖 `DesignSystem` |
| `Router` | URL 路由管理与页面导航 |

## DesignSystem

| Token | 内容 |
| --- | --- |
| `DS.Color` | 背景、品牌、文本、分割线、成功/警告/错误、禁用色；主要颜色自动适配亮/暗外观 |
| `DS.Typography` | largeTitle、title1–3、headline、body、callout、subheadline、footnote、caption1–2 |
| `DS.Spacing` | 4 / 8 / 16 / 24 / 32 / 48 的 4pt 间距阶梯 |
| `DS.Radius` | 4 / 8 / 12 / 16 / 24 与 pill 圆角 |
| `ThemeManager` | system / light / dark 偏好，应用到当前窗口，并可通过 SwiftUI `colorScheme` 使用 |

## 安装

```swift
.package(path: "../Packages/AppFactoryUI")
```

```swift
.target(
    name: "App",
    dependencies: [
        .product(name: "DesignSystem", package: "AppFactoryUI"),
        .product(name: "Components", package: "AppFactoryUI"),
        .product(name: "ImageLoader", package: "AppFactoryUI"),
        .product(name: "Router", package: "AppFactoryUI")
    ]
)
```

## 使用

### 颜色与字体

```swift
label.textColor = DS.Color.textPrimary
label.font = DS.Typography.body
view.backgroundColor = DS.Color.background
view.layer.cornerRadius = DS.Radius.lg
```

SwiftUI：

```swift
Text("Hello")
    .font(Font(DS.Typography.headline))
    .foregroundStyle(Color(DS.Color.textPrimary))
    .padding(DS.Spacing.md)
```

### 主题切换

UIKit / AppKit：

```swift
let theme = ThemeManager.shared
theme.setPreference(.dark)   // 自动应用到当前所有窗口
theme.apply(to: window)      // 或只应用到指定窗口
```

SwiftUI：

```swift
struct RootView: View {
    @StateObject private var theme = ThemeManager()

    var body: some View {
        ContentView()
            .preferredColorScheme(theme.preference.colorScheme)
            .environmentObject(theme)
    }
}
```

## Components

仅适用于 UIKit。

### Button

```swift
let button = DSButton(style: .primary, size: .medium, title: "继续")
button.addTarget(self, action: #selector(continueTapped), for: .touchUpInside)
```

支持 `.primary`、`.secondary`、`.ghost`、`.danger`，以及 `.small`、`.medium`、`.large`。禁用状态和亮/暗外观会自动更新。

### Card

```swift
let card = DSCard()
card.addContent(titleLabel)
card.addContent(detailLabel)
```

默认使用垂直 `UIStackView`、16pt 内边距、8pt 内容间距和 12pt 圆角；可通过初始化参数调整。

### Loading

```swift
let loading = DSLoadingView(message: "加载中…")
loading.startLoading()
// 请求完成后
loading.stopLoading()
```

`stopLoading()` 默认隐藏整个视图，可将 `hidesWhenStopped` 设为 `false` 保留布局。

### Toast

```swift
DSToast.show("已保存", in: view)
DSToast.show("网络错误", in: view, duration: 3.0)
```

Toast 显示在指定视图的安全区底部；同一视图内新 Toast 会替换旧 Toast。

## ImageLoader

基于 Kingfisher 的图片加载模块，提供协议抽象和 `UIImageView` 便捷扩展。仅适用于 UIKit。

### 基本用法

```swift
import ImageLoader

imageView.loadImage(
    url: URL(string: "https://example.com/image.jpg"),
    placeholder: UIImage(named: "placeholder")
)
```

### 自定义加载器

通过 `ImageLoading` 协议，可以注入自定义实现（例如测试用的 Stub）：

```swift
struct CustomLoader: ImageLoading {
    func loadImage(
        url: URL,
        placeholder: UIImage?,
        completion: @escaping (UIImage?, Error?) -> Void
    ) -> ImageLoadToken {
        // 自定义加载逻辑
    }
}

imageView.loadImage(
    url: imageURL,
    placeholder: nil,
    loader: CustomLoader()
)
```

### 缓存管理

```swift
ImageLoaderCache.clearMemory()  // 清空内存缓存
ImageLoaderCache.clearDisk()    // 清空磁盘缓存
```

## Router

基于 URL 的路由管理模块，支持动态参数解析和页面导航。仅适用于 UIKit。

### 定义路由

```swift
import Router

struct UserProfileRoute: Route {
    static let pattern = "/user/:id"

    static func makeViewController(parameters: [String: String]) -> UIViewController {
        let userID = parameters["id"]
        let viewController = UserProfileViewController()
        viewController.userID = userID
        return viewController
    }
}
```

### 注册和使用路由

```swift
import Router

// 创建路由器（通常使用单例或在 App 启动时创建）
let router = DefaultRouter.shared

// 注册路由
router.register(UserProfileRoute.self)

// 导航到指定路径
router.navigate(to: "/user/123")

// 或导航到 URL（支持 query 参数）
let url = URL(string: "myapp://user/123?tab=posts")!
router.navigate(to: url)
```

### 支持的路径模式

- 静态路径：`/settings`、`/about`
- 动态参数：`/user/:id`、`/post/:postId`
- 多参数：`/user/:userId/post/:postId`
- Query 参数：`/user/123?tab=posts`（自动解析到 parameters）

### 导航控制

```swift
// 返回上一级
router.pop(animated: true)

// 返回到根视图
router.popToRoot(animated: true)

// 获取当前路由栈
let currentPath = router.currentRoute
```

## 测试

```sh
swift test --package-path Packages/AppFactoryUI
```
