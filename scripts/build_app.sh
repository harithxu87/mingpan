#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if [[ ! -f "Resources/AppIcon.icns" || "${REGENERATE_ICON:-0}" == "1" ]]; then
  python3 scripts/make_icon.py
fi

if command -v python3 >/dev/null 2>&1; then
  python3 scripts/check_localizations.py
fi

ARCH="${ARCH:-$(uname -m)}"
case "$ARCH" in
  arm64|x86_64) ;;
  *) echo "不支持的架构：$ARCH（只支持 arm64 / x86_64）" >&2; exit 2 ;;
esac

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
swift build -c release --product MingPan --arch "$ARCH"
BIN_DIR="$(swift build -c release --show-bin-path --arch "$ARCH")"
BIN="$BIN_DIR/MingPan"

DIST="${DIST:-$ROOT/dist}"
APP_BUNDLE="$DIST/明盘.app"
ZIP_BASENAME="${ZIP_NAME:-明盘-$VERSION}"
ZIP_PATH="$DIST/$ZIP_BASENAME.zip"

if [[ ! -x "$BIN" ]]; then
  echo "未找到可执行文件：$BIN" >&2
  exit 1
fi
ACTUAL_ARCH="$(lipo -archs "$BIN")"
if [[ "$ACTUAL_ARCH" != "$ARCH" ]]; then
  echo "构建产物架构不符：期望 $ARCH，实际 $ACTUAL_ARCH" >&2
  exit 1
fi

mkdir -p "$DIST"
if [[ -e "$APP_BUNDLE" ]]; then
  rm -rf "$APP_BUNDLE"
fi

mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$BIN" "$APP_BUNDLE/Contents/MacOS/MingPan"
chmod +x "$APP_BUNDLE/Contents/MacOS/MingPan"
cp "Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
cp "Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
for lproj in "$ROOT"/Resources/*.lproj; do
  if [[ -d "$lproj" ]]; then
    cp -R "$lproj" "$APP_BUNDLE/Contents/Resources/"
  fi
done
printf 'APPL????' > "$APP_BUNDLE/Contents/PkgInfo"

codesign --force --sign - --timestamp=none "$APP_BUNDLE"
codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

rm -f "$ZIP_PATH"
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"

echo ""
echo "已构建：${APP_BUNDLE}（${ARCH}）"
echo "已打包：$ZIP_PATH"
echo "将 App 拖入“应用程序”文件夹后即可打开；也可以运行 scripts/install_app.sh。"
