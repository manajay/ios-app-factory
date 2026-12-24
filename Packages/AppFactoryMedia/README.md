# AppFactoryMedia

视频播放器模块，为 iOS App Factory 提供基础播放能力。

## 模块结构

```
AppFactoryMedia/
├── Sources/
│   ├── VideoPlayer/          # UI 层
│   │   ├── VideoPlayerView.swift          # UIKit 播放视图
│   │   ├── VideoPlayerController.swift    # 控制器协议
│   │   ├── VideoPlayerConfig.swift        # 配置
│   │   └── DefaultVideoPlayerController.swift  # 默认控制器实现
│   ├── Backend/              # 后端实现
│   │   ├── VideoPlayerBackend.swift       # 后端协议
│   │   └── AVPlayerBackend.swift          # AVPlayer 实现
│   ├── Progress/             # 进度存储
│   │   ├── PlaybackProgressStore.swift    # 进度持久化
│   │   └── PlaybackState.swift            # 状态模型
│   └── Factory/              # 工厂
│       └── SmartBackendFactory.swift      # 环境感知工厂
└── Tests/
    ├── AppFactoryMediaTests/ # VideoPlayerBackend 测试
    ├── PlaybackProgressTests/# 进度存储测试
    └── SmartBackendFactoryTests/ # 工厂测试
```

## 依赖

- **AppFactoryCore/Persistence**: 进度持久化（SQLite）
- **AVFoundation**: 系统原生播放

## 使用示例

```swift
import VideoPlayer
import VideoPlayerBackend
import SmartBackendFactory

// 1. 创建工厂和后端
let factory = SmartBackendFactory()
let backend = factory.createBackend()

// 2. 创建控制器
let config = VideoPlayerConfig(
    autoplay: true,
    videoID: "my-video-123"
)
let controller = DefaultVideoPlayerController(
    backend: backend,
    config: config
)

// 3. 创建视图
let playerView = VideoPlayerView(
    frame: view.bounds,
    controller: controller,
    scalingMode: .aspectFit
)
view.addSubview(playerView)

// 4. 加载并播放
try await controller.load(
    url: URL(string: "https://example.com/video.mp4")!,
    videoID: "my-video-123"
)

// 5. 控制播放
controller.togglePlayPause()
await controller.seek(to: 30.0)  // 跳转到 30 秒
controller.stop()
```

## 进度保存

`PlaybackProgressStore` 自动保存和恢复播放进度：

```swift
import PlaybackProgress
import Persistence

// 创建存储（需要注入 Database 实例）
let store = PlaybackProgressStore(database: myDatabase)

// 保存进度
try await store.save(
    videoID: "video-123",
    currentTime: 42.5,
    duration: 120.0
)

// 恢复进度
let saved = try await store.load(videoID: "video-123")
print(saved?.currentTime)  // 42.5
```

## 环境感知

`SmartBackendFactory` 根据运行环境自动选择后端：

- **模拟器**: 返回 `AVPlayerBackend`（零编译问题）
- **真机**: 返回 `AVPlayerBackend`（Phase 1）

Phase 3 将扩展为真机使用 `IJKPlayerBackend`。

## 测试

```bash
cd Packages/AppFactoryMedia
swift test
```

当前测试覆盖：
- `PlaybackState` 模型（进度计算、Codable）
- `AVPlayerBackend` 基础功能（初始状态、无效 URL、暂停/恢复）
- `PlaybackProgressStore` 持久化（保存/加载/删除/缓存）
- `SmartBackendFactory` 环境检测

## 技术约束

- iOS 15.0+
- Swift 5.9+
- Phase 1 仅使用 AVPlayer，不依赖第三方播放器库

## 路线图

- **Phase 1** (当前): 基础播放 MVP ✅
- **Phase 2**: 边缓存边播放、跨页面进度共享
- **Phase 3**: HDR 色彩管理、ijkplayer 后端
- **Phase 4**: 字幕、多音轨、画中画
