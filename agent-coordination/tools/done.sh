#!/bin/bash
# 完成任务
# 用法: ./done.sh <task-id> <commit-hash> <evidence>

set -e

TASK_ID=$1
COMMIT_HASH=$2
EVIDENCE=$3

if [ -z "$TASK_ID" ] || [ -z "$COMMIT_HASH" ] || [ -z "$EVIDENCE" ]; then
    echo "Usage: $0 <task-id> <commit-hash> <evidence>"
    echo "Example: $0 S-001 abc1234 \"tests passed, code reviewed\""
    exit 1
fi

# 获取脚本所在目录
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COORD_DIR="$(dirname "$SCRIPT_DIR")"
PROJECT_ROOT="$(dirname "$COORD_DIR")"
CLAIM_DIR="$COORD_DIR/claims"

CLAIM_FILE="$CLAIM_DIR/$TASK_ID.md"

if [ ! -f "$CLAIM_FILE" ]; then
    echo "❌ Task $TASK_ID not claimed"
    exit 1
fi

# 运行回归检查
echo "🔍 Running regression check..."
cd "$PROJECT_ROOT"
if ./scripts/sentinel.sh --quick > /tmp/sentinel-output.txt 2>&1; then
    echo "✅ Regression check passed"
else
    echo "❌ Regression check failed"
    cat /tmp/sentinel-output.txt
    exit 1
fi

# 更新任务状态
sed -i '' 's/- \[ \] Done/- [x] Done/' "$CLAIM_FILE"
sed -i '' 's/\*\*Status:\*\* In Progress/**Status:** Done/' "$CLAIM_FILE"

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
