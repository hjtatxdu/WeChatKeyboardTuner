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
mkdir -p "$STAGE/Applications" "$STAGE/DEBIAN"

cp -Rp "$APP_SRC" "$STAGE/Applications/WeChatKeyboardTuner.app"
cp "$ROOT/packaging/control" "$STAGE/DEBIAN/control"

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

VER="$(awk -F': ' '/^Version:/{print $2}' "$ROOT/packaging/control")"
OUT="$ROOT/com.wxkb.tuner_${VER}_iphoneos-arm64.deb"
dpkg-deb -Zxz --build "$STAGE" "$OUT"
echo "已生成: $OUT"
