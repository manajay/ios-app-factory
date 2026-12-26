#!/bin/bash
# Sentinel - 本地回归检查脚本
# 用于开发前/开发后验证代码质量

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 日志函数
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[PASS]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[FAIL]${NC} $1"
}

# 使用帮助
usage() {
    cat << EOF
用法: $0 [选项]

选项:
    --quick         快速检查（lint-deps + 编译）
    --full          完整检查（lint-deps + 编译 + 测试）
    --lint-only     仅 lint 检查
    --build-only    仅编译检查
    --test-only     仅测试检查
    --benchmark     性能基准测试
    -h, --help      显示帮助

示例:
    $0 --quick          # 开发前快速检查
    $0 --full           # 提交前完整检查
    $0 --benchmark      # 性能基准测试

EOF
}

# 检查依赖规则
check_lint_deps() {
    log_info "检查依赖规则..."
    cd "$PROJECT_ROOT"
    
    if python3 scripts/lint-deps.py > /dev/null 2>&1; then
        log_success "依赖规则检查通过"
        return 0
    else
        log_error "依赖规则检查失败"
        python3 scripts/lint-deps.py
        return 1
    fi
}

# 检查组件反模式
check_component_patterns() {
    log_info "检查组件反模式..."
    cd "$PROJECT_ROOT"
    
    if bash scripts/check-component-anti-patterns.sh > /dev/null 2>&1; then
        log_success "组件反模式检查通过"
        return 0
    else
        log_warn "组件反模式检查有警告"
        bash scripts/check-component-anti-patterns.sh
        return 0  # 警告不阻断
    fi
}

# 编译检查
check_build() {
    log_info "编译检查..."
    cd "$PROJECT_ROOT"
    
    local start_time=$(date +%s)
    
    if make build > /dev/null 2>&1; then
        local end_time=$(date +%s)
        local duration=$((end_time - start_time))
        log_success "编译通过 (${duration}s)"
        return 0
    else
        log_error "编译失败"
        make build
        return 1
    fi
}

# 测试检查
check_test() {
    log_info "测试检查..."
    cd "$PROJECT_ROOT"
    
    local start_time=$(date +%s)
    
    if make test > /dev/null 2>&1; then
        local end_time=$(date +%s)
        local duration=$((end_time - start_time))
        log_success "测试通过 (${duration}s)"
        return 0
    else
        log_error "测试失败"
        make test
        return 1
    fi
}

# 性能基准测试
run_benchmark() {
    log_info "运行性能基准测试..."
    cd "$PROJECT_ROOT"
    
    echo ""
    echo "========================================="
    echo "  性能基准测试"
    echo "========================================="
    echo ""
    
    # 1. 依赖审计
    log_info "依赖审计..."
    python3 scripts/lint-deps.py --json > /tmp/lint-deps.json 2>&1
    
    local packages=$(python3 -c "import json; print(json.load(open('/tmp/lint-deps.json'))['stats']['packages'])" 2>/dev/null || echo "N/A")
    local targets=$(python3 -c "import json; print(json.load(open('/tmp/lint-deps.json'))['stats']['targets'])" 2>/dev/null || echo "N/A")
    local violations=$(python3 -c "import json; print(len(json.load(open('/tmp/lint-deps.json'))['violations']))" 2>/dev/null || echo "N/A")
    
    echo "  - Package 数量: $packages"
    echo "  - Target 数量: $targets"
    echo "  - 违规数量: $violations"
    echo ""
    
    # 2. 编译时间
    log_info "测量编译时间..."
    make clean > /dev/null 2>&1
    
    local start_time=$(date +%s)
    make build > /dev/null 2>&1
    local end_time=$(date +%s)
    local build_duration=$((end_time - start_time))
    
    echo "  - 完整编译时间: ${build_duration}s"
    echo ""
    
    # 3. 代码统计
    log_info "代码统计..."
    local swift_files=$(find Packages -name "*.swift" -not -path "*/.build/*" -not -path "*/build/*" | wc -l | xargs)
    local swift_lines=$(find Packages -name "*.swift" -not -path "*/.build/*" -not -path "*/build/*" -exec wc -l {} + 2>/dev/null | tail -1 | awk '{print $1}')
    
    echo "  - Swift 文件: $swift_files"
    echo "  - Swift 代码行: $swift_lines"
    echo ""
    
    # 4. 健康度评估
    echo "========================================="
    echo "  健康度评估"
    echo "========================================="
    echo ""
    
    if [ "$build_duration" -lt 120 ]; then
        log_success "编译时间良好 (< 2min)"
    elif [ "$build_duration" -lt 300 ]; then
        log_warn "编译时间一般 (2-5min)"
    else
        log_error "编译时间过长 (> 5min)"
    fi
    
    if [ "$targets" != "N/A" ] && [ "$targets" -lt 30 ]; then
        log_success "模块数量合理 (< 30)"
    elif [ "$targets" != "N/A" ] && [ "$targets" -lt 60 ]; then
        log_warn "模块数量较多 (30-60)"
    elif [ "$targets" != "N/A" ]; then
        log_error "模块数量过多 (> 60)，考虑拆分"
    fi
    
    if [ "$violations" != "N/A" ] && [ "$violations" -eq 0 ]; then
        log_success "无依赖违规"
    elif [ "$violations" != "N/A" ]; then
        log_warn "发现 $violations 个依赖违规"
    fi
    
    echo ""
    echo "基准测试完成"
}

# 快速检查
quick_check() {
    echo ""
    echo "========================================="
    echo "  快速检查 (lint-deps + 编译)"
    echo "========================================="
    echo ""
    
    local failed=0
    
    check_lint_deps || failed=1
    check_component_patterns || true  # 警告不阻断
    check_build || failed=1
    
    echo ""
    if [ $failed -eq 0 ]; then
        log_success "快速检查通过 ✅"
        return 0
    else
        log_error "快速检查失败 ❌"
        return 1
    fi
}

# 完整检查
full_check() {
    echo ""
    echo "========================================="
    echo "  完整检查 (lint-deps + 编译 + 测试)"
    echo "========================================="
    echo ""
    
    local failed=0
    
    check_lint_deps || failed=1
    check_component_patterns || true
    check_build || failed=1
    check_test || failed=1
    
    echo ""
    if [ $failed -eq 0 ]; then
        log_success "完整检查通过 ✅"
        return 0
    else
        log_error "完整检查失败 ❌"
        return 1
    fi
}

# 主函数
main() {
    if [ $# -eq 0 ]; then
        usage
        exit 0
    fi
    
    case "$1" in
        --quick)
            quick_check
            ;;
        --full)
            full_check
            ;;
        --lint-only)
            check_lint_deps
            check_component_patterns
            ;;
        --build-only)
            check_build
            ;;
        --test-only)
            check_test
            ;;
        --benchmark)
            run_benchmark
            ;;
        -h|--help)
            usage
            ;;
        *)
            log_error "未知选项: $1"
            usage
            exit 1
            ;;
    esac
}

main "$@"
