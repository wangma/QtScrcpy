#!/bin/bash
# 增量编译 QtScrcpy，并按主机架构修正输出目录里的 adb
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
OUT_DIR="$REPO_ROOT/output/x64/Release"
cd "$REPO_ROOT"

cmake --build build --config Release -j"$(nproc)"

# 子模块自带的 third_party/adb/linux/adb 是 x86-64，在 aarch64 主机（如 Orange Pi 5 Plus）
# 上会报 "cannot execute binary file"；仓库内 tools/adb/linux-aarch64/adb 是权威副本。
# 这里按主机架构把正确的 adb 放到程序目录，避免每次重新构建后又拿到错误架构的 adb。
install_runtime_adb() {
    local arch adb_dir adb_src
    arch="$(uname -m)"
    case "$arch" in
        aarch64 | arm64) adb_dir="$REPO_ROOT/tools/adb/linux-aarch64" ;;
        *) return 0 ;;
    esac

    adb_src="$adb_dir/adb"
    [ -f "$adb_src" ] || {
        echo "警告: 未找到 $adb_src，跳过 adb 安装" >&2
        return 0
    }

    if [ -f "$adb_dir/SHA256SUMS" ]; then
        (cd "$adb_dir" && sha256sum -c SHA256SUMS >/dev/null) || {
            echo "警告: $arch adb 的 SHA256 校验失败，跳过安装" >&2
            return 0
        }
    fi

    [ -d "$OUT_DIR" ] || return 0
    if ! cmp -s "$adb_src" "$OUT_DIR/adb"; then
        install -m 755 "$adb_src" "$OUT_DIR/adb"
        echo "已安装 $arch adb -> output/x64/Release/adb"
    fi
}

install_runtime_adb

echo "编译完成: $OUT_DIR/QtScrcpy"
