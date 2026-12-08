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
PERM_ERR="$(api_error_message "$CURRENT")"
if [ -n "$PERM_ERR" ]; then
    echo "警告: 读不到 Actions 权限设置（GitHub 返回: $PERM_ERR）" >&2
    echo "       该接口需要 Administration(write)；可先在网页上确认 Actions 已启用，详见 docs/RELEASING.md" >&2
else
    echo "$CURRENT"
    ENABLED="$(echo "$CURRENT" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("enabled", False))' 2>/dev/null || echo unknown)"
    if [ "$ENABLED" = "True" ]; then
        echo "Actions 已是启用状态，跳过设置"
    else
        echo "== 启用 Actions（allowed_actions=all）=="
        PUT_RESP="$(api PUT "/repos/$REPO_SLUG/actions/permissions" '{"enabled":true,"allowed_actions":"all"}')"
        PUT_ERR="$(api_error_message "$PUT_RESP")"
        if [ -n "$PUT_ERR" ]; then
            echo "启用失败: $PUT_ERR" >&2
            echo "  token 需要 Administration(write)（经典 PAT 用 repo），详见 docs/RELEASING.md" >&2
            exit 1
        fi
        echo "已提交启用请求"
    fi
fi

echo "== 重新获取 workflow 列表 =="
WORKFLOWS="$(api GET "/repos/$REPO_SLUG/actions/workflows")"
WF_ERR="$(api_error_message "$WORKFLOWS")"
if [ -n "$WF_ERR" ]; then
    echo "错误: 读不到 workflow 列表（GitHub 返回: $WF_ERR）" >&2
    echo "  列 workflow 需要 Actions(Read)；细粒度 PAT 请勾选 “Actions: Read and write”，经典 PAT 用 repo + workflow" >&2
    echo "  网页确认: https://github.com/$REPO_SLUG/actions" >&2
    exit 1
fi

echo "$WORKFLOWS" | python3 -c '
import json
import sys

data = json.load(sys.stdin)
items = data.get("workflows", [])
print("workflows 数量:", data.get("total_count", len(items)))
for wf in items:
    print("  -", wf.get("name"), wf.get("path"), "state=", wf.get("state"))
'

WF_COUNT="$(echo "$WORKFLOWS" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("total_count", 0))' 2>/dev/null || echo 0)"

if [ "$WF_COUNT" = "0" ]; then
    echo "提示: 列表为空。若分支上确实有 .github/workflows，通常是 token 缺 Actions 权限" >&2
    echo "      （此时 GitHub 返回空列表而不是报错）。细粒度 PAT 勾选 “Actions: Read and write”，" >&2
    echo "      经典 PAT 勾选 repo + workflow；改完 token 权限后重跑本脚本。" >&2
fi

if [ "$DISPATCH" -eq 1 ]; then
    echo "== 触发 $WORKFLOW_FILE（ref=$REF）=="
    RESP="$(api POST "/repos/$REPO_SLUG/actions/workflows/$WORKFLOW_FILE/dispatches" \
        "{\"ref\":\"$REF\"}")"
    ERR="$(api_error_message "$RESP")"
    if [ -n "$ERR" ]; then
        echo "触发失败: $ERR" >&2
        case "$ERR" in
            *"not accessible"*|*"Resource not accessible"*)
                echo "  原因: token 缺少 Actions 权限。细粒度 PAT 勾选 “Actions: Read and write”，经典 PAT 勾选 repo + workflow" >&2
                ;;
            *"Not Found"*)
                echo "  原因: 该 ref 上没有 .github/workflows/$WORKFLOW_FILE，或 Actions 已关闭" >&2
                ;;
        esac
        echo "  也可在网页手动触发: https://github.com/$REPO_SLUG/actions/workflows/$WORKFLOW_FILE" >&2
        exit 1
    fi
    echo "已提交触发请求，运行记录见："
    echo "  https://github.com/$REPO_SLUG/actions/workflows/$WORKFLOW_FILE"
fi
