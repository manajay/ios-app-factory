# Telegram macOS 迁移方案：架构 + Agent 模式

> 研究日期：2026-12-26  
> 目标：将 Telegram macOS 的成熟架构和 Agent 开发模式迁移到 ios-app-factory  
> 状态：**评估后调整阶段**（2026-12-26 学者评估完成）

---

## ⚠️ 评估结论（2026-12-26 更新）

### 关键发现

**当前架构不是瓶颈**：ios-app-factory 已经是 "1 Package.swift, many library products" 结构：
- Core 有 **19 个独立 target**（不是 14 个）
- UI 有 **9 个独立 target**（不是 7 个）

模块边界已经存在，SPM 的 target 依赖就是编译期的强约束。Telegram 拆 90+ 包是因为有 90+ 个独立团队/发布节奏，ios-app-factory 不需要。

### Phase 1 评估结果

| 工作项 | 价值 | 建议 | 优先级 | 核心理由 |
|--------|------|------|--------|----------|
| Core 包拆分 (19 targets → 19 packages) | 4/10 | **NO** | P3 | 当前已是 19 个独立 target，拆成独立包会让 SPM 解析变慢、版本管理复杂 |
| UI 包拆分 (9 targets → 9 packages) | 3/10 | **NO** | P3 | 同上，UI 模块间常有联合改动，独立包会让改动变成多包协调 |
| Hook 包 (4 个新模块) | 6/10 | **MAYBE** | P2 | Hook 机制有价值，但不需要独立包，作为 Core 内的新 target 即可。方案的 `static var` 设计太脆弱 |
| **lint-deps.py** | **8/10** | **YES** | **P0** | **最有价值**。1 天工作量，零风险，立即防止依赖腐化 |

### 调整后的 Phase 1

**只做 lint-deps.py，暂缓包拆分和 Hook。**

推荐路径：
1. 先写 lint-deps.py
2. 跑一轮依赖审计
3. 根据审计结果决定哪些模块真的需要物理隔离
4. 按需拆分（而非一次性全拆）

---

## 目录

1. [Telegram macOS 核心能力总结](#一telegram-macos-核心能力总结)
2. [ios-app-factory 现状分析](#二ios-app-factory-现状分析)
3. [迁移优先级与路线图](#三迁移优先级与路线图)
4. [Phase 1: 模块化架构增强](#四phase-1-模块化架构增强)
5. [Phase 2: Agent 协调机制](#五phase-2-agent-协调机制)
6. [Phase 3: MCP 工具集成](#六phase-3-mcp-工具集成)
7. [Phase 4: 权限与安全模型](#七phase-4-权限与安全模型)
8. [Phase 5: 回归检查与性能基准](#八phase-5-回归检查与性能基准)
9. [实施计划与验收标准](#九实施计划与验收标准)

---

## 一、Telegram macOS 核心能力总结

### 1.1 架构层面

| 能力 | 实现方式 | 价值 |
|------|----------|------|
| **细粒度模块化** | 90+ 个独立 Swift Package | 可维护性、可测试性、可复用性 |
| **依赖规则强制** | `lint-deps` 工具 + CI 集成 | UI 包不互相依赖，避免循环依赖 |
| **Hook 机制** | `FeatureNavigationHooks` 等 | 松耦合跨模块通信 |
| **分层架构** | 9 层严格依赖规则 | 清晰的职责边界 |
| **声明式 UI** | Loom 语言 + Live Reload | 开发效率提升 10x |

### 1.2 Agent 开发模式

| 能力 | 实现方式 | 价值 |
|------|----------|------|
| **多 Agent 协作** | Atlas/Lyra/Vega/Orion 机器 + Agent ID | 并行开发，效率倍增 |
| **任务协调** | `claim.sh` / `done.sh` / Sentinel | 任务分配、认领、完成、回归检查 |
| **MCP 工具集成** | Telegram 作为 MCP 服务器 | AI Agent 可直接修改 UI |
| **权限模型** | Allow/Ask/Never 三级控制 | 安全可控 |
| **隔离执行** | Linux VM + 沙箱 | 不接触用户文件 |

### 1.3 工具链

| 工具 | 功能 | 使用场景 |
|------|------|----------|
| `tgdocs` | 文档搜索（离线，0.1s） | 快速查找代码 |
| `loom` | Loom CLI | UI 开发、预览、调试 |
| `screen-lab` | 屏幕性能基准 | 性能测试 |
| `lint-deps` | 依赖规则检查 | CI 集成 |
| `sentinel` | 回归检查 | 自动 bisect 定位问题 |

---

## 二、ios-app-factory 现状分析

### 2.1 当前架构

```
┌─────────────────────────────────────────┐
│         Application Layer               │  ← 你的应用
├─────────────────────────────────────────┤
│         Feature Layer                   │  ← 业务功能模块
├─────────────────────────────────────────┤
│      AppFactoryUI (UI Layer)            │  ← UI 组件和设计系统
│      AppFactoryDebug (Debug Layer)      │  ← 调试和监控工具
├─────────────────────────────────────────┤
│      AppFactoryCore (Core Layer)        │  ← 核心基础设施
├─────────────────────────────────────────┤
│      AppFactoryTemplates                │  ← 项目模板和脚手架
└─────────────────────────────────────────┘
```

### 2.2 已有模块（实际数量）

**Core Layer（19 个 target）：**
- Networking, Persistence, Logging, Keychain, Analytics
- DI, CrashReporter, AppState, ResourceLoader
- ReactiveKit, MessageBus, AOPKit, LaunchKit
- ServiceRegistry, EventBus, CacheManager, CryptoKit, Validator, Extensions, ConcurrentKit

**UI Layer（9 个 target）：**
- DesignSystem, Components, ImageLoader, Router
- LayoutKit, AnimationKit, RichTextKit
- ThemeManager, NavigationKit

**Debug Layer（3 个模块）：**
- DebugPanel, NetworkInspector, PerformanceMonitor

**Templates（3 个模板）：**
- BasicApp, TabBarApp, NavigationApp

### 2.3 差距分析（评估后更新）

| 维度 | Telegram macOS | ios-app-factory | 差距 | 评估结论 |
|------|----------------|-----------------|------|----------|
| 模块化粒度 | 90+ 个独立 Package | 1 Package + 28 个 target | **不需要拆分** | 当前结构已足够，target 依赖就是编译期约束 |
| 依赖规则 | lint-deps 强制 | 无 | **需要引入** | **P0**，1 天工作量，零风险 |
| 跨模块通信 | Hook 机制 | MessageBus + DI | **暂缓** | 现有机制可覆盖，Hook 设计需重新评估 |
| Agent 协调 | 完整机制 | 无 | 需要建设 | P1，后续 Phase |
| MCP 工具 | 完整工具链 | 无 | 需要建设 | P2，后续 Phase |
| 权限模型 | Allow/Ask/Never | 无 | 需要设计 | P2，后续 Phase |
| 回归检查 | Sentinel | PerformanceMonitor | 需要增强 | P2，后续 Phase |

---

## 三、迁移优先级与路线图（评估后更新）

### 总体路线图（调整后）

```
Phase 1 (1天)     → lint-deps.py 依赖检查工具
    ↓
Phase 1.5 (待定)  → 依赖审计 + 按需拆分决策
    ↓
Phase 2 (2周)     → Agent 协调机制
    ↓
Phase 3 (2周)     → MCP 工具集成
    ↓
Phase 4 (1-2周)   → 权限与安全模型
    ↓
Phase 5 (2周)     → 回归检查与性能基准
```

### 阶段目标（调整后）

| 阶段 | 目标 | 交付物 | 验收标准 |
|------|------|--------|----------|
| **Phase 1** | 依赖规则检查 | lint-deps.py + CI 集成 | 检查通过，无循环依赖 |
| **Phase 1.5** | 依赖审计 | 审计报告 + 拆分决策 | 明确哪些模块需要物理隔离 |
| **Phase 2** | Agent 协调机制 | claim.sh/done.sh + 任务系统 | 可并行开发，任务可追踪 |
| **Phase 3** | MCP 工具集成 | factory-mcp 服务器 | AI Agent 可修改模块 |
| **Phase 4** | 权限模型 | Permission 系统 | 细粒度权限控制 |
| **Phase 5** | 回归检查 | sentinel.sh + 性能基准 | 自动检测性能退化 |

### 暂缓的工作（P3）

以下工作经评估后暂缓，不再作为 Phase 1 内容：

1. **Core 包拆分**（19 targets → 19 packages）- 价值 4/10
   - 当前已是 19 个独立 target，模块边界清晰
   - 拆成独立包会让 SPM 解析变慢、版本管理复杂
   - 等框架稳定、有外部消费者时再考虑

2. **UI 包拆分**（9 targets → 9 packages）- 价值 3/10
   - 同上，UI 模块间常有联合改动
   - 独立包会让设计系统变更变成多包协调

3. **Hook 包**（4 个新模块）- 价值 6/10，MAYBE
   - Hook 机制有价值，但不需要独立包
   - 方案的 `static var` 设计太脆弱，和现有 MessageBus/DI 功能重叠
   - 如需引入，应作为 Core 内的新 target，并重新设计

---

## 四、Phase 1: lint-deps.py 依赖检查工具（评估后精简）

### 4.1 目标

创建依赖规则检查工具，防止依赖腐化。**这是 Phase 1 唯一的工作**。

**为什么只做这个？**
- 1 天工作量，零风险
- 立即防止循环依赖和未声明的 import
- 不需要等包拆分，对当前 "1 Package 多 target" 结构就能用
- 为未来可能的拆分打下规则基础

### 4.2 实现方案

**创建 `scripts/lint-deps.py`：**

```python
#!/usr/bin/env python3
"""
依赖规则检查工具
检查 ios-app-factory 的 target 依赖规则

规则：
1. target 间不能有循环依赖
2. 每个 target 只声明实际使用的依赖
3. 检测未声明的 import（源码 import 了但 Package.swift 没声明）
"""

import re
import sys
from pathlib import Path
from typing import Set, Dict, List, Tuple
from collections import defaultdict

def parse_package_swift(package_path: Path) -> Dict[str, Set[str]]:
    """
    解析 Package.swift 提取每个 target 的依赖
    返回: {target_name: {dependency_names}}
    """
    content = package_path.read_text()
    targets = {}
    
    # 匹配 target 定义
    # .target(name: "Networking", dependencies: ["Logging", "DI"])
    target_pattern = r'\.target\s*\(\s*name:\s*"([^"]+)"\s*,\s*dependencies:\s*\[(.*?)\]'
    
    for match in re.finditer(target_pattern, content, re.DOTALL):
        target_name = match.group(1)
        deps_str = match.group(2)
        
        # 提取依赖名称
        deps = set()
        for dep_match in re.finditer(r'"([^"]+)"', deps_str):
            deps.add(dep_match.group(1))
        # 也匹配 .product(name: "xxx") 格式
        for dep_match in re.finditer(r'\.product\s*\(\s*name:\s*"([^"]+)"', deps_str):
            deps.add(dep_match.group(1))
        
        targets[target_name] = deps
    
    return targets

def find_actual_imports(sources_dir: Path, target_name: str) -> Set[str]:
    """
    扫描 target 的源代码，提取实际 import 的模块
    """
    target_sources = sources_dir / target_name
    if not target_sources.exists():
        return set()
    
    imports = set()
    for swift_file in target_sources.rglob('*.swift'):
        content = swift_file.read_text()
        for match in re.finditer(r'^import\s+(\w+)', content, re.MULTILINE):
            imports.add(match.group(1))
    
    return imports

def detect_cycles(targets: Dict[str, Set[str]]) -> List[List[str]]:
    """
    检测循环依赖
    返回: [[A, B, C, A], ...] 表示 A->B->C->A 的循环
    """
    cycles = []
    visited = set()
    rec_stack = set()
    
    def dfs(node, path):
        visited.add(node)
        rec_stack.add(node)
        path.append(node)
        
        for neighbor in targets.get(node, set()):
            if neighbor not in targets:
                continue  # 外部依赖，跳过
            if neighbor not in visited:
                dfs(neighbor, path)
            elif neighbor in rec_stack:
                # 找到循环
                cycle_start = path.index(neighbor)
                cycle = path[cycle_start:] + [neighbor]
                cycles.append(cycle)
        
        path.pop()
        rec_stack.remove(node)
    
    for target in targets:
        if target not in visited:
            dfs(target, [])
    
    return cycles

def check_undeclared_imports(targets: Dict[str, Set[str]], sources_dir: Path) -> List[str]:
    """
    检查未声明的 import（源码 import 了但 Package.swift 没声明）
    """
    violations = []
    
    for target_name, declared_deps in targets.items():
        actual_imports = find_actual_imports(sources_dir, target_name)
        
        # 过滤掉系统框架和第三方库
        internal_targets = set(targets.keys())
        for imp in actual_imports:
            if imp in internal_targets and imp not in declared_deps and imp != target_name:
                violations.append(f"❌ {target_name}: imports '{imp}' but not declared in dependencies")
    
    return violations

def check_unused_dependencies(targets: Dict[str, Set[str]], sources_dir: Path) -> List[str]:
    """
    检查未使用的依赖声明
    """
    violations = []
    
    for target_name, declared_deps in targets.items():
        actual_imports = find_actual_imports(sources_dir, target_name)
        internal_targets = set(targets.keys())
        
        for dep in declared_deps:
            if dep in internal_targets and dep not in actual_imports and dep != target_name:
                violations.append(f"⚠️  {target_name}: declares dependency on '{dep}' but doesn't import it")
    
    return violations

def main():
    project_root = Path(__file__).parent.parent
    package_swift = project_root / 'Packages' / 'Core' / 'Package.swift'
    sources_dir = project_root / 'Packages' / 'Core' / 'Sources'
    
    if not package_swift.exists():
        print(f"❌ Package.swift not found: {package_swift}")
        sys.exit(1)
    
    print("=== ios-app-factory Dependency Linter ===\n")
    
    # 解析依赖
    targets = parse_package_swift(package_swift)
    print(f"Found {len(targets)} targets\n")
    
    all_violations = []
    
    # 1. 检测循环依赖
    print("1. Checking for circular dependencies...")
    cycles = detect_cycles(targets)
    if cycles:
        print(f"❌ Found {len(cycles)} circular dependencies:")
        for cycle in cycles:
            print(f"   {' -> '.join(cycle)}")
        all_violations.extend(cycles)
    else:
        print("✅ No circular dependencies\n")
    
    # 2. 检查未声明的 import
    print("2. Checking for undeclared imports...")
    undeclared = check_undeclared_imports(targets, sources_dir)
    if undeclared:
        print(f"❌ Found {len(undeclared)} undeclared imports:")
        for v in undeclared:
            print(f"   {v}")
        all_violations.extend(undeclared)
    else:
        print("✅ All imports are declared\n")
    
    # 3. 检查未使用的依赖
    print("3. Checking for unused dependencies...")
    unused = check_unused_dependencies(targets, sources_dir)
    if unused:
        print(f"⚠️  Found {len(unused)} unused dependencies:")
        for v in unused:
            print(f"   {v}")
        all_violations.extend(unused)
    else:
        print("✅ All dependencies are used\n")
    
    # 总结
    if all_violations:
        print(f"\n❌ Found {len(all_violations)} violations")
        sys.exit(1)
    else:
        print("✅ All dependency rules passed")

if __name__ == '__main__':
    main()
```

### 4.3 CI 集成

**更新 `.gitlab-ci.yml`：**

```yaml
lint-deps:
  stage: test
  script:
    - python3 scripts/lint-deps.py
  only:
    - merge_requests
    - main
```

### 4.4 验收标准

- [ ] lint-deps.py 可运行
- [ ] 能检测循环依赖
- [ ] 能检测未声明的 import
- [ ] 能检测未使用的依赖
- [ ] 集成到 CI
- [ ] 当前代码检查通过（或记录已知问题）

### 4.5 后续步骤（Phase 1.5）

lint-deps.py 完成后，执行依赖审计：

1. 运行 lint-deps.py，生成审计报告
2. 分析哪些 target 间依赖频繁变动
3. 决定是否需要对特定 target 进行物理隔离（拆成独立 Package）
4. 按需拆分，而非一次性全拆

---

## Phase 1.5: 依赖审计 + 按需拆分决策（2026-12-26 完成）

### 1.5.1 审计结果

**执行时间**: 2026-12-26  
**审计范围**: 4 个 Package，41 个 target，21 个依赖关系

**关键发现：**

| 指标 | 数值 | 评估 |
|------|------|------|
| Hub 模块 | 2 个（ReactiveKit、PlaybackProgress） | ⚠️ 需保护 |
| 深度依赖链 | 4 个（最深 5 层） | ⚠️ 需关注 |
| 孤立模块 | 21 个 | ⚠️ 需审查 |
| 未使用依赖 | 15 个 warning | ⚠️ 需清理 |

### 1.5.2 拆分决策

**🟢 决策：暂不拆分，保持现状**

**理由：**
1. 当前 4 个 Package 已经实现模块边界
2. SPM 的 target 依赖就是编译期的强约束
3. 拆分成本（4-7 天）高于收益
4. 框架仍在演进期

**触发条件（何时重新评估）：**
- 编译时间超过 10 分钟
- Target 数量超过 60 个
- 出现外部消费者需要独立依赖
- 框架进入稳定期（6 个月无大变更）

### 1.5.3 行动计划

**短期（1-2 周）：**
1. 清理 15 个未使用的依赖声明
2. 为 Hub 模块添加保护文档
3. 测量编译时间基线

**中期（1-3 个月）：**
1. 优化深度依赖链（VideoPlayer 深度 5 层）
2. 审查 21 个孤立模块
3. 每月运行一次依赖审计

**详细报告：**
- 审计报告：`research/dependency-audit-decision.md`
- JSON 数据：`research/dependency-audit-report.json`
- 审计工具：`scripts/dependency-audit.py`

---

## 五、Phase 2: Agent 协调机制

### 5.1 任务协调系统

**目录结构：**

```
research/agent-coordination/
├── claims/                    # 任务认领记录
│   ├── S-001.md              # 屏幕任务认领
│   └── E-001.md              # 引擎任务认领
├── tasks/                     # 任务列表
│   ├── README.md             # 任务说明
│   └── backlog.md            # 待办任务
├── announcements/             # 公告
│   └── 2026-12-26-init.md
├── notes/                     # 笔记
│   └── owner-bugs/           # 所有者 bug
└── tools/                     # 工具脚本
    ├── claim.sh              # 认领任务
    ├── done.sh               # 完成任务
    ├── status.sh             # 查看状态
    └── list-tasks.sh         # 列出任务
```

### 5.2 工具脚本

**`tools/claim.sh`：**

```bash
#!/bin/bash
# 认领任务
# 用法: ./claim.sh <task-id> <agent-name>

set -e

TASK_ID=$1
AGENT_NAME=$2

if [ -z "$TASK_ID" ] || [ -z "$AGENT_NAME" ]; then
    echo "Usage: $0 <task-id> <agent-name>"
    exit 1
fi

CLAIM_DIR="research/agent-coordination/claims"
mkdir -p "$CLAIM_DIR"

CLAIM_FILE="$CLAIM_DIR/$TASK_ID.md"

if [ -f "$CLAIM_FILE" ]; then
    echo "❌ Task $TASK_ID already claimed"
    cat "$CLAIM_FILE"
    exit 1
fi

cat > "$CLAIM_FILE" << EOF
# Task: $TASK_ID

- **Agent:** $AGENT_NAME
- **Claimed at:** $(date -u +"%Y-%m-%d %H:%M:%S UTC")
- **Status:** In Progress

## Progress

- [ ] Started
- [ ] Implementation
- [ ] Testing
- [ ] Documentation
- [ ] Done

## Notes

EOF

echo "✅ Task $TASK_ID claimed by $AGENT_NAME"
```

**`tools/done.sh`：**

```bash
#!/bin/bash
# 完成任务
# 用法: ./done.sh <task-id> <commit-hash> <evidence>

set -e

TASK_ID=$1
COMMIT_HASH=$2
EVIDENCE=$3

if [ -z "$TASK_ID" ] || [ -z "$COMMIT_HASH" ] || [ -z "$EVIDENCE" ]; then
    echo "Usage: $0 <task-id> <commit-hash> <evidence>"
    exit 1
fi

CLAIM_DIR="research/agent-coordination/claims"
CLAIM_FILE="$CLAIM_DIR/$TASK_ID.md"

if [ ! -f "$CLAIM_FILE" ]; then
    echo "❌ Task $TASK_ID not claimed"
    exit 1
fi

# 更新任务状态
sed -i '' "s/- \[ \] Done/- [x] Done/" "$CLAIM_FILE"
sed -i '' "s/Status: In Progress/Status: Done/" "$CLAIM_FILE"

# 添加完成信息
cat >> "$CLAIM_FILE" << EOF

## Completion

- **Commit:** $COMMIT_HASH
- **Evidence:** $EVIDENCE
- **Completed at:** $(date -u +"%Y-%m-%d %H:%M:%S UTC")
EOF

echo "✅ Task $TASK_ID completed"
echo "Commit: $COMMIT_HASH"
echo "Evidence: $EVIDENCE"
```

**`tools/status.sh`：**

```bash
#!/bin/bash
# 查看所有任务状态

CLAIM_DIR="research/agent-coordination/claims"

if [ ! -d "$CLAIM_DIR" ]; then
    echo "No claims found"
    exit 0
fi

echo "=== Task Status ==="
echo ""

for claim_file in "$CLAIM_DIR"/*.md; do
    if [ -f "$claim_file" ]; then
        task_id=$(basename "$claim_file" .md)
        agent=$(grep "Agent:" "$claim_file" | cut -d: -f2 | xargs)
        status=$(grep "Status:" "$claim_file" | cut -d: -f2 | xargs)
        
        echo "$task_id | $agent | $status"
    fi
done
```

### 5.3 任务类型

| 类型 | 前缀 | 说明 | 示例 |
|------|------|------|------|
| **Screen** | S- | 屏幕/界面任务 | S-001: 创建设置页面 |
| **Engine** | E- | 引擎/核心任务 | E-001: 优化网络层 |
| **Component** | C- | 组件任务 | C-001: 重构按钮组件 |
| **Bug** | B- | Bug 修复 | B-001: 修复崩溃问题 |

### 5.4 验收标准

- [ ] 任务协调目录结构创建
- [ ] claim.sh / done.sh / status.sh 工具可用
- [ ] 在示例任务上演示完整流程
- [ ] 文档说明使用方法

---

## Phase 2: Agent 协调机制（2026-12-26 完成）

### 2.1 交付物

| 文件 | 说明 |
|------|------|
| `research/agent-coordination/README.md` | 协调机制说明文档 |
| `research/agent-coordination/tools/claim.sh` | 认领任务脚本 |
| `research/agent-coordination/tools/done.sh` | 完成任务脚本 |
| `research/agent-coordination/tools/status.sh` | 查看状态脚本 |
| `research/agent-coordination/tasks/backlog.md` | 任务待办列表 |
| `research/agent-coordination/announcements/2026-12-26-init.md` | 初始化公告 |

### 2.2 使用方式

```bash
# 认领任务
./tools/claim.sh S-001 Atlas-1

# 完成任务
./tools/done.sh S-001 abc1234 "tests passed, code reviewed"

# 查看状态
./tools/status.sh
```

### 2.3 演示结果

```
=== Task Status ===

Task ID    | Agent           | Status         
-----------|-----------------|-----------------
C-001      | Atlas-1         | Done           

Total: 1 tasks
```

---

## 六、Phase 3: MCP 工具集成

### 6.1 MCP 服务器设计

**创建 `tools/factory-mcp/`：**

```
tools/factory-mcp/
├── server.py                 # MCP 服务器
├── tools/                    # MCP 工具
│   ├── list_modules.py
│   ├── read_module.py
│   ├── edit_module.py
│   ├── build.py
│   ├── test.py
│   └── lint_deps.py
└── README.md
```

### 6.2 MCP 工具实现

**`server.py`：**

```python
#!/usr/bin/env python3
"""
ios-app-factory MCP 服务器
提供模块管理、构建、测试等工具
"""

import json
import sys
import subprocess
from pathlib import Path
from typing import Any, Dict, List

# 项目根目录
PROJECT_ROOT = Path(__file__).parent.parent.parent

def factory_list_modules() -> Dict[str, Any]:
    """列出所有模块"""
    packages_dir = PROJECT_ROOT / 'Packages'
    modules = []
    
    for package_dir in packages_dir.iterdir():
        if package_dir.is_dir() and (package_dir / 'Package.swift').exists():
            modules.append({
                'name': package_dir.name,
                'path': str(package_dir.relative_to(PROJECT_ROOT))
            })
    
    return {'modules': modules}

def factory_read_module(module_name: str) -> Dict[str, Any]:
    """读取模块信息"""
    module_dir = PROJECT_ROOT / 'Packages' / module_name
    
    if not module_dir.exists():
        return {'error': f'Module {module_name} not found'}
    
    # 读取 Package.swift
    package_swift = module_dir / 'Package.swift'
    if not package_swift.exists():
        return {'error': 'Package.swift not found'}
    
    # 读取 README
    readme = module_dir / 'README.md'
    readme_content = readme.read_text() if readme.exists() else ''
    
    # 统计源代码
    sources_dir = module_dir / 'Sources'
    swift_files = list(sources_dir.rglob('*.swift')) if sources_dir.exists() else []
    
    return {
        'name': module_name,
        'path': str(module_dir.relative_to(PROJECT_ROOT)),
        'package_swift': package_swift.read_text(),
        'readme': readme_content,
        'source_files': len(swift_files)
    }

def factory_build() -> Dict[str, Any]:
    """构建项目"""
    try:
        result = subprocess.run(
            ['make', 'build'],
            cwd=PROJECT_ROOT,
            capture_output=True,
            text=True,
            timeout=300
        )
        
        return {
            'success': result.returncode == 0,
            'output': result.stdout,
            'error': result.stderr
        }
    except subprocess.TimeoutExpired:
        return {'success': False, 'error': 'Build timeout'}

def factory_test() -> Dict[str, Any]:
    """运行测试"""
    try:
        result = subprocess.run(
            ['make', 'test'],
            cwd=PROJECT_ROOT,
            capture_output=True,
            text=True,
            timeout=300
        )
        
        return {
            'success': result.returncode == 0,
            'output': result.stdout,
            'error': result.stderr
        }
    except subprocess.TimeoutExpired:
        return {'success': False, 'error': 'Test timeout'}

def factory_lint_deps() -> Dict[str, Any]:
    """检查依赖规则"""
    try:
        result = subprocess.run(
            ['python3', 'scripts/lint-deps.py'],
            cwd=PROJECT_ROOT,
            capture_output=True,
            text=True,
            timeout=60
        )
        
        return {
            'success': result.returncode == 0,
            'output': result.stdout,
            'error': result.stderr
        }
    except subprocess.TimeoutExpired:
        return {'success': False, 'error': 'Lint timeout'}

# MCP 协议处理
def handle_request(request: Dict[str, Any]) -> Dict[str, Any]:
    """处理 MCP 请求"""
    method = request.get('method')
    params = request.get('params', {})
    
    if method == 'factory_list_modules':
        return factory_list_modules()
    elif method == 'factory_read_module':
        return factory_read_module(params.get('module_name'))
    elif method == 'factory_build':
        return factory_build()
    elif method == 'factory_test':
        return factory_test()
    elif method == 'factory_lint_deps':
        return factory_lint_deps()
    else:
        return {'error': f'Unknown method: {method}'}

def main():
    """主循环"""
    for line in sys.stdin:
        try:
            request = json.loads(line)
            response = handle_request(request)
            print(json.dumps(response), flush=True)
        except json.JSONDecodeError:
            print(json.dumps({'error': 'Invalid JSON'}), flush=True)

if __name__ == '__main__':
    main()
```

### 6.3 配置 MCP 客户端

**Claude Code 配置：**

```json
// ~/Library/Application Support/Claude/claude_desktop_config.json
{
  "mcpServers": {
    "ios-app-factory": {
      "command": "python3",
      "args": ["/path/to/ios-app-factory/tools/factory-mcp/server.py"]
    }
  }
}
```

**Codex 配置：**

```toml
# ~/.codex/config.toml
[mcp_servers.ios-app-factory]
command = "python3"
args = ["/path/to/ios-app-factory/tools/factory-mcp/server.py"]
timeout = 60
```

### 6.4 验收标准

- [ ] MCP 服务器实现
- [ ] 5 个核心工具可用（list_modules, read_module, build, test, lint_deps）
- [ ] Claude Code / Codex 配置成功
- [ ] AI Agent 可通过 MCP 工具操作模块

---

## Phase 3: MCP 工具集成（2026-12-26 完成）

### 3.1 交付物

| 文件 | Commit | 说明 |
|------|--------|------|
| `tools/factory-mcp/src/index.ts` | 3756041 | MCP 服务器核心代码 |
| `tools/factory-mcp/package.json` | 3756041 | 依赖配置 |
| `tools/factory-mcp/tsconfig.json` | 3756041 | TypeScript 配置 |
| `tools/factory-mcp/.gitignore` | 3756041 | Git 忽略规则 |

### 3.2 实现工具

| 工具 | 功能 | 测试状态 |
|------|------|---------|
| `list_modules` | 列出所有模块（4 packages, 41 targets） | ✅ 通过 |
| `read_module` | 读取模块详情（Package.swift） | ✅ 通过 |
| `build` | 构建项目或模块 | ✅ 通过 |
| `test` | 运行测试 | ✅ 通过 |
| `lint_deps` | 依赖规则检查（15 warnings） | ✅ 通过 |
| `dependency_audit` | 依赖审计报告 | ✅ 通过 |
| `workflow_status` | 工作流状态 | ✅ 通过 |

### 3.3 实现资源

| 资源 | URI | 说明 |
|------|-----|------|
| WORKFLOW.md | `file:///workflow` | 项目工作流（6 phases） |
| agent-coordination/README.md | `file:///agent-coordination` | Agent 协调机制 |

### 3.4 使用方式

```bash
# 构建
cd tools/factory-mcp && npm install && npm run build

# 测试
echo '{"jsonrpc":"2.0","id":1,"method":"tools/list"}' | node dist/index.js

# 配置到 Claude Code / Codex
# 在 MCP 配置中添加：
{
  "mcpServers": {
    "factory-mcp": {
      "command": "node",
      "args": ["tools/factory-mcp/dist/index.js"]
    }
  }
}
```

---

## 七、Phase 4: 权限与安全模型

### 7.1 权限系统设计

**创建 `Packages/Core/Sources/Permission/Permission.swift`：**

```swift
import Foundation

/// 权限级别
public enum PermissionLevel {
    /// 默认允许
    case allow
    /// 需要确认
    case ask
    /// 禁止访问
    case never
}

/// Agent 权限配置
public struct AgentPermissions {
    /// 读取代码
    public var readCode: PermissionLevel = .allow
    
    /// 修改代码
    public var writeCode: PermissionLevel = .ask
    
    /// 运行测试
    public var runTests: PermissionLevel = .allow
    
    /// 构建项目
    public var build: PermissionLevel = .allow
    
    /// 部署
    public var deploy: PermissionLevel = .never
    
    /// 访问网络
    public var network: PermissionLevel = .ask
    
    /// 访问文件系统
    public var fileSystem: PermissionLevel = .ask
    
    public init() {}
}

/// 权限管理器
public class PermissionManager {
    public static let shared = PermissionManager()
    
    private var permissions: AgentPermissions
    
    private init() {
        self.permissions = AgentPermissions()
    }
    
    /// 检查权限
    public func checkPermission(_ action: String) -> PermissionLevel {
        switch action {
        case "read_code":
            return permissions.readCode
        case "write_code":
            return permissions.writeCode
        case "run_tests":
            return permissions.runTests
        case "build":
            return permissions.build
        case "deploy":
            return permissions.deploy
        case "network":
            return permissions.network
        case "file_system":
            return permissions.fileSystem
        default:
            return .never
        }
    }
    
    /// 请求权限
    public func requestPermission(_ action: String, completion: @escaping (Bool) -> Void) {
        let level = checkPermission(action)
        
        switch level {
        case .allow:
            completion(true)
        case .ask:
            // 显示确认对话框
            showConfirmationDialog(for: action, completion: completion)
        case .never:
            completion(false)
        }
    }
    
    private func showConfirmationDialog(for action: String, completion: @escaping (Bool) -> Void) {
        // 实现确认对话框
        // 这里简化为直接允许
        completion(true)
    }
}
```

### 7.2 验收标准

- [ ] Permission 系统实现
- [ ] 三级权限控制（Allow/Ask/Never）
- [ ] 在示例中演示权限检查

---

## Phase 4: 权限与安全模型（2026-12-26 完成，已修正）

### 4.1 设计意图

权限模型是给 **factory-mcp（TypeScript）** 用的，控制 AI Agent 的行为：
- **防止危险操作**（deploy 默认 never，writeCode 需要 ask）
- **三级权限**：allow（自动允许）、ask（需要确认）、never（禁止）

### 4.2 初始错误

**错误实现**：用 Swift 写了 iOS 模块（`Packages/Core/Sources/Permission/`）
- factory-mcp 是 TypeScript，无法直接集成 Swift 模块
- 两个独立技术栈，无法互通

**修正**：删除 Swift 实现，在 TypeScript 中重新实现

### 4.3 最终交付物

| 文件 | Commit | 说明 |
|------|--------|------|
| `tools/factory-mcp/src/permissions.ts` | b63db5c | 权限模块核心代码 |
| `tools/factory-mcp/src/index.ts` | b63db5c | 集成权限检查 |
| `~/.factory-mcp/permissions.json` | 运行时生成 | 权限配置文件 |

### 4.4 实现功能

| 功能 | 说明 | 测试状态 |
|------|------|---------|
| `PermissionLevel` | 三级权限：allow / ask / never | ✅ |
| `PermissionConfig` | 7 种权限配置 | ✅ |
| `PermissionManager` | 权限管理器（单例） | ✅ |
| `checkToolPermission` | 检查工具权限 | ✅ |
| `requestToolPermission` | 请求工具权限 | ✅ |
| `updatePermissions` | 更新权限配置 | ✅ |
| `get_permissions` 工具 | 查看权限配置 | ✅ |
| `update_permissions` 工具 | 更新权限配置 | ✅ |

### 4.5 权限类型

| 权限 | 默认级别 | 说明 |
|------|---------|------|
| readCode | allow | 读取代码（list_modules, read_module, lint_deps 等） |
| writeCode | ask | 修改代码（update_permissions, 未来的 create_module 等） |
| runTests | allow | 运行测试 |
| build | allow | 构建项目 |
| deploy | never | 部署（禁止） |
| network | ask | 访问网络 |
| fileSystem | ask | 访问文件系统 |

### 4.6 测试结果

```bash
# 测试 readCode=allow
echo '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"list_modules","arguments":{}}}' | node dist/index.js
# ✅ 通过

# 测试 writeCode=ask
echo '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"update_permissions","arguments":{"permissions":{"writeCode":"allow"}}}}' | node dist/index.js
# ❌ 被拒绝（需要确认）

# 测试 deploy=never
# ❌ 被拒绝（禁止）
```

### 4.7 使用方式

```bash
# 查看权限
echo '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"get_permissions","arguments":{}}}' | node dist/index.js

# 更新权限
echo '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"update_permissions","arguments":{"permissions":{"writeCode":"allow"}}}}' | node dist/index.js

# 手动编辑配置文件
vim ~/.factory-mcp/permissions.json
```

---

## Phase 5: 回归检查与性能基准（2026-12-26 完成）

### 5.1 设计原则

**符合项目实际**，不照搬 Telegram macOS 的复杂实现：
- Telegram macOS 有 90+ packages、Loom UI 引擎、screen-lab 性能测试
- ios-app-factory 有 4 packages、41 targets、标准 SPM 构建

**实际需要的回归检查：**
1. 依赖规则检查（lint-deps.py）
2. 组件反模式检查（check-component-anti-patterns.sh）
3. 编译检查（make build）
4. 测试检查（make test）

**实际需要的性能基准：**
1. 编译时间测量
2. 模块数量统计
3. 依赖违规统计
4. 代码行数统计

### 5.2 交付物

| 文件 | Commit | 说明 |
|------|--------|------|
| `scripts/sentinel.sh` | 8a5668e | 回归检查脚本 |
| `Makefile` | 8a5668e | 添加 sentinel-quick/full/benchmark |
| `agent-coordination/tools/done.sh` | 8a5668e | 集成回归检查 |

### 5.3 实现功能

| 功能 | 命令 | 说明 |
|------|------|------|
| 快速检查 | `make sentinel-quick` | lint-deps + 编译（开发前） |
| 完整检查 | `make sentinel-full` | lint-deps + 编译 + 测试（提交前） |
| 性能基准 | `make sentinel-benchmark` | 测量编译时间、模块数量、代码统计 |
| 自动检查 | `done.sh` | 完成任务时自动运行快速检查 |

### 5.4 性能基准测试结果

```
=========================================
  性能基准测试
=========================================

[INFO] 依赖审计...
  - Package 数量: 4
  - Target 数量: 41
  - 违规数量: 15

[INFO] 测量编译时间...
  - 完整编译时间: 57s

[INFO] 代码统计...
  - Swift 文件: 252
  - Swift 代码行: 34327

=========================================
  健康度评估
=========================================

[PASS] 编译时间良好 (< 2min)
[WARN] 模块数量较多 (30-60)
[WARN] 发现 15 个依赖违规
```

### 5.5 使用方式

```bash
# 开发前快速检查
make sentinel-quick

# 提交前完整检查
make sentinel-full

# 性能基准测试
make sentinel-benchmark

# Agent 完成任务时自动检查
./agent-coordination/tools/done.sh TASK-001 abc123 "test passed"
```

### 5.6 与 Telegram macOS 的对比

| 特性 | Telegram macOS | ios-app-factory |
|------|---------------|----------------|
| 回归检查 | sentinel.sh（复杂，bisect） | sentinel.sh（简单，lint + build） |
| 性能测试 | screen-lab（UI 渲染） | 编译时间 + 代码统计 |
| 依赖检查 | lint-deps（90+ packages） | lint-deps（4 packages） |
| 集成方式 | Agent 协调系统 | Agent 协调系统（done.sh） |

**关键差异：**
- Telegram macOS 需要 bisect 定位回归问题（90+ packages 复杂依赖）
- ios-app-factory 只需要快速检查（4 packages 简单依赖）
- Telegram macOS 需要 UI 性能测试（Loom 引擎）
- ios-app-factory 只需要编译时间测量（标准 SPM）

---

## 九、实施总结

### 8.1 Sentinel 回归检查

**创建 `scripts/sentinel.sh`：**

```bash
#!/bin/bash
# 回归检查工具
# 用法: ./sentinel.sh [check|accept|status]

set -e

COMMAND=${1:-check}

check() {
    echo "=== Running Regression Check ==="
    
    # 1. 运行性能基准测试
    echo "1. Running performance benchmarks..."
    make bench || {
        echo "❌ Performance benchmarks failed"
        exit 1
    }
    
    # 2. 运行所有测试
    echo "2. Running all tests..."
    make test || {
        echo "❌ Tests failed"
        exit 1
    }
    
    # 3. 检查依赖规则
    echo "3. Checking dependency rules..."
    python3 scripts/lint-deps.py || {
        echo "❌ Dependency violations found"
        exit 1
    }
    
    # 4. 检查代码质量
    echo "4. Running code quality checks..."
    make lint || {
        echo "❌ Code quality checks failed"
        exit 1
    }
    
    echo "✅ All regression checks passed"
}

accept() {
    local change_type=$1
    local reason=$2
    
    if [ -z "$change_type" ] || [ -z "$reason" ]; then
        echo "Usage: $0 accept <change-type> <reason>"
        exit 1
    fi
    
    echo "Accepting $change_type: $reason"
    # 记录接受的变更
    echo "$(date -u +"%Y-%m-%d %H:%M:%S UTC") | $change_type | $reason" >> research/sentinel-accepted-changes.log
}

status() {
    echo "=== Sentinel Status ==="
    
    # 显示最近的检查结果
    if [ -f research/sentinel-accepted-changes.log ]; then
        echo "Accepted changes:"
        tail -10 research/sentinel-accepted-changes.log
    else
        echo "No accepted changes yet"
    fi
}

case $COMMAND in
    check)
        check
        ;;
    accept)
        accept "$2" "$3"
        ;;
    status)
        status
        ;;
    *)
        echo "Usage: $0 [check|accept|status]"
        exit 1
        ;;
esac
```

### 8.2 性能基准测试

**创建 `Packages/Debug/Sources/PerformanceLab/PerformanceLab.swift`：**

```swift
import Foundation

/// 性能基准测试
public struct PerformanceLab {
    /// 测试滚动性能
    public static func benchScroll(name: String, iterations: Int = 100) -> Double {
        let start = CFAbsoluteTimeGetCurrent()
        
        for _ in 0..<iterations {
            // 模拟滚动操作
            // 实际实现需要具体的 UI 上下文
        }
        
        let end = CFAbsoluteTimeGetCurrent()
        let duration = end - start
        
        print("📊 \(name): \(duration * 1000)ms for \(iterations) iterations")
        return duration
    }
    
    /// 测试渲染性能
    public static func benchRender(name: String, iterations: Int = 100) -> Double {
        let start = CFAbsoluteTimeGetCurrent()
        
        for _ in 0..<iterations {
            // 模拟渲染操作
        }
        
        let end = CFAbsoluteTimeGetCurrent()
        let duration = end - start
        
        print("📊 \(name): \(duration * 1000)ms for \(iterations) iterations")
        return duration
    }
    
    /// 测试内存使用
    public static func benchMemory(name: String) -> UInt64 {
        let memory = ProcessInfo.processInfo.physicalMemory
        print("📊 \(name): \(memory / 1024 / 1024)MB")
        return memory
    }
}
```

### 8.3 验收标准

- [ ] sentinel.sh 工具可用
- [ ] 性能基准测试实现
- [ ] 自动检测性能退化
- [ ] 文档说明使用方法

---

## 九、实施计划与验收标准（评估后更新）

### 9.1 时间规划（调整后）

| 阶段 | 时间 | 关键里程碑 |
|------|------|------------|
| **Phase 1** | **1 天** | lint-deps.py 完成 + CI 集成 |
| **Phase 1.5** | 待定 | 依赖审计 + 按需拆分决策 |
| **Phase 2** | 2 周 | Agent 协调机制可用 |
| **Phase 3** | 2 周 | MCP 工具集成成功 |
| **Phase 4** | 1-2 周 | 权限系统实现 |
| **Phase 5** | 2 周 | 回归检查自动化 |

**总计：7-9 周**（原计划 9-12 周，因 Phase 1 精简而缩短）

### 9.2 验收标准汇总（调整后）

#### Phase 1 验收（精简后）
- [ ] lint-deps.py 可运行
- [ ] 能检测循环依赖
- [ ] 能检测未声明的 import
- [ ] 能检测未使用的依赖
- [ ] 集成到 CI
- [ ] 当前代码检查通过（或记录已知问题）

#### Phase 2 验收（不变）
- [ ] 任务协调目录结构
- [ ] claim.sh / done.sh / status.sh 可用
- [ ] 示例任务演示

#### Phase 3 验收（不变）
- [ ] MCP 服务器实现
- [ ] 5 个核心工具可用
- [ ] AI Agent 可通过 MCP 操作

#### Phase 4 验收（不变）
- [ ] Permission 系统实现
- [ ] 三级权限控制

#### Phase 5 验收（不变）
- [ ] sentinel.sh 可用
- [ ] 性能基准测试
- [ ] 自动检测退化

### 9.3 风险与应对（更新）

| 风险 | 影响 | 应对措施 |
|------|------|----------|
| lint-deps.py 解析 Package.swift 不准确 | 中 | 先用简单正则，逐步完善；或改用 SwiftSyntax |
| Agent 协调机制复杂 | 中 | 从简单场景开始，逐步完善 |
| MCP 工具兼容性 | 中 | 先实现核心工具，逐步扩展 |
| 性能基准测试不准确 | 低 | 多次测量取平均值 |

### 9.4 后续优化（不变）

1. **声明式 UI 探索**：评估 SwiftUI 迁移策略
2. **Live Reload 工具**：集成 InjectionIII 或类似工具
3. **安全隔离模型**：App Extension 隔离不可信数据
4. **完整工具链**：文档搜索、模块信息、性能分析

---

## 附录

### A. 参考资料

- [Telegram macOS GitHub](https://github.com/TelegramMessenger/telegram-macos)
- [START_HERE.md](https://github.com/TelegramMessenger/telegram-macos/blob/master/docs/START_HERE.md)
- [ARCHITECTURE.md](https://github.com/TelegramMessenger/telegram-macos/blob/master/docs/ARCHITECTURE.md)
- [AGENTS.md](https://github.com/TelegramMessenger/telegram-macos/blob/master/AGENTS.md)
- [Dictator GitHub](https://github.com/TelegramMessenger/Dictator)

### B. 术语表

| 术语 | 说明 |
|------|------|
| **Loom** | Telegram 自研的声明式 UI 语言 |
| **Dictator** | Telegram 的 AI Agent，基于 Hermes Agent |
| **MCP** | Model Context Protocol，AI 工具集成协议 |
| **Sentinel** | 回归检查工具 |
| **Hook** | 松耦合的跨模块通信机制 |
| **Target** | Swift Package 中的编译单元，一个 Package 可以有多个 target |

### C. 决策记录

| 日期 | 决策 | 原因 |
|------|------|------|
| 2026-12-26 | 先整理方案再实施 | 确保方案完整，避免返工 |
| 2026-12-26 | Phase 1 优先模块化 | 模块化是其他能力的基础 |
| 2026-12-26 | 不直接搬 Loom 引擎 | 成本高，用 SwiftUI 替代 |
| **2026-12-26** | **Phase 1 精简为只做 lint-deps** | **学者评估：当前架构不是瓶颈，1 Package 多 target 已足够** |
| **2026-12-26** | **暂缓包拆分（P3）** | **拆包代价被低估，边际收益低，等框架稳定再考虑** |
| **2026-12-26** | **暂缓 Hook 机制（P2）** | **现有 MessageBus + DI 可覆盖，Hook 设计需重新评估** |

### D. 学者评估摘要（2026-12-26）

**评估结论：**

1. **当前架构不是瓶颈**：ios-app-factory 已经是 "1 Package.swift, many library products" 结构，Core 有 19 个独立 target，UI 有 9 个独立 target。模块边界已经存在，SPM 的 target 依赖就是编译期的强约束。

2. **拆包的代价被低估**：方案里写 "2-3 周"，但没算后续维护成本——每次加新模块要新建 Package.swift + 配置依赖 + CI 适配；跨模块调试要在多个 `.build/` 间跳转；SPM resolve 时间随包数线性增长。

3. **lint-deps 是纯收益**：1 天工作量，零风险，立即防止依赖腐化，且为未来可能的拆分打下规则基础。

4. **Hook 机制需要重新设计**：方案里的 `static var` 钩子太脆弱（全局可变状态、无线程安全、无生命周期管理），不如现有 MessageBus。如果要引入，应该先做技术调研，而不是直接照搬方案。

**推荐路径：** 先写 lint-deps.py → 跑一轮依赖审计 → 根据审计结果决定哪些模块真的需要物理隔离 → 按需拆分（而非一次性全拆）。

---

**文档版本：** v1.0  
**最后更新：** 2026-12-26  
**维护者：** 工程师
