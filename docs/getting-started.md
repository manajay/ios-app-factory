# 快速开始

## 前置条件

- macOS 12+
- Xcode 15+
- Swift 5.9+

### 可选工具

```bash
brew install xcodegen    # Xcode 项目生成
brew install swiftlint   # 代码规范
```

## 一键创建项目

```bash
cd Packages/Templates/Scripts
./create-project.sh
```

交互式问答会引导你完成：
1. 项目名称 / Bundle ID
2. 选择模板 (basic / tabbar / navigation / feed / telegram)
3. 选择基础模块 (Networking, Persistence, DI, ...)
4. 选择 UI 模块 (DesignSystem, Router, SwipeKit, ...)
5. 选择 CI/CD 方案 (GitLab / GitHub Actions / 无)
6. 品牌配置 (主题色)

生成完成后：

```bash
cd <项目名>
open <项目名>.xcodeproj
# ⌘R 运行
```

## 项目结构

生成的项目遵循以下结构：

```
MyApp/
├── Features/          # 业务模块
│   └── Chat/          # 示例：聊天模块
│       ├── Models/
│       ├── Pages/
│       ├── Controllers/
│       └── Components/
├── Services/          # 横切服务
│   ├── Network/
│   └── Storage/
├── Resources/         # 资源文件
├── Bootstrap/         # 启动配置
├── project.yml        # XcodeGen 配置
└── .gitlab-ci.yml     # CI/CD (可选)
```

## 开发流程

### 1. 添加新业务模块

参考 [组件开发指南](component-guide.md)：

```swift
// 1. 创建 FeatureModule
final class NewFeatureModule: FeatureModule {
    static let identifier = "new-feature"
    // ...
}

// 2. 在 AppBootstrap 中注册
try context.registerModule(NewFeatureModule())
```

### 2. 添加插件

参考 [插件开发指南](plugin-guide.md)：

```swift
// 1. 实现 Plugin 协议
final class MyPlugin: Plugin { ... }

// 2. 注册和加载
try pluginManager.register(MyPlugin())
try pluginManager.loadAll()
```

### 3. 添加挂件

```swift
// 1. 实现 Widget 协议
final class MyWidget: Widget { ... }

// 2. 注册
try widgetRegistry.register(MyWidget())
```

## 文档索引

| 文档 | 说明 |
|------|------|
| [架构设计](architecture.md) | 整体架构 + 设计模式 |
| [组件开发](component-guide.md) | Controller → Page → Component |
| [插件开发](plugin-guide.md) | Plugin 协议 + 消息通信 |
| [上下滑框架](swipe-framework.md) | SwipeKit 使用指南 |
| [多语言](localization-guide.md) | 运行时语言切换 |
| [CI/CD](ci-cd-guide.md) | 构建 + 测试 + 分发 |

## 构建命令

```bash
make build       # 编译所有 Package
make test        # 运行测试
make lint        # 代码规范
make generate    # 生成 Xcode 项目
make archive     # 打包
```
