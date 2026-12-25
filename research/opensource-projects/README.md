# iOS 开源项目研究

> App 工厂技术沉淀 — 从优秀开源项目中吸收架构设计、工程实践和技术选型经验

## 研究目标

通过系统性研究 iOS 大型开源应用和核心框架库，为 App 工厂提供：
- 架构设计参考
- 工程化最佳实践
- 技术选型依据
- 可复用的设计模式

## 技术偏好

- **UIKit 优先**（大型应用、企业级应用）
- SwiftUI 仅作观察学习，不作为核心技术栈
- 关注性能优化、自绘 UI、底层方案

## 研究进度

### 大型应用（P0）

| 项目 | 状态 | 文档 | 备注 |
|------|------|------|------|
| Telegram iOS | 🔄 其他任务进行中 | - | 自研 UI + Actor 并发 |
| Signal iOS | ✅ 已完成 | [signal-ios.md](signal-ios.md) | 协议导向 + 安全架构 |
| Firefox iOS | ✅ 已完成 | [firefox-ios.md](firefox-ios.md) | Redux + SPM 模块化 |
| Wikipedia iOS | ✅ 已完成 | [wikipedia-ios.md](wikipedia-ios.md) | Swift 6 并发 + 分层架构 |
| NetNewsWire | ⏳ 待研究 | - | SwiftUI 观察用 |
| Ice | ⏳ 待研究 | - | 现代 SwiftUI 观察用 |

### 核心框架库（P1）

| 项目 | 状态 | 文档 |
|------|------|------|
| Alamofire | ⏳ 待研究 | - |
| SnapKit | ⏳ 待研究 | - |
| Kingfisher | ⏳ 待研究 | - |
| SDWebImage | ⏳ 待研究 | - |
| Realm Swift | ⏳ 待研究 | - |
| Charts | ⏳ 待研究 | - |
| lottie-ios | ⏳ 待研究 | - |
| RxSwift | ⏳ 待研究 | - |

### 工具库（P2）

| 项目 | 状态 | 文档 |
|------|------|------|
| SwiftLint | ⏳ 待研究 | - |
| Hero | ⏳ 待研究 | - |
| Eureka | ⏳ 待研究 | - |
| SwiftyJSON | ⏳ 待研究 | - |
| FLEX | ⏳ 待研究 | - |

## 横向对比

见 [comparison.md](comparison.md) — 三大应用架构横向对比

## 研究模板

每份研究文档应包含：
1. 项目概览（Star、技术栈、定位）
2. 架构模式
3. 模块结构
4. 核心技术选型
5. 关键设计亮点
6. 对 App 工厂的启发

## 交接说明

- 每个项目一个独立 `.md` 文件
- 完成研究后更新本索引的状态列
- 新增项目时同步更新此文件
