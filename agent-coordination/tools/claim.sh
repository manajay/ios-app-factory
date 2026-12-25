#!/bin/bash
# 认领任务
# 用法: ./claim.sh <task-id> <agent-name>

set -e

TASK_ID=$1
AGENT_NAME=$2

if [ -z "$TASK_ID" ] || [ -z "$AGENT_NAME" ]; then
    echo "Usage: $0 <task-id> <agent-name>"
    echo "Example: $0 S-001 Atlas-1"
    exit 1
fi

# 获取脚本所在目录
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COORD_DIR="$(dirname "$SCRIPT_DIR")"
CLAIM_DIR="$COORD_DIR/claims"

mkdir -p "$CLAIM_DIR"

CLAIM_FILE="$CLAIM_DIR/$TASK_ID.md"

if [ -f "$CLAIM_FILE" ]; then
    echo "❌ Task $TASK_ID already claimed"
    echo ""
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
echo "Claim file: $CLAIM_FILE"
