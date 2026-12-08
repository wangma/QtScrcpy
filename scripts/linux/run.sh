#!/bin/bash
# 启动 QtScrcpy（Linux / aarch64 适配）
#
# 处理两件在没有桌面环境的开发板上必踩的坑：
#   1. 板载 adbd（如 Orange Pi 的 usbdevice.service）占用 127.0.0.1:5037，
#      adb server 绑不上，报 "failed to check server version: device offline"；
#      此时自动改用 ANDROID_ADB_SERVER_PORT=5038。
#   2. 程序目录里的 adb 可能是 x86-64 版（子模块自带），在 aarch64 上报
#      "cannot execute binary file"；此时换用仓库内静态 aarch64 版。
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
OUT_DIR="$REPO_ROOT/output/x64/Release"

if [ ! -x "$OUT_DIR/QtScrcpy" ]; then
    echo "错误: 未找到 $OUT_DIR/QtScrcpy，请先执行 scripts/linux/build.sh" >&2
    exit 1
fi

cd "$OUT_DIR"

# 1) adb 架构兜底（必须在探测端口之前完成，探测要用 adb）
if ! ./adb version >/dev/null 2>&1; then
    ADB_DIR="$REPO_ROOT/tools/adb/linux-aarch64"
    case "$(uname -m)" in
        aarch64 | arm64)
            if [ -f "$ADB_DIR/adb" ]; then
                if [ -f "$ADB_DIR/SHA256SUMS" ]; then
                    (cd "$ADB_DIR" && sha256sum -c SHA256SUMS >/dev/null) || {
                        echo "错误: $ADB_DIR/adb 的 SHA256 校验失败" >&2
                        exit 1
                    }
                fi
                install -m 755 "$ADB_DIR/adb" ./adb
                echo "提示: 程序目录 adb 无法执行，已换成仓库内 aarch64 静态版"
            else
                echo "警告: 程序目录 adb 无法执行，且未找到 $ADB_DIR/adb" >&2
            fi
            ;;
        *)
            echo "警告: 程序目录 adb 无法执行，请参见 docs/ORANGEPI_ADB_TROUBLESHOOTING.md" >&2
            ;;
    esac
fi

# 2) adb server 端口：默认 5037 被占用时自动退到 5038
if [ -z "${ANDROID_ADB_SERVER_PORT:-}" ]; then
    if ! ./adb devices >/dev/null 2>&1; then
        export ANDROID_ADB_SERVER_PORT=5038
        echo "提示: 5037 端口不可用（多为板载 adbd 占用），改用 ANDROID_ADB_SERVER_PORT=5038"
    fi
fi

exec ./QtScrcpy "$@"
