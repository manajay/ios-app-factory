#!/bin/bash
# 查看所有任务状态

# 获取脚本所在目录
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COORD_DIR="$(dirname "$SCRIPT_DIR")"
CLAIM_DIR="$COORD_DIR/claims"

if [ ! -d "$CLAIM_DIR" ] || [ -z "$(ls -A "$CLAIM_DIR" 2>/dev/null)" ]; then
    echo "No claims found"
    exit 0
fi

echo "=== Task Status ==="
echo ""
printf "%-10s | %-15s | %-15s\n" "Task ID" "Agent" "Status"
echo "-----------|-----------------|-----------------"

for claim_file in "$CLAIM_DIR"/*.md; do
    if [ -f "$claim_file" ]; then
        task_id=$(basename "$claim_file" .md)
        agent=$(grep "Agent:" "$claim_file" | head -1 | sed 's/.*Agent:\*\* *//' | sed 's/ *$//')
        status=$(grep "Status:" "$claim_file" | head -1 | sed 's/.*Status:\*\* *//' | sed 's/ *$//')
        
        printf "%-10s | %-15s | %-15s\n" "$task_id" "$agent" "$status"
    fi
done

echo ""
echo "Total: $(ls -1 "$CLAIM_DIR"/*.md 2>/dev/null | wc -l | xargs) tasks"
