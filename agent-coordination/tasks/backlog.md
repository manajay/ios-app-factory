# 任务待办列表

## Phase 2: Agent 协调机制

- [ ] R-001: 评估 MCP 工具集成方案
  - 优先级: P1
  - 预估工作量: 2 天
  - 备注: 调研 factory-mcp 服务器设计

- [ ] E-001: 创建 factory-mcp 服务器
  - 优先级: P1
  - 预估工作量: 3 天
  - 备注: 实现 list_modules, read_module, build, test, lint_deps 工具

- [ ] C-001: 清理 15 个未使用的依赖声明
  - 优先级: P2
  - 预估工作量: 0.5 天
  - 备注: 运行 lint-deps.py 查看 warning 列表

## Phase 3: MCP 工具集成

- [ ] E-002: 实现 MCP 服务器核心功能
  - 优先级: P1
  - 预估工作量: 2 天

- [ ] E-003: 配置 Claude Code / Codex 集成
  - 优先级: P2
  - 预估工作量: 1 天

## Phase 4: 权限与安全模型

- [ ] E-004: 设计 Permission 系统
  - 优先级: P2
  - 预估工作量: 2 天

## Phase 5: 回归检查与性能基准

- [ ] E-005: 创建 sentinel.sh 回归检查工具
  - 优先级: P2
  - 预估工作量: 2 天

- [ ] E-006: 实现 PerformanceLab 性能基准测试
  - 优先级: P2
  - 预估工作量: 2 天

---

## 已完成任务

### Phase 1: lint-deps.py 依赖检查工具 ✅

- [x] E-000: 创建 lint-deps.py 依赖检查脚本
  - Agent: 工程师
  - Commit: 0143827
  - 完成时间: 2026-12-26

### Phase 1.5: 依赖审计 ✅

- [x] R-000: 执行依赖审计，生成拆分决策
  - Agent: 工程师
  - Commit: 9f29b65
  - 完成时间: 2026-12-26
  - 决策: 暂不拆分，保持现状
