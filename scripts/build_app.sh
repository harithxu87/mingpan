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

swift build -c release --product MingPan
BIN_DIR="$(swift build -c release --show-bin-path)"
BIN="$BIN_DIR/MingPan"

DIST="$ROOT/dist"
APP_BUNDLE="$DIST/明盘.app"
ZIP_PATH="$DIST/明盘-0.1.0.zip"

if [[ ! -x "$BIN" ]]; then
  echo "未找到可执行文件：$BIN" >&2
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
echo "已构建：$APP_BUNDLE"
echo "已打包：$ZIP_PATH"
echo "将 App 拖入“应用程序”文件夹后即可打开；也可以运行 scripts/install_app.sh。"
