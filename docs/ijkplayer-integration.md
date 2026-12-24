# ijkplayer XCFramework 集成指南

本文档说明如何为 AppFactoryMedia 模块集成 ijkplayer XCFramework，以支持 MKV/FLV/RTMP 等特殊格式播放。

## 概述

ijkplayer 是 Bilibili 开源的基于 FFmpeg 的跨平台视频播放器。本项目使用 [leo8103lee/ijkplayer](https://github.com/leo8103lee/ijkplayer) fork，基于 FFmpeg 7.1.2，支持 VideoToolbox 硬件解码。

### 支持的格式

| 类型 | 格式 |
|------|------|
| 容器格式 | MKV, FLV, AVI, RMVB, TS |
| 流媒体协议 | RTMP, RTSP, HTTP-FLV, HLS |
| 编解码器 | H.264, H.265/HEVC, VP9, AV1 |

## 当前状态

✅ **已完成**：
- XCFramework 编译成功（FFmpeg 7.1.2，arm64 真机版本）
- IJKPlayerBackend 真实实现代码已编写（条件编译）
- SmartBackendFactory 已更新，自动选择真实实现
- VideoToolbox 硬解配置已实现
- KVO 状态监听已实现

⚠️ **注意**：XCFramework 文件较大（103MB 未压缩，41MB 压缩后），无法直接提交到 GitHub。

### 获取 XCFramework

**方式 1：从本地编译目录复制**
```bash
# 如果已在本地编译
cp -r /tmp/ijkplayer-build/ios/build/xcframeworks/IJKMediaFramework.xcframework \
      Packages/AppFactoryMedia/Frameworks/
```

**方式 2：下载预编译版本**
- 压缩版本（41MB）：`IJKMediaFramework.xcframework.zip`
- 位置：`/tmp/ijkplayer-build/ios/build/xcframeworks/`

**方式 3：自行编译**
参考下方"从源码编译 XCFramework"章节。

### 集成步骤

1. 将 `IJKMediaFramework.xcframework` 放入 `Packages/AppFactoryMedia/Frameworks/`
2. 编辑 `Package.swift`，取消注释 binaryTarget：
```swift
.binaryTarget(
    name: "IJKMediaFramework",
    path: "Frameworks/IJKMediaFramework.xcframework"
),
```
3. 使用 Xcode 编译（swift build 不支持 iOS-only XCFramework）

## 从源码编译 XCFramework

### 环境要求

- macOS 12.0+
- Xcode 14.0+（支持 iOS 18 SDK）
- 约 2-4 小时编译时间
- 约 10GB 磁盘空间

### 步骤

#### 1. 克隆仓库

```bash
git clone https://github.com/leo8103lee/ijkplayer.git
cd ijkplayer
```

#### 2. 初始化 iOS 构建环境

```bash
./init-ios.sh
```

这会下载 FFmpeg 7.1.2 源码和相关依赖。

#### 3. 选择编解码器配置

配置文件位于 `config/` 目录：

- `module-default.sh` — 完整编解码器（推荐，体积最大）
- `module-lite-hevc.sh` — 精简版 + HEVC
- `module-lite.sh` — 最精简版

```bash
cd ios
# 选择完整版本
cp ../config/module-default.sh module.sh
```

#### 4. 编译 FFmpeg

```bash
./compile-ffmpeg.sh clean
./compile-ffmpeg.sh all
```

⚠️ 这一步需要 1-3 小时，取决于机器性能。

#### 5. 编译 IJKMediaFramework

在 Xcode 中打开 `ios/IJKMediaPlayer/IJKMediaPlayer.xcodeproj`：

1. 选择 `IJKMediaFramework` target
2. 选择 `Generic iOS Device` 或真机
3. Product → Build (⌘B)

#### 6. 创建 XCFramework

仓库提供了 `create-xcframeworks.sh` 脚本：

```bash
./create-xcframeworks.sh
```

或手动创建：

```bash
# 真机 framework
xcodebuild archive \
  -scheme IJKMediaFramework \
  -sdk iphoneos \
  -archivePath "./build/iphoneos.xcarchive" \
  BUILD_LIBRARY_FOR_DISTRIBUTION=YES \
  SKIP_INSTALL=NO

# 模拟器 framework
xcodebuild archive \
  -scheme IJKMediaFramework \
  -sdk iphonesimulator \
  -archivePath "./build/iphonesimulator.xcarchive" \
  BUILD_LIBRARY_FOR_DISTRIBUTION=YES \
  SKIP_INSTALL=NO

# 合并为 XCFramework
xcodebuild -create-xcframework \
  -framework "./build/iphoneos.xcarchive/Products/Library/Frameworks/IJKMediaFramework.framework" \
  -framework "./build/iphonesimulator.xcarchive/Products/Library/Frameworks/IJKMediaFramework.framework" \
  -output "./IJKMediaFramework.xcframework"
```

#### 7. 集成到项目

将生成的 `IJKMediaFramework.xcframework` 复制到：

```
Packages/AppFactoryMedia/Frameworks/IJKMediaFramework.xcframework
```

然后编辑 `Packages/AppFactoryMedia/Package.swift`，取消注释 binaryTarget：

```swift
targets: [
    .binaryTarget(
        name: "IJKMediaFramework",
        path: "Frameworks/IJKMediaFramework.xcframework"
    ),
    // ... 其他 targets
]
```

同时需要让 `VideoPlayerBackend` target 依赖它：

```swift
.target(
    name: "VideoPlayerBackend",
    dependencies: [
        "PlaybackProgress",
        "VideoCache",
        "PlaybackSync",
        "IJKMediaFramework"  // 添加这行
    ],
    path: "Sources/Backend"
),
```

## 代码架构

### 条件编译

`IJKPlayerBackend.swift` 使用 `#if canImport(IJKMediaFramework)` 进行条件编译：

- **有 IJKMediaFramework**: 使用真实的 `IJKFFMoviePlayerController`
- **无 IJKMediaFramework**: 使用 Mock 实现（模拟播放行为）

```swift
#if canImport(IJKMediaFramework)
import IJKMediaFramework
#endif

public final class IJKPlayerBackend: VideoPlayerBackend {
    public static let isFrameworkAvailable: Bool = {
        #if canImport(IJKMediaFramework)
        return true
        #else
        return false
        #endif
    }()
    
    #if canImport(IJKMediaFramework)
    private var player: IJKFFMoviePlayerController?
    #else
    private var player: AnyObject?
    #endif
}
```

### VideoToolbox 硬解

默认启用 VideoToolbox 硬件解码：

```swift
let options = IJKFFOptions.byDefault()
options?.setValue("1", forKey: "videotoolbox")  // 启用硬解
```

可通过 `setHardwareDecoding(false)` 禁用。

### KVO 状态监听

通过 KVO 监听 ijkplayer 的状态变化：

- `loadState` → 缓冲/就绪状态
- `playbackState` → 播放/暂停/停止
- `duration` → 视频时长
- `currentPlaybackTime` → 当前播放时间

### SmartBackendFactory 路由

| 环境 | 格式 | 后端 |
|------|------|------|
| 模拟器 | 任意 | AVPlayerBackend |
| 真机 | 标准 (MP4/HLS) | AVPlayerBackend |
| 真机 | 特殊 (MKV/FLV/RTMP) | IJKPlayerBackend (真实) |

## 真机测试

### 测试 MKV 播放

```swift
let factory = SmartBackendFactory()
let url = URL(string: "https://example.com/video.mkv")!
let backend = factory.createBackend(for: url)

// 应该是 IJKPlayerBackend
assert(backend is IJKPlayerBackend)
assert(backend.isRealImplementation == true)  // 真机 + 有 XCFramework

try await backend.play(url: url)
```

### 测试 RTMP 流

```swift
let url = URL(string: "rtmp://example.com/live/stream")!
let backend = factory.createBackend(for: url)
try await backend.play(url: url)
```

### 验证 VideoToolbox

```swift
let ijkBackend = backend as! IJKPlayerBackend
ijkBackend.setHardwareDecoding(true)

// 播放 4K 视频，观察 CPU 使用率
// 硬解生效时 CPU 使用率应 < 10%
```

## 故障排查

### 编译错误：找不到 IJKMediaFramework

- 确认 XCFramework 已放入 `Frameworks/` 目录
- 确认 `Package.swift` 中 binaryTarget 已取消注释
- 执行 `swift package clean` 后重试

### 链接错误：Undefined symbols

需要链接以下系统框架：

- AudioToolbox
- AVFoundation
- CoreGraphics
- CoreMedia
- CoreVideo
- VideoToolbox
- OpenGLES
- UIKit
- MediaPlayer
- MobileCoreServices
- libbz2.tbd
- libz.tbd

### 播放黑屏

- 检查 VideoToolbox 是否兼容当前编解码器
- 尝试 `setHardwareDecoding(false)` 切换到软解
- 检查视频文件是否损坏

### 内存占用过高

- 调整 `setMaxBufferSize(10 * 1024 * 1024)` 减小缓冲区
- 检查是否有多个播放器实例未释放

## 参考

- [leo8103lee/ijkplayer](https://github.com/leo8103lee/ijkplayer) — FFmpeg 7.1.2 fork
- [bilibili/ijkplayer](https://github.com/bilibili/ijkplayer) — 原始仓库
- [FFmpeg 官方文档](https://ffmpeg.org/documentation.html)
- [Apple VideoToolbox](https://developer.apple.com/documentation/videotoolbox)

## 更新日志

- 2026-12-24: 初始集成，条件编译架构，真实实现代码就绪
- 待办: 编译 XCFramework，真机验证
