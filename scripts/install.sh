#!/usr/bin/env bash
# Install Kirin 9000C Fedora performance tuning (TuneD, ZRAM, VM sysctl, dracut gzip).
# MIT License — kirin9000c-fedora-tuning
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "请使用 root 或 sudo 运行: sudo $0 [--target /] [--no-zram] [--no-dracut]" >&2
    exit 1
fi

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="/"
INSTALL_ZRAM=1
INSTALL_DRACUT=1

while [ $# -gt 0 ]; do
    case "$1" in
        --target) TARGET="$2"; shift 2 ;;
        --no-zram) INSTALL_ZRAM=0; shift ;;
        --no-dracut) INSTALL_DRACUT=0; shift ;;
        -h|--help)
            cat <<EOF
用法: sudo $0 [--target <root>] [--no-zram] [--no-dracut]
  --target <root>  目标系统根目录（默认: /；跨分区安装时可指定如 /mnt）
  --no-zram        跳过 ZRAM 与 VM sysctl 配置
  --no-dracut      跳过 dracut gzip 配置（仅非原厂 5.10 内核时需要跳过）
EOF
            exit 0
            ;;
        *) echo "未知参数: $1" >&2; exit 1 ;;
    esac
done
TARGET="${TARGET%/}"

echo "[1/4] 安装 TuneD 麒麟 9000C 满血性能方案 (kirin9000c-performance / kirin9000c-balanced)..."
install -Dm644 "$REPO_DIR/config/tuned/profiles/kirin9000c-performance/tuned.conf" \
    "${TARGET}/etc/tuned/profiles/kirin9000c-performance/tuned.conf"
install -Dm644 "$REPO_DIR/config/tuned/profiles/kirin9000c-balanced/tuned.conf" \
    "${TARGET}/etc/tuned/profiles/kirin9000c-balanced/tuned.conf"

if [ -f "${TARGET}/etc/tuned/ppd.conf" ] && [ ! -f "${TARGET}/etc/tuned/ppd.conf.kirin9000c-bak" ]; then
    cp -a "${TARGET}/etc/tuned/ppd.conf" "${TARGET}/etc/tuned/ppd.conf.kirin9000c-bak"
fi
install -Dm644 "$REPO_DIR/config/tuned/ppd.conf" "${TARGET}/etc/tuned/ppd.conf"

if [ "$INSTALL_ZRAM" -eq 1 ]; then
    echo "[2/4] 安装 ZRAM (zstd, prio=100) 与混合交换 VM sysctl 调优..."
    install -Dm644 "$REPO_DIR/config/systemd/zram-generator.conf" \
        "${TARGET}/etc/systemd/zram-generator.conf"
    install -Dm644 "$REPO_DIR/config/sysctl.d/99-zram-tuning.conf" \
        "${TARGET}/etc/sysctl.d/99-zram-tuning.conf"
else
    echo "[2/4] 已按参数跳过 ZRAM 与 VM sysctl 配置。"
fi

if [ "$INSTALL_DRACUT" -eq 1 ]; then
    echo "[3/4] 安装原厂 5.10 内核 dracut gzip 兼容配置..."
    install -Dm644 "$REPO_DIR/config/dracut.conf.d/10-kylin-kernel.conf" \
        "${TARGET}/etc/dracut.conf.d/10-kylin-kernel.conf"
else
    echo "[3/4] 已按参数跳过 dracut 配置。"
fi

install -Dm755 "$REPO_DIR/scripts/verify.sh" "${TARGET}/usr/bin/kirin9000c-tuning-verify"

echo "[4/4] 激活 TuneD 方案并应用 sysctl..."
if [ -z "$TARGET" ]; then
    if command -v tuned-adm >/dev/null 2>&1; then
        systemctl enable --now tuned.service >/dev/null 2>&1 || true
        tuned-adm profile kirin9000c-balanced || true
        systemctl try-restart tuned-ppd.service >/dev/null 2>&1 || true
    fi
    if [ "$INSTALL_ZRAM" -eq 1 ] && command -v sysctl >/dev/null 2>&1; then
        sysctl --system >/dev/null 2>&1 || true
    fi
    if [ "$INSTALL_ZRAM" -eq 1 ] && ! rpm -q zram-generator >/dev/null 2>&1; then
        echo "提示: 尚未安装 zram-generator，请执行: sudo dnf install zram-generator zram-generator-defaults"
    fi
else
    mkdir -p "${TARGET}/etc/tuned"
    printf 'kirin9000c-balanced\n' > "${TARGET}/etc/tuned/active_profile"
    printf 'kirin9000c-balanced\n' > "${TARGET}/etc/tuned/ppd_base_profile"
    printf 'auto\n' > "${TARGET}/etc/tuned/profile_mode"
fi

echo ""
echo "安装完成！重启或运行 kirin9000c-tuning-verify 即可验证生效状态。"
