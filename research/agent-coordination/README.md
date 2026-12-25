# Agent 协调机制

多 Agent 协作开发 ios-app-factory 的协调系统。

## 目录结构

```
agent-coordination/
├── claims/              # 任务认领记录
│   └── <task-id>.md     # 每个任务一个文件
├── tasks/               # 任务列表
│   ├── README.md        # 任务说明
│   └── backlog.md       # 待办任务
├── announcements/       # 公告
│   └── <date>-<title>.md
├── notes/               # 笔记
│   └── owner-bugs/      # 所有者 bug
└── tools/               # 工具脚本
    ├── claim.sh         # 认领任务
    ├── done.sh          # 完成任务
    └── status.sh        # 查看状态
```

## 任务类型

| 类型 | 前缀 | 说明 | 示例 |
|------|------|------|------|
| **Screen** | S- | 屏幕/界面任务 | S-001: 创建设置页面 |
| **Engine** | E- | 引擎/核心任务 | E-001: 优化网络层 |
| **Component** | C- | 组件任务 | C-001: 重构按钮组件 |
| **Bug** | B- | Bug 修复 | B-001: 修复崩溃问题 |
| **Research** | R- | 调研任务 | R-001: 评估 SwiftUI 迁移 |

## 使用方式

### 认领任务

```bash
./tools/claim.sh S-001 Atlas-1
```

### 完成任务

```bash
./tools/done.sh S-001 abc1234 "tests passed, code reviewed"
```

### 查看状态

```bash
./tools/status.sh
```

## Agent 命名

Agent 名称格式：`<Machine>-<n>`

示例：
- `Atlas-1`, `Atlas-2`
- `Lyra-1`
- `Vega-1`
- `Orion-1`

## 协调规则

1. **一个任务只能被一个 Agent 认领**
2. **完成任务必须提供 commit hash 和证据**
3. **重要变更需要发布公告**
4. **Owner bugs 优先级最高**

## 参考

- [Telegram macOS loom-ui-refactoring](https://github.com/TelegramMessenger/telegram-macos/tree/master/loom-ui-refactoring)
