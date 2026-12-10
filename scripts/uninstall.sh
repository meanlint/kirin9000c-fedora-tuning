#!/usr/bin/env bash
# Uninstall Kirin 9000C Fedora performance tuning and restore default balanced TuneD profile.
# MIT License — kirin9000c-fedora-tuning
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "请使用 root 或 sudo 运行: sudo $0 [--target /]" >&2
    exit 1
fi

TARGET="/"
while [ $# -gt 0 ]; do
    case "$1" in
        --target) TARGET="$2"; shift 2 ;;
        -h|--help) echo "用法: sudo $0 [--target <root>]"; exit 0 ;;
        *) echo "未知参数: $1" >&2; exit 1 ;;
    esac
done
TARGET="${TARGET%/}"

echo "[1/3] 恢复 TuneD 默认配置并移除 kirin9000c-performance 方案..."
if [ -f "${TARGET}/etc/tuned/ppd.conf.kirin9000c-bak" ]; then
    mv -f "${TARGET}/etc/tuned/ppd.conf.kirin9000c-bak" "${TARGET}/etc/tuned/ppd.conf"
fi
rm -rf \
    "${TARGET}/etc/tuned/profiles/kirin9000c-performance" \
    "${TARGET}/etc/tuned/profiles/kirin9000c-balanced"

echo "[2/3] 移除 ZRAM、VM sysctl、dracut 配置与自检脚本..."
rm -f \
    "${TARGET}/etc/systemd/zram-generator.conf" \
    "${TARGET}/etc/sysctl.d/99-zram-tuning.conf" \
    "${TARGET}/etc/dracut.conf.d/10-kylin-kernel.conf" \
    "${TARGET}/usr/bin/kirin9000c-tuning-verify"

echo "[3/3] 切换回默认 balanced 方案..."
if [ -z "$TARGET" ]; then
    if command -v tuned-adm >/dev/null 2>&1; then
        tuned-adm profile balanced 2>/dev/null || true
    fi
    if command -v sysctl >/dev/null 2>&1; then
        sysctl --system >/dev/null 2>&1 || true
    fi
else
    if [ -d "${TARGET}/etc/tuned" ]; then
        printf 'balanced\n' > "${TARGET}/etc/tuned/active_profile"
        printf 'balanced\n' > "${TARGET}/etc/tuned/ppd_base_profile"
    fi
fi

echo "卸载完成！请重启以完全恢复系统默认状态。"
