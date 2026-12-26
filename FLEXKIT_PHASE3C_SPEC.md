# FlexKit Phase 3C: Hot Reload + Agent End-to-End Integration

## 目标

实现 FlexKit 的热重载能力和 Agent 端到端集成，让 Agent 可以在 App 内开发功能并实时看到效果。

## 背景

Phase 3A 已完成编译器（JSX → JSON IR / JS Bundle）
Phase 3B 已完成运行时（JSON IR 解释器 + Preact renderer + Signals）

本阶段实现：
1. **热重载**：代码修改后实时更新 UI
2. **Agent 集成**：Agent 生成代码 → 编译 → 渲染 → 用户反馈

## 交付物

### 1. Hot Reload Engine（`Packages/FlexKit/Sources/HotReload/`）

Swift 实现的热重载引擎，监听文件变化并触发 UI 更新。

**核心类**：

```swift
// HotReloadEngine.swift
public final class HotReloadEngine {
    // 监听文件变化
    public func watch(path: String, onChange: @escaping () -> Void)
    
    // 重新编译并渲染
    public func reload(componentPath: String) async throws
    
    // 增量更新（只更新变化的部分）
    public func incrementalUpdate(diff: IRDiff) async throws
}

// IRDiff.swift
public struct IRDiff {
    public let added: [NodeDescriptor]
    public let removed: [String] // node IDs
    public let updated: [String: NodeDescriptor] // node ID → new descriptor
}
```

**工作原理**：

```
1. 监听 JSX 文件变化
2. 调用 Compiler 重新编译
3. 比较新旧 JSON IR，生成 diff
4. 只更新变化的部分（增量更新）
```

### 2. Agent Integration（`Packages/FlexKit/Sources/AgentIntegration/`）

连接 AgentRuntime 和 FlexKit 运行时，实现端到端工作流。

**核心类**：

```swift
// AgentWorkflow.swift
public final class AgentWorkflow {
    // 完整的 Agent 开发工作流
    public func develop(requirement: String) async throws -> DevelopResult
    
    // 步骤 1：理解需求
    public func understandRequirement(_ input: String) async throws -> Requirement
    
    // 步骤 2：生成代码
    public func generateCode(requirement: Requirement) async throws -> GeneratedCode
    
    // 步骤 3：编译代码
    public func compileCode(code: GeneratedCode) async throws -> CompileResult
    
    // 步骤 4：渲染预览
    public func renderPreview(result: CompileResult) async throws -> PreviewResult
    
    // 步骤 5：用户反馈
    public func waitForFeedback() async -> UserFeedback
}

// DevelopResult.swift
public struct DevelopResult {
    public let requirement: Requirement
    public let code: GeneratedCode
    public let compileResult: CompileResult
    public let previewResult: PreviewResult
    public let feedback: UserFeedback
}
```

**工作流**：

```
用户输入需求
  ↓
AgentRuntime.understandRequirement() → Requirement
  ↓
AgentRuntime.generateCode() → GeneratedCode (JSX)
  ↓
FlexKitCompiler.compile() → CompileResult (JSON IR / JS Bundle)
  ↓
FlexRenderer.render() → PreviewResult (SwiftUI View)
  ↓
用户看到预览
  ↓
用户反馈（满意 / 修改）
  ↓
如果修改 → 回到 generateCode()
如果满意 → 保存到 CodeWorkspace
```

### 3. AgentIDE UI 更新（`Apps/FlexKitDemo/Sources/AgentIDEView.swift`）

更新 AgentIDE UI，集成完整的工作流。

**功能**：
- 输入需求
- 显示 Agent 工作进度（5 个步骤）
- 实时预览（热重载）
- 反馈按钮（满意 / 修改）
- 保存到工作区

### 4. 端到端测试（`Tests/AgentIntegrationTests/`）

测试完整的 Agent 开发工作流。

**测试用例**：
- Agent 可以理解需求
- Agent 可以生成代码
- 代码可以编译为 JSON IR
- JSON IR 可以渲染为 SwiftUI View
- 热重载可以更新 UI
- 完整工作流可以运行

## 技术约束

1. **文件监听**：使用 DispatchSource.makeFileSystemObjectSource
2. **增量更新**：比较 JSON IR 的 diff
3. **Agent 调用**：复用 Phase 2 的 AgentRuntime
4. **测试覆盖**：所有模块必须有单元测试，覆盖率 > 80%

## 验收标准

1. **Hot Reload Engine 测试通过**：
   - 可以监听文件变化
   - 可以重新编译
   - 可以增量更新

2. **Agent Integration 测试通过**：
   - 可以执行完整工作流
   - 可以生成代码并编译
   - 可以渲染预览

3. **AgentIDE UI 运行成功**：
   - 可以输入需求
   - 可以看到 Agent 工作进度
   - 可以看到实时预览
   - 可以提供反馈

4. **端到端测试通过**：
   - 完整工作流可以运行
   - 热重载可以更新 UI

## 工作量估算

| 任务 | 时间 |
|---|---|
| Hot Reload Engine | 4 天 |
| Agent Integration | 4 天 |
| AgentIDE UI 更新 | 3 天 |
| 端到端测试 | 3 天 |
| 文档编写 | 1 天 |
| **总计** | **15 天（2 周）** |

## 参考

- 调研报告：`research/flexkit-dsl-research.md`
- 设计文档：`research/flexkit-design.md`
- Phase 3A 代码：`Packages/flexkit-compiler/`
- Phase 3B 代码：`Packages/FlexKit/Sources/FlexRenderer/`

## 下一步

Phase 3C 完成后，FlexKit Phase 3 全部完成：
- ✅ 3A: Compiler + JSON IR
- ✅ 3B: JSON Interpreter + Native Renderer + Preact Renderer
- ✅ 3C: Hot Reload + Agent Integration

然后可以：
- 集成到 SynoKit 验证
- 扩展到 Android 和鸿蒙
- 实现 Relay 模式（云端 Agent）
