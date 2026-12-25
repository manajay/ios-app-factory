# 组件开发指南

## 业务组件结构

每个 Feature Module 遵循 **Controller → Page → Component** 三层结构：

```
Features/
└── Chat/
    ├── ChatModule.swift           # FeatureModule 实现
    ├── Models/                    # 数据模型
    │   ├── Message.swift
    │   └── Conversation.swift
    ├── Pages/                     # 页面 + ViewModel
    │   ├── ChatListPage.swift     # Page + ViewModel
    │   └── ChatDetailPage.swift
    ├── Controllers/               # 控制器
    │   ├── ChatListViewController.swift
    │   └── ChatDetailViewController.swift
    └── Components/                # 可复用 UI 组件
        ├── ConversationCell.swift
        └── MessageBubbleCell.swift
```

## 实现步骤

### 1. 定义 Model

```swift
struct Message: Identifiable, Codable {
    let id: String
    let text: String
    let senderId: String
    let timestamp: Date
}
```

### 2. 创建 Service 协议

```swift
protocol ChatService {
    func loadMessages(conversationId: String) async throws -> [Message]
    func sendMessage(conversationId: String, text: String) async throws -> Message
}
```

### 3. 创建 ViewModel

```swift
final class ChatListViewModel {
    private let service: ChatService
    let conversations = Observable<[Conversation]>([])
    let isLoading = Observable<Bool>(false)

    init(service: ChatService) { self.service = service }

    func loadConversations() {
        isLoading.value = true
        Task {
            let result = try await service.loadConversations()
            await MainActor.run {
                conversations.value = result
                isLoading.value = false
            }
        }
    }
}
```

### 4. 创建 Page

```swift
final class ChatListPage: Page {
    let pageIdentifier = "chat.list"
    let viewModel: ChatListViewModel

    init(viewModel: ChatListViewModel) {
        self.viewModel = viewModel
    }

    func onPageAppear() { viewModel.loadConversations() }
}
```

### 5. 创建 Controller

```swift
final class ChatListViewController: UIViewController {
    private let page: ChatListPage
    private let bag = DisposeBag()

    init(page: ChatListPage) {
        self.page = page
        super.init(nibName: nil, bundle: nil)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        // 绑定 ViewModel Observable
        page.viewModel.conversations.observeNext { [weak self] _ in
            self?.tableView.reloadData()
        }.dispose(in: bag)
    }
}
```

### 6. 创建 Component (Cell)

```swift
final class ConversationCell: UITableViewCell {
    func configure(with conversation: Conversation) {
        titleLabel.text = conversation.title
        // ...
    }
}
```

### 7. 实现 FeatureModule

```swift
final class ChatModule: FeatureModule {
    static let identifier = "chat"
    static let dependencies: [String] = []

    func registerServices(in container: Container) {
        container.register(ChatService.self) { _ in ChatServiceImpl() }
    }

    func registerRoutes(in registry: RouteRegistering) {
        registry.registerRoute(pattern: "/chat") { _ in
            ChatListViewController(page: ChatListPage(
                viewModel: ChatListViewModel(service: try! AppContext.shared.service(ChatService.self))
            ))
        }
    }
}
```

## 多语言支持

使用 `LocalizationManager` 进行运行时多语言：

```swift
import Localization

// 在 Component 中使用
titleLabel.text = L("chat.send")           // 简单查找
subtitleLabel.text = Lf("chat.unread", count) // 带参数格式化
```

支持运行时切换：

```swift
try LocalizationManager.shared.switchLanguage(to: "zh-Hans")
// 所有 UI 自动更新
```
