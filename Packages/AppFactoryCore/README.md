# AppFactoryCore

可复用的 Swift Package 基础库，面向 iOS 15+ 与 macOS 12+。每个能力都是独立 SPM target，并提供协议、默认实现和测试替身所需的接口。

## 模块

| 目录 | Swift import / 产品 | 能力 |
| --- | --- | --- |
| `Sources/Networking` | `Networking` | Alamofire 客户端、请求/响应模型、JSON 解码、HTTP 错误、认证/日志/重试拦截器、URLRequest 缓存策略 |
| `Sources/Logging` | `AppFactoryLogging` | 日志协议、四级日志、模块标签、CocoaLumberjack 文件输出、大小/时间/文件数轮转 |
| `Sources/Persistence` | `Persistence` | 异步 SQL 协议、GRDB SQLite 实现、类型化 SQL 值、KeyValueStore 与 UserDefaults |
| `Sources/FileSystem` | `FileSystem` | 沙盒目录、安全路径拼接、文本/Data 读写、目录枚举/创建/删除 |
| `Sources/Keychain` | `Keychain` | String/Data 通用密码存储、覆盖/删除、访问级别、OSStatus 错误透传 |
| `Sources/Analytics` | `Analytics` | 类型化 JSON 事件、内存队列、批次拆分、失败保留与重试 |
| `Sources/DI` | `DI` | 线程安全 Container、依赖嵌套解析、single/transient、实例注册与清理 |

> 日志目录仍按架构要求命名为 `Logging`。由于 CocoaLumberjack 的传递依赖 `swift-log` 已占用包图中的 `Logging` target 名称，SPM 产品和 import 名使用 `AppFactoryLogging`。

## 安装

本地 package：

```swift
.package(path: "../Packages/AppFactoryCore")
```

按需链接模块：

```swift
.target(
    name: "App",
    dependencies: [
        .product(name: "Networking", package: "AppFactoryCore"),
        .product(name: "AppFactoryLogging", package: "AppFactoryCore"),
        .product(name: "Persistence", package: "AppFactoryCore"),
        .product(name: "Keychain", package: "AppFactoryCore"),
        .product(name: "Analytics", package: "AppFactoryCore"),
        .product(name: "DI", package: "AppFactoryCore")
    ]
)
```

## 使用示例

### 网络

```swift
let client = DefaultAPIClient(
    baseURL: URL(string: "https://api.example.com/v1")!,
    interceptors: [
        AuthenticationInterceptor { KeychainTokenStore.current },
        RetryInterceptor(maxAttempts: 3, delay: 0.5)
    ]
)

var request = APIRequest(path: "/users/42")
request.cachePolicy = .reloadIgnoringLocalCacheData
let response = try await client.send(request, decoding: User.self)
print(response.value)
```

`NetworkError.http(statusCode:data:)` 保留非 2xx 状态码和响应体；`decodingFailed` 保留原始解码错误与数据。缓存由 `URLSession`/`URLCache` 执行，可在 Alamofire `Session` 的 `URLSessionConfiguration` 中配置内存和磁盘容量。

### 日志

```swift
let logger = CocoaLumberjackLogger(
    configuration: LoggingConfiguration(
        defaultModule: "App",
        minimumLevel: .info,
        rotation: LogRotationConfiguration(
            maximumFileSize: 2_000_000,
            maximumNumberOfFiles: 7,
            rollingFrequency: 24 * 60 * 60
        )
    )
)

logger.info("启动完成", module: "Launch")
logger.flush()
let files = logger.allLogFiles()
```

### 数据库与偏好设置

```swift
let database = try GRDBDatabase.inMemory()
try await database.execute(
    "INSERT INTO users (name) VALUES (?)",
    arguments: [.text("Ada")]
)
let rows = try await database.fetchAll("SELECT * FROM users")

let defaults = UserDefaultsStore()
defaults.set("Ada", forKey: "username")
```

### 文件与 Keychain

```swift
let files = DefaultFileSystem()
let profileURL = try files.write(
    Data(profileJSON.utf8),
    to: "profiles/current.json",
    in: .applicationSupport
)

let keychain = SystemKeychainStore(service: "com.example.app")
try keychain.setString("token", forKey: "auth-token")
let token = try keychain.string(forKey: "auth-token")
```

文件路径必须是所沙盒目录内的相对路径；绝对路径和 `..` 越界会抛出 `FileSystemError.invalidPath`。

### 埋点

```swift
let tracker = BatchingAnalyticsTracker(batchSize: 50, uploader: uploader)
await tracker.track(
    name: "purchase",
    properties: ["product_id": "sku-1", "price": 19.99, "paid": true]
)
try await tracker.flush()
```

上传成功后对应批次才会出队；失败时批次保留在队首，可再次调用 `flush()`。

### 依赖注入

```swift
let container = Container()
container.register(Networking.self, lifetime: .single) { _ in
    DefaultAPIClient(baseURL: baseURL)
}
container.register(UserRepository.self) { resolver in
    UserRepository(client: try resolver.resolve(Networking.self))
}

let repository = try container.resolve(UserRepository.self)
```

默认生命周期为 `.single`；需要每次创建新实例时使用 `.transient`。容器支持同线程递归解析依赖，不支持循环依赖。

## 测试

```sh
swift test --package-path Packages/AppFactoryCore
```

按模块运行：

```sh
swift test --package-path Packages/AppFactoryCore --filter NetworkingTests
swift test --package-path Packages/AppFactoryCore --filter AppFactoryLoggingTests
```

测试覆盖请求构造/解码/错误、认证/日志/重试/缓存策略、日志落盘与轮转、真实 SQLite CRUD、UserDefaults、文件越界防护、内存与真实 Keychain、埋点批次/失败重试，以及 DI 生命周期。Keychain 的真实系统测试使用临时 service，并在结束后清理。
