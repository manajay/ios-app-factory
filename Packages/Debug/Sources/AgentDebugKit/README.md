# AgentDebugKit

iOS App 运行时 MCP 调试工具包，让 Mac 上的 AI Agent 可以直接查看和控制运行中的 iOS App。

## 架构

```
┌─────────────────────────────────────────────────────────────┐
│  iOS App (Debug Build)                                       │
│  ┌───────────────────────────────────────────────────────┐  │
│  │  AgentDebugKit                                         │  │
│  │  • MCPServer (JSON-RPC 2.0)                           │  │
│  │  • HTTPServer (Network.framework, port 50067)         │  │
│  │  • Built-in Tools:                                     │  │
│  │    - app_status (运行状态)                             │  │
│  │    - app_memory (内存使用)                             │  │
│  │    - view_hierarchy (视图层级)                         │  │
│  │    - screenshot (截图)                                 │  │
│  │  • Built-in Resources:                                 │  │
│  │    - app://info (App 信息)                             │  │
│  └───────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────┘
                            ↕ HTTP (127.0.0.1:50067)
┌─────────────────────────────────────────────────────────────┐
│  Mac (Hermes Agent / factory-mcp)                            │
│  ┌───────────────────────────────────────────────────────┐  │
│  │  iOS App Runtime Tools                                 │  │
│  │  • ios_app_ping                                        │  │
│  │  • ios_app_status                                      │  │
│  │  • ios_app_memory                                      │  │
│  │  • ios_app_view_hierarchy                              │  │
│  │  • ios_app_screenshot                                  │  │
│  │  • ios_app_info                                        │  │
│  └───────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────┘
```

## 使用方式

### 1. iOS 端集成

在模板 App 的 `AppDelegate.swift` 或 `SceneDelegate.swift` 中添加：

```swift
import AgentDebugKit

#if DEBUG
func application(_ application: UIApplication, 
                 didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    AgentDebugKit.shared.start()
    return true
}
#endif
```

### 2. Mac 端调用

通过 `factory-mcp` 工具调用：

```bash
# 检查 App 是否可达
ios_app_ping

# 获取 App 运行状态
ios_app_status

# 获取内存使用情况
ios_app_memory

# 获取视图层级
ios_app_view_hierarchy

# 截图
ios_app_screenshot

# 获取 App 信息
ios_app_info
```

### 3. 真机调试

真机需要通过 `iproxy` 转发端口：

```bash
# 安装 libimobiledevice
brew install libimobiledevice

# 转发端口
iproxy 50067 50067

# 然后调用时指定 host
ios_app_ping --host 127.0.0.1 --port 50067
```

## MCP 协议实现

AgentDebugKit 实现了 MCP (Model Context Protocol) 标准：

- **JSON-RPC 2.0** 消息格式
- **initialize** 握手和能力协商
- **tools/list** / **tools/call** 工具调用
- **resources/list** / **resources/read** 资源读取
- 标准错误码 (-32700, -32600, -32601, -32602, -32603)

## 扩展

### 添加自定义 Tool

```swift
class MyCustomTool: MCPToolHandler {
    var definition: MCPTool {
        MCPTool(
            name: "my_tool",
            description: "My custom tool",
            inputSchema: MCPInputSchema(
                properties: [
                    "param": MCPPropertySchema(type: "string", description: "A parameter")
                ],
                required: ["param"]
            )
        )
    }
    
    func execute(arguments: [String: MCPValue]?) -> MCPToolResult {
        // 实现逻辑
        return MCPToolResult(content: [.text("Result")])
    }
}

// 注册
AgentDebugKit.shared.registerTool(MyCustomTool())
```

### 添加自定义 Resource

```swift
class MyCustomResource: MCPResourceHandler {
    var definition: MCPResource {
        MCPResource(
            uri: "app://custom",
            name: "Custom Resource",
            mimeType: "application/json"
        )
    }
    
    var subscribable: Bool { false }
    
    func read() -> MCPResourceContent? {
        return MCPResourceContent(
            uri: definition.uri,
            mimeType: "application/json",
            text: #"{"key": "value"}"#
        )
    }
}

// 注册
AgentDebugKit.shared.registerResource(MyCustomResource())
```

## 安全

- 仅在 `DEBUG` 构建中启用
- 监听 `127.0.0.1`（本地回环），不暴露到网络
- 生产环境自动禁用

## 参考项目

- [Mobile-MCP](https://github.com/FarooqMulla/mobile-mcp) - iOS in-process MCP SDK
- [Treescope](https://github.com/everettjf/treescope) - Runtime view inspector with MCP

## License

MIT
