#!/bin/bash
# 安装 Android USB udev 规则（解决 adb devices 显示 no permissions）
#
# 用法：bash scripts/linux/install-udev-rules.sh
# 需要 sudo，脚本会自行提权；安装后重新插拔数据线生效。
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SRC="$SCRIPT_DIR/51-android.rules"
DST="/etc/udev/rules.d/51-android.rules"

if [ ! -f "$SRC" ]; then
    echo "错误: 未找到 $SRC" >&2
    exit 1
fi

# 提权执行（保持脚本路径不变）
if [ "$(id -u)" -ne 0 ]; then
    exec sudo -- bash "$0" "$@"
fi

if [ -f "$DST" ] && ! cmp -s "$SRC" "$DST"; then
    BAK="$DST.bak.$(date '+%Y%m%d_%H%M%S')"
    cp "$DST" "$BAK"
    echo "已备份原规则: $BAK"
fi

install -m 644 "$SRC" "$DST"
udevadm control --reload-rules
udevadm trigger

echo "已安装 $DST"
if ! getent group plugdev >/dev/null; then
    echo "警告: 系统没有 plugdev 组，规则里的 GROUP=plugdev 不会生效（可用 MODE=0666 单独放行）" >&2
fi
echo "请重新插拔数据线，然后执行: adb devices"
