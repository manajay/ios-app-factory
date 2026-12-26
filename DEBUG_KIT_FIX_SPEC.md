# Fix AgentDebugKit Compilation Errors

## 目标

修复 AgentDebugKit 包的所有编译错误，使其能在最新的 iOS SDK 上编译通过。

## 背景

AgentDebugKit 是 ios-app-factory 项目中的调试工具包，提供 MCP 服务器功能，让 Agent 可以：
- 截图
- 查看视图层次
- 查询日志
- 监控网络请求
- 查看性能指标

当前有 22 个编译错误，主要是 API 变更导致的。

## 已知的错误类型

1. **NSStringFromCGRect → NSCoder.string(for:)**
   - 文件：View3DTool.swift, ViewModifyTool.swift
   
2. **NSRectFromString 不存在**
   - 文件：ViewModifyTool.swift
   - 解决：使用 NSCoder.cgRect(from:) 或手动解析

3. **NetworkInspector 不存在**
   - 文件：AgentDebugKit.swift
   - 解决：移除或注释掉相关代码

4. **MCPValue 没有 doubleValue**
   - 文件：ViewModifyTool.swift, NetworkMockTool.swift
   - 解决：检查 MCPValue 的实际 API，使用正确的属性

5. **THREAD_BASIC_INFO_COUNT 不存在**
   - 文件：PerformanceMonitor.swift
   - 解决：使用正确的常量或移除相关代码

## 验收标准

1. `swift build` 在 Packages/Debug 目录下成功
2. 在 SynoKit 项目中集成 AgentDebugKit 后能成功编译
3. 所有 MCP 工具功能保持完整（或合理降级）

## 工作量估算

约 2-3 小时

## 参考

- 错误列表：运行 `xcodebuild build 2>&1 | grep "error:"` 获取完整列表
- MCPValue 定义：查看 Protocol/MCPTypes.swift
