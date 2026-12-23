#!/bin/bash
# 将 Xcode 编译出的 WeChatKeyboardTuner.app 打包为 Dopamine/rootless 可安装的 deb。
# 用法: ./packaging/build-deb.sh /path/to/Build/Products/Release-iphoneos/WeChatKeyboardTuner.app
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_SRC="${1:-}"
if [ -z "$APP_SRC" ] || [ ! -d "$APP_SRC" ]; then
    echo "用法: $0 <编译产物 WeChatKeyboardTuner.app 的路径>" >&2
    exit 1
fi
if ! command -v dpkg-deb >/dev/null 2>&1; then
    echo "需要 dpkg-deb（macOS 可通过 brew install dpkg 安装，或用 iOS 越狱设备/Linux 打包）" >&2
    exit 1
fi

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
# Dopamine / Procursus rootless: dpkg 以真实 /(只读系统卷) 为根解包，
# 因此 deb 内数据路径必须自带 /var/jb 前缀，否则会写到只读的 /Applications。
mkdir -p "$STAGE/var/jb/Applications" "$STAGE/DEBIAN"

cp -Rp "$APP_SRC" "$STAGE/var/jb/Applications/WeChatKeyboardTuner.app"
cp "$ROOT/packaging/control" "$STAGE/DEBIAN/control"

# 随包附带 entitlements，供 postinst 重签主二进制（修正 Xcode 未签入的权限）
mkdir -p "$STAGE/var/jb/etc/wxkb_tuner"
cp "$ROOT/App/WeChatKeyboardTuner.entitlements" "$STAGE/var/jb/etc/wxkb_tuner/entitlements.plist"

# 将 common.sh 内联到各维护脚本，避免 dpkg 执行时找不到外部依赖
for script in preinst postinst postrm; do
    {
        cat "$ROOT/packaging/common.sh"
        echo ""
        cat "$ROOT/packaging/$script"
    } > "$STAGE/DEBIAN/$script"
    chmod 0755 "$STAGE/DEBIAN/$script"
done
chmod 0755 "$STAGE/DEBIAN/control"

VER="$(awk -F': ' '/^Version:/{print $2}' "$ROOT/packaging/control" | tr -d '\r\n')"
OUT="$ROOT/com.wxkb.tuner_${VER}_iphoneos-arm64.deb"
dpkg-deb -Zxz --build "$STAGE" "$OUT"
echo "已生成: $OUT"
