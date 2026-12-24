# 视频播放器模块需求文档

## 1. 背景

SynoKit 项目遇到视频过曝/色彩失真问题，根因分析：
- HDR 视频（Dolby Vision / HDR10 / HLG）在 SDR 屏幕上播放时，色彩空间映射错误
- Rec.2020 色域直接显示在 Rec.709 屏幕上，导致色彩发灰/过曝
- Dolby Vision Profile 5 没有 HDR10 兼容层，不支持的播放器会显示异常
- 4K H265 硬解失败回退软解导致卡顿

## 2. 目标

为 iOS App Factory 设计一个视频播放器模块，具备：
- 多后端支持（AVPlayer / ijkplayer）
- 正确的 HDR 色彩处理
- 4K 视频流畅播放
- 边缓存边播放
- 跨页面进度共享
- 断点续播

## 3. 功能需求

### 3.1 基础播放控制
- [ ] 播放 / 暂停 / 停止
- [ ] Seek（进度跳转）
- [ ] 倍速播放（0.5x - 2.0x）
- [ ] 音量控制
- [ ] 全屏 / 画中画（PiP）

### 3.2 高级功能
- [ ] 4K 视频支持（硬解优先）
- [ ] HDR 视频支持（HDR10 / HLG / Dolby Vision）
- [ ] 边缓存边播放（HLS / DASH / 本地文件）
- [ ] 断点续播（自动保存/恢复播放进度）
- [ ] 跨页面进度共享（全局播放状态）
- [ ] 字幕加载（SRT / ASS / VTT）
- [ ] 多音轨切换
- [ ] 多清晰度切换

### 3.3 色彩管理
- [ ] HDR→SDR 色调映射（Tonemapping）
- [ ] 色彩空间正确转换（Rec.2020 → Rec.709）
- [ ] Dolby Vision Profile 5/7/8 兼容处理
- [ ] 黑位/白位校准

### 3.4 缓存策略
- [ ] 边播边缓存到本地
- [ ] 缓存大小限制（可配置）
- [ ] 缓存清理策略（LRU）
- [ ] 离线播放支持

## 4. 技术方案

### 4.1 架构设计

```
┌─────────────────────────────────────────┐
│         VideoPlayerView (UI)            │  ← 统一 UI 层
├─────────────────────────────────────────┤
│      VideoPlayerController              │  ← 控制层（协议抽象）
├─────────────────────────────────────────┤
│  AVPlayerBackend  │  IJKPlayerBackend   │  ← 后端实现
├─────────────────────────────────────────┤
│      VideoCacheManager                  │  ← 缓存管理
│      PlaybackProgressStore             │  ← 进度存储
│      ColorSpaceManager                 │  ← 色彩管理
└─────────────────────────────────────────┘
```

### 4.2 后端对比

| 特性 | AVPlayer | ijkplayer |
|------|----------|-----------|
| HDR 支持 | ✅ 原生 EDR | ⚠️ 需手动处理 |
| 4K 硬解 | ✅ VideoToolbox | ✅ VideoToolbox |
| 格式支持 | ⚠️ 系统支持 | ✅ FFmpeg 全格式 |
| 定制性 | ⚠️ 有限 | ✅ 高度可定制 |
| 色彩控制 | ⚠️ 系统托管 | ✅ 手动控制 |
| 维护状态 | ✅ Apple 维护 | ⚠️ 社区维护（B站 fork 活跃） |

**推荐策略**：
- 默认使用 AVPlayer（系统兼容性好，HDR 自动处理）
- 遇到格式不支持或色彩问题时，回退到 ijkplayer
- 提供后端切换 API

### 4.3 色彩管理方案

```swift
// 色彩空间检测与转换
protocol ColorSpaceManager {
    func detectColorSpace(from asset: AVAsset) -> ColorSpace
    func applyTonemappingIfNeeded(source: ColorSpace, target: DisplayCapability)
}

// HDR 处理策略
enum HDRStrategy {
    case passthrough      // HDR 屏：直通输出
    case tonemap          // SDR 屏：色调映射
    case convert          // 强制转换到 Rec.709
}
```

### 4.4 缓存架构

```swift
// 边播边缓存
class VideoCacheManager {
    // HLS/DASH：缓存 ts/m4s 分片
    // 本地文件：流式拷贝到缓存目录
    func cache(url: URL, progress: (Double) -> Void) async throws
    
    // LRU 清理策略
    func evictIfNeeded(maxSize: Int64) async
}
```

### 4.5 进度共享

```swift
// 全局播放状态
actor PlaybackProgressStore {
    // 内存缓存 + 持久化
    private var cache: [String: PlaybackState] = [:]
    private let storage: PersistentStorage
    
    func save(videoId: String, progress: Double, duration: Double) async
    func load(videoId: String) async -> PlaybackState?
}
```

## 5. 模块结构

```
Packages/AppFactoryMedia/
├── Sources/
│   ├── VideoPlayer/
│   │   ├── VideoPlayerView.swift          # UI 组件
│   │   ├── VideoPlayerController.swift    # 控制器协议
│   │   └── VideoPlayerConfig.swift        # 配置
│   ├── Backend/
│   │   ├── VideoPlayerBackend.swift       # 后端协议
│   │   ├── AVPlayerBackend.swift          # AVPlayer 实现
│   │   └── IJKPlayerBackend.swift         # ijkplayer 实现
│   ├── Cache/
│   │   ├── VideoCacheManager.swift        # 缓存管理
│   │   └── CachePolicy.swift              # 缓存策略
│   ├── Progress/
│   │   ├── PlaybackProgressStore.swift    # 进度存储
│   │   └── PlaybackState.swift            # 状态模型
│   └── Color/
│       ├── ColorSpaceManager.swift        # 色彩管理
│       └── TonemappingProcessor.swift     # 色调映射
└── Tests/
    └── VideoPlayerTests/
```

## 6. 依赖

- **AVFoundation**：系统原生播放
- **ijkplayer**（可选）：B 站开源播放器（需集成）
- **AppFactoryCore/Persistence**：进度持久化
- **AppFactoryCore/DI**：依赖注入

## 7. 实现优先级

### Phase 1: 基础播放（MVP）
- [ ] VideoPlayerView + AVPlayerBackend
- [ ] 播放/暂停/seek
- [ ] 基础进度保存

### Phase 2: 高级功能
- [ ] 边缓存边播放
- [ ] 跨页面进度共享
- [ ] 断点续播
- [ ] 4K 硬解优化

### Phase 3: 色彩管理
- [ ] HDR 检测与处理
- [ ] 色调映射
- [ ] ijkplayer 后端集成

### Phase 4: 增强功能
- [ ] 字幕支持
- [ ] 多音轨/清晰度切换
- [ ] 画中画

## 8. 验收标准

- [ ] 4K H265 视频流畅播放（≥30fps）
- [ ] HDR 视频在 SDR 屏幕上色彩正确（无过曝/发灰）
- [ ] 边缓存边播放，缓存命中率 > 80%
- [ ] 跨页面进度同步延迟 < 500ms
- [ ] 断点续播准确率 100%（误差 < 1s）

## 9. 模拟器兼容方案

### 9.1 问题根因

ijkplayer 在 Apple Silicon Mac 的模拟器上无法集成，原因：

1. **架构冲突**：Apple Silicon 模拟器是 arm64，真机也是 arm64，但平台不同
   - Mach-O fat binary 只按架构区分，不按平台区分
   - `lipo -create` 合并时报错：`have the same architectures (arm64) and can't be in the same fat output file`

2. **编译脚本不支持**：ijkplayer 官方 `compile-ffmpeg.sh` 不编译 arm64-simulator

3. **传统方案失效**：
   - 旧方案：`EXCLUDED_ARCHS[sdk=iphonesimulator] = arm64` → 强制模拟器走 x86_64（Rosetta）
   - 问题：性能差，且新 Xcode 逐步废弃 x86_64 模拟器支持

### 9.2 解决方案

**方案 A：XCFramework 替代 fat framework（推荐）**

XCFramework 可以区分 `ios-arm64`（真机）和 `ios-arm64-simulator`（模拟器），是 Apple 推荐的现代分发格式。

```
IJKMediaFramework.xcframework/
├── ios-arm64/                    # 真机
│   └── IJKMediaFramework.framework
├── ios-arm64_x86_64-simulator/   # 模拟器（Apple Silicon + Intel）
│   └── IJKMediaFramework.framework
```

**实施步骤**：
1. 修改 ijkplayer 编译脚本，新增 arm64-simulator 架构
2. 分别编译真机和模拟器 framework
3. 使用 `xcodebuild -create-xcframework` 打包

**方案 B：使用已支持 XCFramework 的 fork**

- [leo8103lee/ijkplayer](https://github.com/leo8103lee/ijkplayer)：FFmpeg 7.1.2 + XCFramework + ARM64 Mac
- 优点：开箱即用，无需自行编译
- 缺点：社区 fork，维护风险

**方案 C：模拟器自动回退 AVPlayer（架构层面解决）**

通过协议抽象，在模拟器环境自动切换到 AVPlayer 后端：

```swift
enum PlayerEnvironment {
    case simulator
    case device
}

protocol VideoPlayerBackendFactory {
    func createBackend() -> VideoPlayerBackend
}

class SmartBackendFactory: VideoPlayerBackendFactory {
    func createBackend() -> VideoPlayerBackend {
        #if targetEnvironment(simulator)
        return AVPlayerBackend()  // 模拟器：AVPlayer
        #else
        return IJKPlayerBackend() // 真机：ijkplayer
        #endif
    }
}
```

**优点**：
- 无需解决 ijkplayer 编译问题
- 模拟器开发体验不受影响
- 真机仍然使用 ijkplayer 的全格式能力

**缺点**：
- 模拟器无法测试 ijkplayer 特有功能

### 9.3 最终方案：B + C 组合

**采用方案 B + C 组合**：

1. **ijkplayer 选型**：使用 [leo8103lee/ijkplayer](https://github.com/leo8103lee/ijkplayer) fork
   - FFmpeg 7.1.2（最新解码性能）
   - XCFramework 格式（原生支持 arm64-simulator）
   - ARM64 Mac 完美支持

2. **模拟器策略**：自动回退 AVPlayer
   - 协议抽象层感知运行环境
   - 模拟器 → AVPlayer（零编译问题）
   - 真机 → ijkplayer（全格式能力）

```swift
class SmartBackendFactory: VideoPlayerBackendFactory {
    func createBackend() -> VideoPlayerBackend {
        #if targetEnvironment(simulator)
        return AVPlayerBackend()  // 模拟器
        #else
        return IJKPlayerBackend() // 真机
        #endif
    }
}
```

**优势**：
- 开发体验流畅（模拟器秒编译）
- 真机能力完整（ijkplayer 全格式）
- 架构优雅（协议抽象，环境感知）

### 9.4 验收标准

- [ ] 模拟器（Apple Silicon）可正常编译运行
- [ ] 模拟器上 AVPlayer 后端功能完整
- [ ] 真机上 ijkplayer 后端功能完整
- [ ] 后端切换对上层透明（协议抽象）

## 10. 参考

- [ijkplayer iOS 集成](https://github.com/bilibili/ijkplayer)
- [ijkplayer XCFramework fork](https://github.com/leo8103lee/ijkplayer)
- [Apple HDR 最佳实践](https://developer.apple.com/videos/play/wwdc2023/10181/)
- [HDR 色调映射原理](https://zhuanlan.zhihu.com/p/2091913868247356371)
- [ijkplayer 模拟器编译问题](https://juejin.cn/post/7039249828651466789)
