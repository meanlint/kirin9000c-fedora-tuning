#!/usr/bin/env bash
# Install Kirin 9000C Fedora TuneD CPUFreq profiles & tuned-ppd mapping.
# MIT License — kirin9000c-fedora-tuning
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "请使用 root 或 sudo 运行: sudo $0 [--target /]" >&2
    exit 1
fi

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="/"

while [ $# -gt 0 ]; do
    case "$1" in
        --target) TARGET="$2"; shift 2 ;;
        -h|--help)
            cat <<EOF
用法: sudo $0 [--target <root>]
  --target <root>  目标系统根目录（默认: /；跨分区安装时可指定如 /mnt）
EOF
            exit 0
            ;;
        *) echo "未知参数: $1" >&2; exit 1 ;;
    esac
done
TARGET="${TARGET%/}"

echo "[1/3] 安装 TuneD 麒麟 9000C 满频 CPU 调频方案 (kirin9000c-performance / kirin9000c-balanced)..."
install -Dm644 "$REPO_DIR/config/tuned/profiles/kirin9000c-performance/tuned.conf" \
    "${TARGET}/etc/tuned/profiles/kirin9000c-performance/tuned.conf"
install -Dm644 "$REPO_DIR/config/tuned/profiles/kirin9000c-balanced/tuned.conf" \
    "${TARGET}/etc/tuned/profiles/kirin9000c-balanced/tuned.conf"

if [ -f "${TARGET}/etc/tuned/ppd.conf" ] && [ ! -f "${TARGET}/etc/tuned/ppd.conf.kirin9000c-bak" ]; then
    cp -a "${TARGET}/etc/tuned/ppd.conf" "${TARGET}/etc/tuned/ppd.conf.kirin9000c-bak"
fi
install -Dm644 "$REPO_DIR/config/tuned/ppd.conf" "${TARGET}/etc/tuned/ppd.conf"

echo "[2/3] 安装自检工具 kirin9000c-tuning-verify..."
install -Dm755 "$REPO_DIR/scripts/verify.sh" "${TARGET}/usr/bin/kirin9000c-tuning-verify"

echo "[3/3] 激活 TuneD 方案..."
if [ -z "$TARGET" ]; then
    if command -v tuned-adm >/dev/null 2>&1; then
        systemctl enable --now tuned.service >/dev/null 2>&1 || true
        tuned-adm profile kirin9000c-balanced || true
        printf 'balanced\n' > /etc/tuned/ppd_base_profile
        systemctl try-restart tuned-ppd.service >/dev/null 2>&1 || true
    fi
else
    mkdir -p "${TARGET}/etc/tuned"
    printf 'kirin9000c-balanced\n' > "${TARGET}/etc/tuned/active_profile"
    printf 'balanced\n' > "${TARGET}/etc/tuned/ppd_base_profile"
    printf 'auto\n' > "${TARGET}/etc/tuned/profile_mode"
fi

echo ""
echo "安装完成！运行 kirin9000c-tuning-verify 即可验证生效状态。"
