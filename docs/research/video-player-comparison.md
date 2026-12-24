# 视频播放器技术调研报告

## 1. 大厂播放器方案

### 1.1 B站 - ijkplayer（开源）
- **技术栈**：基于 FFmpeg n3.4 深度定制
- **架构**：ffplay 为核心，封装 MediaPlayer-like API
- **平台**：iOS / Android
- **特性**：
  - VideoToolbox 硬解（iOS 8+）
  - MediaCodec 硬解（Android 4.1+）
  - 支持 RTMP / HLS / HTTP 等协议
  - 弹幕系统集成
- **维护状态**：⚠️ 官方已停止维护（最后提交 2024-08-13）
- **GitHub**：33k+ stars，GPL-2.0 协议

### 1.2 快手 - 自研播放器（未开源）
- **技术栈**：基于 FFmpeg 深度定制
- **架构**：播放器内核 + 业务层分离
- **特性**：
  - 自研解码优化（ARM NEON 指令集）
  - 动态码率自适应（ABR）
  - 首帧优化（<200ms）
  - CDN 边缘缓存策略

### 1.3 抖音 - 自研播放器（未开源）
- **技术栈**：FFmpeg + ExoPlayer/AVPlayer 混合方案
- **架构**：
  - Android：基于 ExoPlayer 二次开发
  - iOS：基于 AVPlayer 二次开发
  - 底层解码：FFmpeg 软解兜底
- **特性**：
  - 预加载策略（下一视频前 3 秒）
  - 动态码率切换（基于 RTT）
  - 对象池复用解码器实例
  - 内存优化（避免 GC 卡顿）

### 1.4 大厂方案总结
| 公司 | 方案 | 开源 | 核心特点 |
|------|------|------|----------|
| B站 | ijkplayer | ✅ | FFmpeg 全格式，社区活跃 |
| 快手 | 自研 | ❌ | 深度优化，首帧快 |
| 抖音 | 混合 | ❌ | 原生优先，FFmpeg 兜底 |

**结论**：大厂都是自研，但底层都依赖 FFmpeg。开源方案中 ijkplayer 是唯一经过大规模验证的。

---

## 2. 开源播放器对比

### 2.1 对比维度

| 播放器 | 基础 | Stars | 协议 | iOS | Android | 包大小 | 维护状态 |
|--------|------|-------|------|-----|---------|--------|----------|
| **ijkplayer** | FFmpeg n3.4 | 33k | GPL-2.0 | ✅ | ✅ | ~4MB | ⚠️ 停更 |
| **ExoPlayer/Media3** | MediaCodec | 23k | Apache-2.0 | ❌ | ✅ | ~1MB | ✅ 活跃 |
| **VLC/libVLC** | FFmpeg | 12k | GPL-2.0 | ✅ | ✅ | ~20MB | ✅ 活跃 |
| **mpv** | FFmpeg | 15k | GPL-2.0 | ✅ | ✅ | ~10MB | ✅ 活跃 |
| **AVPlayer** | 系统原生 | - | - | ✅ | ❌ | 0MB | ✅ Apple |

### 2.2 详细对比

#### ijkplayer（B站）
**优点**：
- FFmpeg 全格式支持（MKV / FLV / RMVB 等）
- 包小（裁剪后 ~4MB）
- 经过 B 站大规模验证
- 支持软硬解切换
- 可定制性强

**缺点**：
- ⚠️ 官方已停止维护（2024-08）
- FFmpeg 版本老旧（n3.4，当前最新 7.x）
- HDR 支持不完善
- 需要自行编译

**适用场景**：需要全格式支持、包大小敏感的项目

#### ExoPlayer / Media3（Google）
**优点**：
- Google 官方维护，活跃
- 包小（~1MB）
- Android 深度优化
- DRM 支持完善（Widevine）
- 自适应码率（DASH / HLS）

**缺点**：
- ❌ 仅支持 Android
- 不支持软解（仅 MediaCodec 硬解）
- 格式支持有限（依赖系统）

**适用场景**：Android 平台，标准格式（H.264/H.265 + MP4/HLS）

#### VLC / libVLC
**优点**：
- 全平台支持
- 格式支持最全
- 维护活跃
- 社区强大

**缺点**：
- 包大（~20MB）
- 性能不如原生方案
- iOS 集成复杂

**适用场景**：桌面端、全格式播放器

#### mpv
**优点**：
- 基于最新 FFmpeg
- 跨平台（iOS / Android / 桌面）
- 脚本扩展（Lua）
- HDR 色调映射完善

**缺点**：
- 包较大（~10MB）
- 移动端优化不如 ijkplayer
- 文档不完善

**适用场景**：桌面端、需要最新 FFmpeg 特性

#### AVPlayer（Apple 原生）
**优点**：
- 零集成成本
- 系统级优化（EDR / HDR 自动处理）
- 包大小 0MB
- FairPlay DRM 支持

**缺点**：
- ❌ 仅 iOS
- 格式支持有限（系统决定）
- 定制性差
- 无法控制色彩空间

**适用场景**：iOS 平台，标准格式，不需要深度定制

---

## 3. 色彩问题根因分析

### 3.1 HDR 过曝 / 色彩失真原因

1. **色彩空间映射错误**
   - HDR 视频：Rec.2020 色域（75.8% CIE 1931）
   - SDR 屏幕：Rec.709 色域（35.9% CIE 1931）
   - 未转换直接显示 → 色彩发灰 / 过曝

2. **Dolby Vision Profile 不兼容**
   - Profile 5：无 HDR10 兼容层，不支持的播放器显示绿/紫色
   - Profile 7：双层结构，需完整解码
   - Profile 8：有 HDR10 兼容层，可回退

3. **色调映射（Tonemapping）缺失**
   - HDR 峰值亮度：1000-10000 nits
   - SDR 屏幕亮度：100-500 nits
   - 未做 tone mapping → 高光细节丢失

4. **4K H265 硬解失败**
   - VideoToolbox 创建失败 → 回退软解
   - 软解 4K → CPU 压力 → 卡顿 + 音视频不同步

### 3.2 解决方案

| 方案 | 实现 | 效果 |
|------|------|------|
| **HDR 直通** | CAMetalLayer + EDR | HDR 屏：完美效果 |
| **色调映射** | BT.2390 EOTF 曲线 | SDR 屏：保留高光细节 |
| **色彩空间转换** | Rec.2020 → Rec.709 | SDR 屏：色彩正确 |
| **DV Profile 5 转换** | dovi_tool 或软解 | 兼容老设备 |
| **硬解失败检测** | 监控 vdec_type | 自动切换策略 |

---

## 4. 最终方案建议

### 4.1 架构设计：多后端 + 智能切换

```
┌─────────────────────────────────────────┐
│         VideoPlayerView (UI)            │
├─────────────────────────────────────────┤
│      VideoPlayerController              │
│      (协议抽象 + 智能路由)               │
├─────────────────────────────────────────┤
│  AVPlayerBackend  │  FFmpegBackend      │
│  (系统原生)       │  (ijkplayer/mpv)    │
├─────────────────────────────────────────┤
│      ColorSpaceManager                  │
│      (HDR 检测 + 色调映射)              │
│      VideoCacheManager                  │
│      PlaybackProgressStore              │
└─────────────────────────────────────────┘
```

### 4.2 后端选择策略

| 场景 | 推荐后端 | 原因 |
|------|----------|------|
| 标准格式（H.264/H.265 + MP4/HLS） | AVPlayer | 系统优化，HDR 自动处理 |
| 特殊格式（MKV / FLV / RMVB） | FFmpegBackend | 全格式支持 |
| HDR 视频（HDR10 / Dolby Vision） | AVPlayer 优先 | EDR 机制完善 |
| 直播流（RTMP / RTSP） | FFmpegBackend | 协议支持好 |
| 4K 高码率 | AVPlayer + 硬解 | VideoToolbox 优化 |

### 4.3 FFmpegBackend 选型

**方案 A：ijkplayer（推荐）**
- 优点：包小（~4MB），经过 B 站验证，iOS/Android 统一
- 缺点：FFmpeg 版本老旧（n3.4）
- 解决：使用 fork 版本（leo8103lee/ijkplayer，FFmpeg 7.1.2）

**方案 B：mpv**
- 优点：最新 FFmpeg，HDR 色调映射完善
- 缺点：包大（~10MB），移动端优化不足

**方案 C：自研 FFmpeg 封装**
- 优点：完全可控，可裁剪
- 缺点：开发成本高

**推荐**：方案 A（ijkplayer fork），兼顾包大小和功能

### 4.4 色彩管理方案

```swift
protocol VideoPlayerBackend {
    func play(url: URL) async throws
    func setHDRStrategy(_ strategy: HDRStrategy)
}

enum HDRStrategy {
    case auto          // 自动检测屏幕能力
    case passthrough   // HDR 屏：直通输出
    case tonemap       // SDR 屏：色调映射（BT.2390）
    case convert       // 强制转换到 Rec.709
}

class ColorSpaceManager {
    // 1. 检测视频色彩空间
    func detectColorSpace(from asset: AVAsset) -> ColorSpace
    
    // 2. 检测屏幕 HDR 能力
    func detectDisplayCapability() -> DisplayCapability
    
    // 3. 应用色调映射
    func applyTonemapping(strategy: HDRStrategy)
}
```

### 4.5 实现优先级

#### Phase 1：基础播放（2 周）
- [ ] VideoPlayerView + AVPlayerBackend
- [ ] 播放/暂停/seek
- [ ] 基础进度保存

#### Phase 2：高级功能（2 周）
- [ ] 边缓存边播放
- [ ] 跨页面进度共享
- [ ] 断点续播

#### Phase 3：FFmpegBackend（3 周）
- [ ] ijkplayer fork 集成（FFmpeg 7.1.2）
- [ ] 软硬解切换
- [ ] 特殊格式支持

#### Phase 4：色彩管理（2 周）
- [ ] HDR 检测与处理
- [ ] 色调映射（BT.2390）
- [ ] 色彩空间转换

#### Phase 5：优化（1 周）
- [ ] 4K 硬解优化
- [ ] 首帧优化
- [ ] 内存优化

---

## 5. 风险评估

| 风险 | 影响 | 缓解措施 |
|------|------|----------|
| ijkplayer 停更 | 中 | 使用活跃 fork，或自行维护 |
| FFmpeg 编译复杂 | 中 | 提供预编译 framework |
| HDR 兼容性问题 | 高 | 多设备测试，提供降级方案 |
| 包大小增加 | 低 | 按需裁剪 FFmpeg 模块 |

---

## 6. 结论

**推荐方案**：AVPlayer + ijkplayer fork 双后端架构

**理由**：
1. AVPlayer 处理标准格式和 HDR，系统级优化
2. ijkplayer fork 处理特殊格式，FFmpeg 7.1.2 保证最新特性
3. 智能路由：根据视频格式、屏幕能力自动选择后端
4. 色彩管理：HDR 直通 / 色调映射 / 色彩空间转换

**预期效果**：
- 解决 SynoKit 过曝/色彩失真问题
- 支持 4K HDR 视频流畅播放
- 包大小控制在 ~5MB（AVPlayer 0MB + ijkplayer ~4MB）
