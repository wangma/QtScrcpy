#!/bin/bash
# 共享函数：解析 GitHub token、调用 REST API（被 create-github-release.sh / enable-actions.sh 引用）

REPO_SLUG="${REPO_SLUG:-wangma/QtScrcpy}"

# token 查找顺序（都不会打印 token 本身）：
#   1) 环境变量 GH_TOKEN
#   2) 环境变量 GH_TOKEN_FILE 指向的文件
#   3) ~/.config/qtcsrcpy/gh_token（推荐长期存放处，权限 600）
#   4) ~/.gh_token
resolve_github_token() {
    local candidate
    if [ -n "${GH_TOKEN:-}" ]; then
        return 0
    fi

    for candidate in "${GH_TOKEN_FILE:-}" \
                     "${XDG_CONFIG_HOME:-$HOME/.config}/qtcsrcpy/gh_token" \
                     "$HOME/.gh_token"; do
        [ -n "$candidate" ] && [ -f "$candidate" ] || continue
        local perms
        perms="$(stat -c '%a' "$candidate" 2>/dev/null || echo '???')"
        case "$perms" in
            600 | 400) ;;
            *)
                echo "警告: $candidate 权限为 $perms，建议执行 chmod 600 $candidate" >&2
                ;;
        esac
        GH_TOKEN="$(tr -d ' \t\r\n' < "$candidate")"
        [ -n "$GH_TOKEN" ] && return 0
    done

    cat >&2 <<'MSG'
错误: 没有找到 GitHub token。三选一：
  1) 临时：GH_TOKEN=ghp_xxx bash <本脚本>
  2) 长期（推荐）：mkdir -p ~/.config/qtcsrcpy && chmod 700 ~/.config/qtcsrcpy
                把 token 粘贴进 ~/.config/qtcsrcpy/gh_token，然后 chmod 600 该文件
  3) 指定文件：GH_TOKEN_FILE=/path/to/token bash <本脚本>
详细步骤见 docs/RELEASING.md
MSG
    return 1
}

# 校验 token 有效性并打印账号（不打印 token 本身）
verify_github_auth() {
    local who msg
    who="$(api GET /user)"
    if ! echo "$who" | python3 -c 'import json,sys; d=json.load(sys.stdin); sys.exit(0 if d.get("login") else 1)' 2>/dev/null; then
        msg="$(echo "$who" | python3 -c 'import json,sys
try:
    print(json.load(sys.stdin).get("message", "unknown"))
except Exception:
    print("无法解析的响应")' 2>/dev/null)"
        echo "错误: token 无效、已过期或已被撤销（GitHub 返回: ${msg:-unknown}）" >&2
        echo "       重新生成并覆盖 ~/.config/qtcsrcpy/gh_token 即可，详见 docs/RELEASING.md" >&2
        return 1
    fi
    echo "已认证账号: $(echo "$who" | python3 -c 'import json,sys; print(json.load(sys.stdin)["login"])')"
}

# 从 API 响应里提取错误信息；正常响应（无 message 字段）输出空字符串
# 用法：ERR="$(api_error_message "$RESPONSE")"
api_error_message() {
    echo "${1:-}" | python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    print("无法解析的响应"); raise SystemExit
if isinstance(d, dict) and "message" in d:
    print(d["message"])' 2>/dev/null
}

# api METHOD PATH [JSON_BODY]
api() {
    local method="$1" path="$2" body="${3:-}"
    if [ -n "$body" ]; then
        curl -sS -X "$method" \
            -H "Authorization: Bearer $GH_TOKEN" \
            -H "Accept: application/vnd.github+json" \
            -H "X-GitHub-Api-Version: 2022-11-28" \
            "https://api.github.com$path" -d "$body"
    else
        curl -sS -X "$method" \
            -H "Authorization: Bearer $GH_TOKEN" \
            -H "Accept: application/vnd.github+json" \
            -H "X-GitHub-Api-Version: 2022-11-28" \
            "https://api.github.com$path"
    fi
}
