#!/bin/bash
# 用 GitHub REST API 创建 Release（不需要安装 gh CLI）
#
# 用法：
#   bash scripts/release/create-github-release.sh [标签]
#   （默认标签 v4.2.1-camera-dev.1；token 见 docs/RELEASING.md，可长期放在
#     ~/.config/qtcsrcpy/gh_token，权限 600）
# 发布说明取自 docs/release-notes/<标签>.md，已发布过的标签会报 already_exists。
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TAG="${1:-v4.2.1-camera-dev.1}"
NOTES="$REPO_ROOT/docs/release-notes/$TAG.md"

# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"

resolve_github_token || exit 1
verify_github_auth || exit 1
[ -f "$NOTES" ] || { echo "错误: 未找到发布说明 $NOTES" >&2; exit 1; }

PAYLOAD="$(python3 - "$TAG" "$NOTES" <<'PY'
import json
import sys

tag, notes_path = sys.argv[1], sys.argv[2]
body = open(notes_path, encoding="utf-8").read()
print(json.dumps({
    "tag_name": tag,
    "name": "%s — 主机端显示旋转（最终稳定版本）" % tag,
    "body": body,
    "draft": False,
    "prerelease": False,
}, ensure_ascii=False))
PY
)"

RESPONSE="$(api POST "/repos/$REPO_SLUG/releases" "$PAYLOAD")"

echo "$RESPONSE" | python3 -c '
import json
import sys

data = json.load(sys.stdin)
if "html_url" in data:
    print("发布成功:", data["html_url"])
else:
    print("发布失败:", data.get("message"), data.get("errors", ""))
    sys.exit(1)
'


PAYLOAD="$(python3 - "$TAG" "$NOTES" <<'PY'
import json
import sys

tag, notes_path = sys.argv[1], sys.argv[2]
body = open(notes_path, encoding="utf-8").read()
print(json.dumps({
    "tag_name": tag,
    "name": "%s — 主机端显示旋转（最终稳定版本）" % tag,
    "body": body,
    "draft": False,
    "prerelease": False,
}, ensure_ascii=False))
PY
)"

RESPONSE="$(curl -sS -X POST \
    -H "Authorization: Bearer $GH_TOKEN" \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    "https://api.github.com/repos/$REPO_SLUG/releases" \
    -d "$PAYLOAD")"

echo "$RESPONSE" | python3 -c '
import json
import sys

data = json.load(sys.stdin)
if "html_url" in data:
    print("发布成功:", data["html_url"])
else:
    print("发布失败:", data.get("message"), data.get("errors", ""))
    sys.exit(1)
'
