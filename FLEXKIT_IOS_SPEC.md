# FlexKit iOS Phase 1: FlexRuntime + FlexBridge

## 目标

实现 FlexKit 的 iOS 端核心模块，包括 JS 引擎封装和 5 个核心 Bridge API。

## 交付物

### 1. FlexRuntime（JavaScriptCore 封装）

**文件**：`Packages/FlexKit/Sources/FlexRuntime/`

**核心类**：

```swift
// FlexRuntime.swift
public final class FlexRuntime {
    public static let shared = FlexRuntime()
    
    private let context: JSContext
    
    // 执行 JS 代码
    public func evaluate(script: String) throws -> JSValue
    
    // 注册 Swift 函数供 JS 调用
    public func register(name: String, block: @escaping JSObjCBlock)
    
    // 获取 JS 对象
    public func get(path: String) -> JSValue?
    
    // 设置 JS 对象
    public func set(path: String, value: Any)
}
```

**测试**：
- 可以执行简单 JS 代码（`1 + 1` → `2`）
- 可以调用 Swift 函数（`FlexKit.System.log('hello')`）
- 可以异步执行（`await FlexKit.Network.httpGet(...)`）

### 2. FlexBridge（5 个核心 API）

**文件**：`Packages/FlexKit/Sources/FlexBridge/`

#### 2.1 Database API（GRDB 封装）

```typescript
// TypeScript 接口定义（供 Agent 使用）
interface DatabaseAPI {
  query(sql: string, params?: any[]): Promise<any[]>;
  execute(sql: string, params?: any[]): Promise<void>;
  migrate(schema: { version: number; up: string }): Promise<void>;
}
```

**Swift 实现**：

```swift
// DatabaseBridge.swift
@objc public protocol DatabaseBridge {
    func query(sql: String, params: [Any]?) async throws -> [[String: Any]]
    func execute(sql: String, params: [Any]?) async throws
    func migrate(version: Int, up: String) async throws
}
```

**依赖**：GRDB（已在 ios-app-factory 中使用）

#### 2.2 Network API（Alamofire 封装）

```typescript
interface NetworkAPI {
  httpGet(url: string, options?: RequestOptions): Promise<Response>;
  httpPost(url: string, options?: RequestOptions): Promise<Response>;
}
```

**Swift 实现**：

```swift
@objc public protocol NetworkBridge {
    func httpGet(url: String, options: [String: Any]?) async throws -> [String: Any]
    func httpPost(url: String, body: [String: Any]?, options: [String: Any]?) async throws -> [String: Any]
}
```

**依赖**：Alamofire（已在 ios-app-factory 中使用）

#### 2.3 FileSystem API

```typescript
interface FileSystemAPI {
  readFile(path: string): Promise<string>;
  writeFile(path: string, data: string): Promise<void>;
  listDir(path: string): Promise<string[]>;
}
```

**Swift 实现**：

```swift
@objc public protocol FileSystemBridge {
    func readFile(path: String) async throws -> String
    func writeFile(path: String, data: String) async throws
    func listDir(path: String) async throws -> [String]
}
```

#### 2.4 System API

```typescript
interface SystemAPI {
  log(message: string, level?: 'debug' | 'info' | 'warn' | 'error'): void;
  sleep(ms: number): Promise<void>;
  getDeviceInfo(): DeviceInfo;
}
```

**Swift 实现**：

```swift
@objc public protocol SystemBridge {
    func log(message: String, level: String)
    func sleep(ms: Int) async
    func getDeviceInfo() -> [String: Any]
}
```

#### 2.5 UI API（基础组件）

```typescript
interface UIAPI {
  render(component: ComponentConfig): void;
  showToast(message: string): void;
  showAlert(title: string, message: string): Promise<boolean>;
}
```

**Swift 实现**：

```swift
@objc public protocol UIBridge {
    func render(component: [String: Any])
    func showToast(message: String)
    func showAlert(title: String, message: String) async throws -> Bool
}
```

### 3. 示例 App

**文件**：`Apps/FlexKitDemo/`

**功能**：
- 一个简单的 SwiftUI App
- 集成 FlexKit
- 可以输入 JS 代码并执行
- 显示执行结果

**示例代码**：

```swift
// FlexKitDemoApp.swift
import SwiftUI
import FlexKit

@main
struct FlexKitDemoApp: App {
    init() {
        FlexRuntime.shared.start()
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    @State private var code = "FlexKit.System.log('Hello from JS!')"
    @State private var result = ""
    
    var body: some View {
        VStack {
            TextEditor(text: $code)
                .frame(height: 200)
                .border(.gray)
            
            Button("Execute") {
                do {
                    let value = try FlexRuntime.shared.evaluate(script: code)
                    result = value.toString()
                } catch {
                    result = "Error: \(error.localizedDescription)"
                }
            }
            
            Text(result)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding()
    }
}
```

## 技术约束

1. **JavaScriptCore**：使用 Apple 官方的 JavaScriptCore 框架
2. **GRDB**：数据库使用 GRDB（已在 ios-app-factory 中使用）
3. **Alamofire**：网络使用 Alamofire（已在 ios-app-factory 中使用）
4. **Swift 6**：使用 Swift 6，启用严格并发检查
5. **测试覆盖**：所有公共 API 必须有单元测试

## 验收标准

1. **FlexRuntime 测试通过**：
   - 可以执行 JS 代码
   - 可以调用 Swift 函数
   - 可以异步执行

2. **FlexBridge 测试通过**：
   - Database API：可以执行 SQL 查询
   - Network API：可以发起 HTTP 请求
   - FileSystem API：可以读写文件
   - System API：可以打印日志
   - UI API：可以显示 Toast

3. **示例 App 运行成功**：
   - 可以在模拟器中运行
   - 可以输入 JS 代码并执行
   - 可以看到执行结果

4. **代码质量**：
   - SwiftLint 检查通过
   - 测试覆盖率 > 80%
   - 文档完整（所有公共 API 有注释）

## 工作量估算

| 任务 | 时间 |
|---|---|
| FlexRuntime 实现 | 3 天 |
| FlexBridge 实现（5 个 API） | 5 天 |
| 示例 App 实现 | 2 天 |
| 测试编写 | 3 天 |
| 文档编写 | 2 天 |
| **总计** | **15 天（3 周）** |

## 参考

- 设计文档：`research/flexkit-design.md`
- Alma 项目：https://github.com/yetone/alma
- JavaScriptCore 文档：https://developer.apple.com/documentation/javascriptcore

## 下一步

Phase 1 完成后：
- Phase 2：AgentIDE（Agent Runtime + Workspace）- 4 周
- Phase 3：FlexComponents（挂件、卡片、列表）- 3 周
