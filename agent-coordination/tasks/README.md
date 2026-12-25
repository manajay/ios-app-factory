# 任务列表

## 任务类型

| 类型 | 前缀 | 说明 |
|------|------|------|
| Screen | S- | 屏幕/界面任务 |
| Engine | E- | 引擎/核心任务 |
| Component | C- | 组件任务 |
| Bug | B- | Bug 修复 |
| Research | R- | 调研任务 |

## 任务状态

- **Planned** - 计划中，未认领
- **Claimed** - 已认领，进行中
- **Done** - 已完成
- **Blocked** - 被阻塞

## 如何添加任务

在 `backlog.md` 中添加任务，格式：

```markdown
- [ ] S-XXX: 任务描述
  - 优先级: P0/P1/P2/P3
  - 预估工作量: X 天
  - 备注: 可选
```

## 如何认领任务

```bash
./tools/claim.sh <task-id> <agent-name>
```

## 如何完成任务

```bash
./tools/done.sh <task-id> <commit-hash> <evidence>
```
