#!/bin/bash
# CI 反模式检查脚本
# 检查 iOS 组件化架构中的三大反模式
#
# 三大反模式：
# 1. 胖接口：Interface 层包含完整 Entity → 改一个字段全量重编
# 2. 巨型 CommonKit：万物往一个底层库扔 → 动一行全工程重编
# 3. Interface 循环依赖：互相引用成环 → 编译报错
#
# 用法：
#   ./scripts/check-component-anti-patterns.sh [project_root]

# 不使用 set -e，因为 grep 找不到匹配时返回非零

PROJECT_ROOT="${1:-.}"
ERRORS=0

echo "🔍 检查 iOS 组件化反模式..."
echo ""

# ============================================================================
# 反模式 1: 胖接口检查
# ============================================================================
# Interface 层（Interface Targets）不应包含完整 Entity
# 应该只放最小 DTO 投影（如 UserSummary 只含 userID/nickname/avatarURL）

echo "📋 检查反模式 1: 胖接口..."

# 查找 Interface 模块中的 Entity 定义
# 约定：Interface 模块名包含 "Interface" 或 "API" 后缀
INTERFACE_DIRS=$(find "$PROJECT_ROOT" -type d \( -name "*Interface" -o -name "*API" \) 2>/dev/null | grep -v ".build" | grep -v "Pods")

for dir in $INTERFACE_DIRS; do
    if [ -d "$dir" ]; then
        # 检查是否包含完整的 Entity 类（包含多个属性的大 struct/class）
        # 简化检查：查找包含 "class.*Entity" 或 "struct.*Entity" 的文件
        ENTITY_FILES=$(grep -r "class.*Entity\|struct.*Entity" "$dir" --include="*.swift" 2>/dev/null || true)
        
        if [ -n "$ENTITY_FILES" ]; then
            echo "  ⚠️  发现胖接口风险: $dir"
            echo "      Interface 层不应包含完整 Entity，应使用最小 DTO 投影"
            echo "      问题文件:"
            echo "$ENTITY_FILES" | head -5 | sed 's/^/        /'
            ERRORS=$((ERRORS + 1))
        fi
    fi
done

if [ $ERRORS -eq 0 ]; then
    echo "  ✅ 未发现胖接口问题"
fi
echo ""

# ============================================================================
# 反模式 2: 巨型 CommonKit 检查
# ============================================================================
# 底层库不应过大，应按变更频率纵向切薄
# 检查标准：单个模块文件数 > 50 或代码行数 > 5000

echo "📋 检查反模式 2: 巨型 CommonKit..."

FOUNDATION_MODULES=$(find "$PROJECT_ROOT/Packages" -type d -maxdepth 2 2>/dev/null | grep -E "(Core|Foundation|Common|Base)")

for module_dir in $FOUNDATION_MODULES; do
    if [ -d "$module_dir/Sources" ]; then
        # 统计文件数
        FILE_COUNT=$(find "$module_dir/Sources" -name "*.swift" 2>/dev/null | wc -l | tr -d ' ')
        
        # 统计代码行数
        LINE_COUNT=$(find "$module_dir/Sources" -name "*.swift" -exec cat {} \; 2>/dev/null | wc -l | tr -d ' ')
        
        if [ "$FILE_COUNT" -gt 50 ] || [ "$LINE_COUNT" -gt 5000 ]; then
            echo "  ⚠️  发现巨型模块风险: $module_dir"
            echo "      文件数: $FILE_COUNT, 代码行数: $LINE_COUNT"
            echo "      建议按变更频率纵向切薄（CoreFoundation / DesignTokens / NetworkCore 分开）"
            ERRORS=$((ERRORS + 1))
        fi
    fi
done

if [ $ERRORS -eq 0 ]; then
    echo "  ✅ 未发现巨型模块问题"
fi
echo ""

# ============================================================================
# 反模式 3: Interface 循环依赖检查
# ============================================================================
# 检查模块间的 import 关系，确保是 DAG（有向无环图）
# 简化检查：查找互相 import 的模块对

echo "📋 检查反模式 3: Interface 循环依赖..."

# 创建临时文件存储 import 关系
TEMP_DIR=$(mktemp -d)
trap "rm -rf $TEMP_DIR" EXIT

# 提取所有模块的 import 关系
for package_dir in "$PROJECT_ROOT/Packages"/*; do
    if [ -d "$package_dir/Sources" ]; then
        module_name=$(basename "$package_dir")
        
        # 查找 import 语句（只检查项目内模块）
        grep -r "^import " "$package_dir/Sources" --include="*.swift" 2>/dev/null | \
            grep -v "import Foundation\|import UIKit\|import SwiftUI\|import Combine\|import XCTest" | \
            awk '{print $2}' | sort -u > "$TEMP_DIR/$module_name.imports" || true
    fi
done

# 检查循环依赖（A imports B 且 B imports A）
CIRCULAR_FOUND=0
for file_a in "$TEMP_DIR"/*.imports; do
    [ -f "$file_a" ] || continue
    module_a=$(basename "$file_a" .imports)
    
    for file_b in "$TEMP_DIR"/*.imports; do
        [ -f "$file_b" ] || continue
        module_b=$(basename "$file_b" .imports)
        
        if [ "$module_a" != "$module_b" ]; then
            # 检查 A 是否 import B
            if grep -qw "$module_b" "$file_a" 2>/dev/null; then
                # 检查 B 是否 import A
                if grep -qw "$module_a" "$file_b" 2>/dev/null; then
                    echo "  ⚠️  发现循环依赖: $module_a ↔ $module_b"
                    echo "      建议抽取 DomainPrimitives 或独立聚合模块，保证 DAG"
                    CIRCULAR_FOUND=1
                    ERRORS=$((ERRORS + 1))
                fi
            fi
        fi
    done
done

if [ $CIRCULAR_FOUND -eq 0 ]; then
    echo "  ✅ 未发现循环依赖"
fi
echo ""

# ============================================================================
# 额外检查: ServiceRegistry 使用规范
# ============================================================================

echo "📋 检查 ServiceRegistry 使用规范..."

# 检查是否正确处理 userScoped 服务的清理
LOGOUT_FILES=$(grep -r "onUserLogout\|clearUserScoped" "$PROJECT_ROOT" --include="*.swift" 2>/dev/null | wc -l | tr -d ' ')

if [ "$LOGOUT_FILES" -eq 0 ]; then
    echo "  ⚠️  未发现 userScoped 服务清理逻辑"
    echo "      用户登出时必须调用 AppAssembly.onUserLogout() 防止串号"
    ERRORS=$((ERRORS + 1))
else
    echo "  ✅ 已实现 userScoped 服务清理"
fi
echo ""

# ============================================================================
# 总结
# ============================================================================

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
if [ $ERRORS -eq 0 ]; then
    echo "✅ 所有检查通过！组件化架构健康"
    exit 0
else
    echo "❌ 发现 $ERRORS 个反模式问题"
    echo ""
    echo "📖 参考文档: docs/COMPONENT_ARCHITECTURE.md"
    exit 1
fi
