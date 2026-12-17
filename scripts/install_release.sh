#!/usr/bin/env bash
# Install the latest published MingDisk build for this Mac.
#
# Usage:
#   ./scripts/install_release.sh
#   VERSION=0.1.1 ./scripts/install_release.sh
#   APP_DEST="$HOME/Applications/明盘.app" ./scripts/install_release.sh
#   NO_OPEN=1 ./scripts/install_release.sh
#
# The script uses curl, so the downloaded archive does not receive the browser
# quarantine attribute. It verifies the release SHA-256, architecture and
# bundled version before replacing /Applications/明盘.app.

set -euo pipefail

REPO="harithxu87/mingpan"
APP_NAME="明盘.app"
VERSION="${VERSION:-}"
APP_DEST="${APP_DEST:-}"
NO_OPEN="${NO_OPEN:-0}"

die() {
  echo "安装失败：$*" >&2
  exit 1
}

[[ "$(uname -s)" == "Darwin" ]] || die "此脚本只能在 macOS 上运行"

version_gt() {
  # version_gt A B is true when A is newer than B.
  awk -v a="$1" -v b="$2" 'BEGIN {
    split(a, x, "."); split(b, y, ".")
    for (i = 1; i <= 4; i++) {
      if ((x[i] + 0) > (y[i] + 0)) exit 0
      if ((x[i] + 0) < (y[i] + 0)) exit 1
    }
    exit 0
  }'
}

for tool in curl ditto shasum uname grep sed awk mktemp lipo pkill sysctl sw_vers; do
  command -v "$tool" >/dev/null 2>&1 || die "缺少系统工具：$tool"
done

case "$(uname -m)" in
  arm64)
    ARCH="arm64"
    ;;
  x86_64)
    # Terminal may itself be running under Rosetta on an Apple Silicon Mac.
    if [[ "$(sysctl -n hw.optional.arm64 2>/dev/null || echo 0)" == "1" ]]; then
      ARCH="arm64"
    else
      ARCH="x86_64"
    fi
    ;;
  *)
    die "只支持 Apple Silicon（arm64）和 Intel（x86_64），当前为 $(uname -m)"
    ;;
esac

if [[ -z "$VERSION" ]]; then
  EFFECTIVE_URL="$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$REPO/releases/latest")" ||
    die "无法读取最新版本信息，请检查网络"
  TAG="${EFFECTIVE_URL##*/}"
  [[ "$TAG" == v* ]] || die "无法识别最新版本标签：$TAG"
  VERSION="${TAG#v}"
else
  VERSION="${VERSION#v}"
fi

if [[ -z "$APP_DEST" ]]; then
  if [[ -w "/Applications" ]]; then
    APP_DEST="/Applications/$APP_NAME"
  else
    APP_DEST="$HOME/Applications/$APP_NAME"
  fi
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/mingdisk-install.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

ZIP_NAME="MingDisk-$VERSION-$ARCH.zip"
ZIP_URL="https://github.com/$REPO/releases/download/v$VERSION/$ZIP_NAME"
SUM_URL="https://github.com/$REPO/releases/download/v$VERSION/SHA256SUMS.txt"

echo "准备安装 MingDisk $VERSION（$ARCH）..."
echo "下载：$ZIP_URL"
curl -fL --retry 3 --connect-timeout 20 -o "$TMP/$ZIP_NAME" "$ZIP_URL" ||
  die "下载安装包失败"
curl -fL --retry 3 --connect-timeout 20 -o "$TMP/SHA256SUMS.txt" "$SUM_URL" ||
  die "下载校验值失败"

grep -E "(^|[[:space:]])$ZIP_NAME$" "$TMP/SHA256SUMS.txt" > "$TMP/SHA256SUMS.selected" ||
  die "发布页里没有找到 $ZIP_NAME 的校验值"
(cd "$TMP" && shasum -a 256 -c SHA256SUMS.selected) ||
  die "SHA-256 校验失败，下载可能不完整"

ditto -x -k "$TMP/$ZIP_NAME" "$TMP/extract" || die "解压安装包失败"
SOURCE_APP="$TMP/extract/$APP_NAME"
[[ -d "$SOURCE_APP" ]] || die "安装包里没有找到 $APP_NAME"

INSTALLED_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$SOURCE_APP/Contents/Info.plist" 2>/dev/null || true)"
[[ "$INSTALLED_VERSION" == "$VERSION" ]] ||
  die "安装包版本不匹配：期望 $VERSION，实际 ${INSTALLED_VERSION:-未知}"

MINIMUM_OS="$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$SOURCE_APP/Contents/Info.plist" 2>/dev/null || true)"
HOST_OS="$(sw_vers -productVersion)"
if [[ -n "$MINIMUM_OS" ]] && version_gt "$MINIMUM_OS" "$HOST_OS"; then
  die "这个安装包要求 macOS $MINIMUM_OS，本机是 macOS $HOST_OS"
fi

ACTUAL_ARCH="$(lipo -archs "$SOURCE_APP/Contents/MacOS/MingPan" 2>/dev/null || true)"
[[ "$ACTUAL_ARCH" == "$ARCH" ]] ||
  die "安装包架构不匹配：期望 $ARCH，实际 ${ACTUAL_ARCH:-未知}"

mkdir -p "$(dirname "$APP_DEST")"
[[ -w "$(dirname "$APP_DEST")" ]] ||
  die "没有写入权限：$(dirname "$APP_DEST")。可以设置 APP_DEST 到其他目录。"

if [[ -d "$APP_DEST" ]]; then
  pkill -x MingPan >/dev/null 2>&1 || true
  BACKUP="$TMP/previous-$APP_NAME"
  mv "$APP_DEST" "$BACKUP" || die "无法替换已有版本：$APP_DEST"
  if ! ditto "$SOURCE_APP" "$APP_DEST"; then
    rm -rf "$APP_DEST"
    mv "$BACKUP" "$APP_DEST" 2>/dev/null || true
    die "复制新版本失败，已尝试恢复旧版本"
  fi
else
  ditto "$SOURCE_APP" "$APP_DEST" || die "复制新版本失败"
fi

# curl normally does not set quarantine, but remove it explicitly for files
# produced by a proxy or a browser-assisted download.
xattr -dr com.apple.quarantine "$APP_DEST" >/dev/null 2>&1 || true

echo "已安装：$APP_DEST（版本 $VERSION，$ARCH）"
if [[ "$NO_OPEN" != "1" ]]; then
  open "$APP_DEST"
  echo "已打开明盘。"
fi
