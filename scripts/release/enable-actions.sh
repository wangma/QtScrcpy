#!/bin/bash
# 启用仓库的 GitHub Actions，并（可选）手动触发一次 Ubuntu 构建
#
# 用法：
#   bash scripts/release/enable-actions.sh            # 仅启用
#   bash scripts/release/enable-actions.sh --dispatch # 启用并触发 Ubuntu workflow
#
# 需要的权限（官方文档核实）：
#   PUT /repos/{owner}/{repo}/actions/permissions -> 细粒度 Administration(write)；经典 PAT 用 repo
#   触发 workflow（本脚本用 UI 等价的手动触发）-> 在 Actions 页面点 Run workflow 亦可
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DISPATCH=0
[ "${1:-}" = "--dispatch" ] && DISPATCH=1
REF="${REF:-camera-dev}"
WORKFLOW_FILE="ubuntu.yml"

# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"

resolve_github_token || exit 1
verify_github_auth || exit 1

echo "== 当前 Actions 权限 =="
CURRENT="$(api GET "/repos/$REPO_SLUG/actions/permissions")"
echo "$CURRENT"

ENABLED="$(echo "$CURRENT" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("enabled", False))' 2>/dev/null || echo unknown)"
if [ "$ENABLED" = "True" ]; then
    echo "Actions 已是启用状态，跳过设置"
else
    echo "== 启用 Actions（allowed_actions=all）=="
    api PUT "/repos/$REPO_SLUG/actions/permissions" '{"enabled":true,"allowed_actions":"all"}'
    echo
fi

echo "== 重新获取 workflow 列表 =="
WORKFLOWS="$(api GET "/repos/$REPO_SLUG/actions/workflows")"
echo "$WORKFLOWS" | python3 -c '
import json
import sys

data = json.load(sys.stdin)
items = data.get("workflows", [])
print("workflows 数量:", data.get("total_count", len(items)))
for wf in items:
    print("  -", wf.get("name"), wf.get("path"), "state=", wf.get("state"))
'

if [ "$DISPATCH" -eq 1 ]; then
    echo "== 触发 $WORKFLOW_FILE（ref=$REF）=="
    api POST "/repos/$REPO_SLUG/actions/workflows/$WORKFLOW_FILE/dispatches" \
        "{\"ref\":\"$REF\"}"
    echo
    echo "已提交触发请求，运行记录见："
    echo "  https://github.com/$REPO_SLUG/actions/workflows/$WORKFLOW_FILE"
fi
