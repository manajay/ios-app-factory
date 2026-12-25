# CI/CD 配置指南

## 概述

App Factory 支持 GitLab CI 和 GitHub Actions 两种 CI/CD 方案，通过脚手架自动配置。

## GitLab CI

### 默认流水线

`.gitlab-ci.yml` 定义四阶段流水线：

```
build → test → lint → archive
```

### 阶段说明

| 阶段 | 任务 | 触发条件 |
|------|------|---------|
| build | 编译检查 | MR / push to main |
| test | 单元测试 + 覆盖率 | MR / push to main |
| lint | SwiftLint 代码规范 | MR / push to main |
| archive | 打包 + 分发 | tag / 手动触发 |

### Runner 要求

GitLab CI 需要 macOS Runner：

```yaml
# .gitlab-ci.yml
build:
  stage: build
  tags: [ios, macos]  # 需要 macOS runner
```

### 配置 Runner

1. 在 macOS 机器上安装 GitLab Runner
2. 注册为项目 Runner
3. 添加 tags: `ios`, `macos`

### 分发

archive 阶段支持上传到：
- 蒲公英 (Pgyer)
- Firebase App Distribution
- App Store Connect (via Fastlane)

## GitHub Actions

### 默认 Workflow

`.github/workflows/ci.yml`：

```yaml
name: CI
on:
  push:
    branches: [main]
  pull_request:
    branches: [main]

jobs:
  build:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4
      - name: Generate Project
        run: xcodegen generate
      - name: Build
        run: xcodebuild build ...
      - name: Test
        run: xcodebuild test ...
      - name: Lint
        run: swiftlint lint
```

## Fastlane

### 可用 Lane

```bash
# 运行测试
fastlane test

# 编译 Debug
fastlane build_debug

# 编译 Release
fastlane build_release

# Archive
fastlane archive

# 上传到 TestFlight
fastlane upload_testflight

# 上传到蒲公英
fastlane upload_distribution platform:pgyer
```

### 环境变量

| 变量 | 说明 |
|------|------|
| `PGYER_API_KEY` | 蒲公英 API Key |
| `FIREBASE_APP_ID` | Firebase App ID |
| `MATCH_PASSWORD` | Fastlane Match 密码 |

## Makefile

本地开发命令：

```bash
make setup       # 安装依赖
make generate    # 生成 Xcode 项目
make build       # 编译所有 Package
make test        # 运行测试
make lint        # 代码规范检查
make archive     # 打包
make clean       # 清理
```
