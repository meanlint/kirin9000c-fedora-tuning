#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="$(awk '/^Version:/ {print $2; exit}' "$REPO_DIR/packaging/kirin9000c-fedora-tuning.spec")"

if ! command -v rpmbuild >/dev/null 2>&1; then
    echo "错误: 未安装 rpmbuild，请先执行: sudo dnf install rpm-build" >&2
    exit 1
fi

WORK="$(mktemp -d /tmp/kirin9000c-tuning-rpm.XXXXXX)"
trap "rm -rf \"$WORK\"" EXIT

mkdir -p "$WORK"/{BUILD,RPMS,SOURCES,SPECS,SRPMS}
STAGE="$WORK/kirin9000c-fedora-tuning-$VERSION"
mkdir -p "$STAGE"
cp -a "$REPO_DIR"/{LICENSE,README.md,config,scripts} "$STAGE/"
tar -C "$WORK" -czf "$WORK/SOURCES/kirin9000c-fedora-tuning-$VERSION.tar.gz" "kirin9000c-fedora-tuning-$VERSION"
cp "$REPO_DIR/packaging/kirin9000c-fedora-tuning.spec" "$WORK/SPECS/"

DIST_DEFINE="${RPM_DIST:-%{nil}}"
rpmbuild --define "_topdir $WORK" --define "dist $DIST_DEFINE" -bb "$WORK/SPECS/kirin9000c-fedora-tuning.spec"

mkdir -p "$REPO_DIR/dist"
rm -f "$REPO_DIR"/dist/kirin9000c-fedora-tuning-*.rpm
cp -a "$WORK"/RPMS/noarch/kirin9000c-fedora-tuning-*.rpm "$REPO_DIR/dist/"
echo ""
echo "RPM 构建完成："
ls -lh "$REPO_DIR"/dist/kirin9000c-fedora-tuning-*.rpm
echo "安装命令: sudo dnf install --nogpgcheck $REPO_DIR/dist/kirin9000c-fedora-tuning-*.rpm"
