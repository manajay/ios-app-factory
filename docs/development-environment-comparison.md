# 开发环境选择：模拟器 vs 真机

## 核心结论

**开发调试优先使用模拟器**，最终验收使用真机。

## 对比矩阵

| 维度 | 模拟器 | 真机（Carryseed/实体） |
|---|---|---|
| **AgentDebugKit 访问** | `127.0.0.1:50067` 直接访问 | 需要 `iproxy 50067:50067` 端口转发 |
| **截图方式** | `xcrun simctl io booted screenshot` 直接保存本地文件 | MCP `screenshot` 工具返回 base64 |
| **Token 消耗** | ✅ **低**（截图保存本地，Agent 读文件路径） | ❌ **高**（base64 传输，1MB 截图 ≈ 1300 token） |
| **视图调试** | ✅ MCP 工具 + `simctl` 命令行 | ✅ MCP 工具 |
| **App 安装** | ✅ `simctl install` 秒级 | ⚠️ 需要 Xcode 或 TestFlight |
| **启动速度** | ✅ 3-5 秒 | ⚠️ 10-30 秒 |
| **NAS 连接** | ✅ 有配置文件，自动连接 | ✅ 有配置文件，自动连接 |

## Token 消耗对比（关键）

### 模拟器截图流程
```bash
# Agent 执行
xcrun simctl io booted screenshot /tmp/screenshot.png
# 结果：文件保存到本地，Agent 读取路径
# Token 消耗：~50 token（命令 + 路径）
```

### 真机截图流程
```bash
# Agent 调用 MCP 工具
screenshot(format: "png")
# 结果：返回 base64 字符串（1MB 图片 ≈ 1.3M 字符）
# Token 消耗：~1300 token（base64 数据）
```

**差异**：真机截图消耗 **26 倍** Token

## 功能对比

### 模拟器独有
- `xcrun simctl` 命令行工具（截图、录屏、安装、启动、日志）
- 可以直接用 `open` 命令打开截图
- 可以批量操作多个模拟器实例

### 真机独有
- 真实硬件性能
- 真实网络环境（但模拟器也能连 NAS）
- 真实传感器（但调试用不到）

## 推荐策略

### 开发调试阶段：模拟器
- ✅ 省 Token（截图直接保存本地）
- ✅ 功能更全（多了 `simctl` 命令行）
- ✅ 配置简单（无需端口转发）
- ✅ 启动快（3-5 秒）
- ✅ NAS 连接正常（有配置文件）

### 最终验收阶段：真机
- 性能调优
- HDR/视频效果验证
- 真实环境验收

## Agent 操作最佳实践

### 模拟器工作流
```bash
# 1. 启动模拟器
xcrun simctl boot "iPhone 16 Pro"

# 2. 安装 App
xcrun simctl install booted ~/Library/Developer/Xcode/DerivedData/.../SynoKit.app

# 3. 启动 App
xcrun simctl launch booted com.todayios.synokit

# 4. 截图验证（省 Token）
xcrun simctl io booted screenshot /tmp/verify.png

# 5. Agent 读取截图路径
# Token 消耗：~50
```

### 真机工作流
```bash
# 1. 端口转发（需要 iproxy）
iproxy 50067 50067

# 2. 截图（高 Token 消耗）
# 通过 MCP 工具 screenshot()
# Token 消耗：~1300
```

## 配置文件

NAS 连接配置在 `.env.debug` 中，模拟器和真机都能自动加载，无需额外配置。

## 总结

**默认选择模拟器**，除非：
1. 需要验证真实硬件性能
2. 需要验证 HDR/视频效果
3. 需要真实传感器数据
4. 最终验收测试
