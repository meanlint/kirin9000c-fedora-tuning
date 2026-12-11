#!/usr/bin/env bash
# Uninstall Kirin 9000C Fedora TuneD CPUFreq profiles and restore default balanced profile.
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

echo "[1/2] 恢复 TuneD 默认配置并移除 kirin9000c 调频方案与自检脚本..."
if [ -f "${TARGET}/etc/tuned/ppd.conf.kirin9000c-bak" ]; then
    mv -f "${TARGET}/etc/tuned/ppd.conf.kirin9000c-bak" "${TARGET}/etc/tuned/ppd.conf"
fi
rm -rf \
    "${TARGET}/etc/tuned/profiles/kirin9000c-performance" \
    "${TARGET}/etc/tuned/profiles/kirin9000c-balanced"
rm -f "${TARGET}/usr/bin/kirin9000c-tuning-verify"

echo "[2/2] 切换回默认 balanced 方案..."
if [ -z "$TARGET" ]; then
    if command -v tuned-adm >/dev/null 2>&1; then
        tuned-adm profile balanced 2>/dev/null || true
        systemctl try-restart tuned-ppd.service >/dev/null 2>&1 || true
    fi
else
    if [ -d "${TARGET}/etc/tuned" ]; then
        printf 'balanced\n' > "${TARGET}/etc/tuned/active_profile"
        printf 'balanced\n' > "${TARGET}/etc/tuned/ppd_base_profile"
    fi
fi

echo "卸载完成！"
