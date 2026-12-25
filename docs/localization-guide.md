# 多语言配置指南

## 概述

LocalizationKit 提供运行时语言切换能力，无需重启 App 即可切换语言。

## 快速开始

### 1. 初始化

```swift
import Localization

// 在 AppBootstrap 中
let localization = LocalizationManager.shared
localization.setup(supportedLanguages: ["en", "zh-Hans", "ja", "ko"])
```

### 2. 使用本地化字符串

```swift
import Localization

// 简单查找
titleLabel.text = L("chat.send")

// 带参数
subtitleLabel.text = Lf("chat.unread_count", count)

// 指定表名
label.text = L("settings.title", table: "Settings")
```

### 3. 运行时切换语言

```swift
// 切换到中文
try LocalizationManager.shared.switchLanguage(to: "zh-Hans")

// 监听语言变更
LocalizationManager.shared.languageChanged.subscribe { newLang in
    print("Language changed to: \(newLang)")
}.dispose(in: bag)
```

## Localizable 组件

UIKit 组件可以自动响应语言变更：

```swift
import Localization

// LocalizableLabel - 自动更新文本
let label = LocalizableLabel()
label.setLocalizedText("chat.send")

// LocalizableButton - 自动更新标题
let button = LocalizableButton()
button.setLocalizedTitle("common.confirm")

// LocalizableTextField - 自动更新 placeholder
let textField = LocalizableTextField()
textField.setLocalizedPlaceholder("search.placeholder")
```

## String Catalog

使用 Xcode 的 `.xcstrings` 格式管理翻译：

```
Resources/
└── Localizable.xcstrings
    ├── "chat.send" → "Send" / "发送" / "送信"
    ├── "chat.input.placeholder" → "Type a message..." / "输入消息..."
    └── ...
```

## RTL 支持

```swift
let isRTL = LocalizationManager.shared.isRTL(for: "ar") // true
// 自动处理布局方向
```
