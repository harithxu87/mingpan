#!/usr/bin/env bash
# Read-only installer diagnostics for MingDisk on older macOS versions.
#
# Run:
#   ./scripts/diagnose_macos_install.sh
#
# This script never installs, deletes, or changes permissions. It prints the
# system version, every 明盘.app it can find, the downloaded archives, the
# bundle minimum OS, architecture, signature, Gatekeeper and quarantine state.

set -u

APP_NAME="明盘.app"
REPO="harithxu87/mingpan"

TMP="$(mktemp -d "${TMPDIR:-/tmp}/mingdisk-diagnose.XXXXXX" 2>/dev/null || true)"
if [[ -n "$TMP" ]]; then
  trap 'rm -rf "$TMP"' EXIT
fi

section() {
  printf '\n===== %s =====\n' "$1"
}

value() {
  local plist="$1" key="$2"
  /usr/libexec/PlistBuddy -c "Print :$key" "$plist" 2>/dev/null || true
}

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

OS_VERSION="$(sw_vers -productVersion 2>/dev/null || true)"
HOST_ARCH="$(uname -m 2>/dev/null || true)"

section "主机"
echo "macOS: ${OS_VERSION:-未知}"
echo "CPU: ${HOST_ARCH:-未知}"
echo "日期: $(date '+%Y-%m-%d %H:%M:%S')"

if [[ "$HOST_ARCH" == "x86_64" ]]; then
  ARCH="x86_64"
elif [[ "$HOST_ARCH" == "arm64" ]]; then
  ARCH="arm64"
else
  ARCH="$HOST_ARCH"
fi
RELEASE_URL="https://github.com/$REPO/releases/download/v0.1.1"
echo "适用于本机的 0.1.1 包: $RELEASE_URL/MingDisk-0.1.1-$ARCH.zip"

section "找到的应用"
APPS=()
add_app() {
  local path="$1"
  [[ -d "$path" ]] || return 0
  local existing
  if [[ "${#APPS[@]}" -gt 0 ]]; then
    for existing in "${APPS[@]}"; do
      [[ "$existing" == "$path" ]] && return 0
    done
  fi
  APPS+=("$path")
}

add_app "/Applications/$APP_NAME"
add_app "$HOME/Applications/$APP_NAME"

for base in "$HOME/Downloads" "$HOME/Desktop"; do
  [[ -d "$base" ]] || continue
  while IFS= read -r -d '' found; do
    add_app "$found"
  done < <(find "$base" -maxdepth 4 -type d -name "$APP_NAME" -print0 2>/dev/null)
done

if [[ "${#APPS[@]}" -eq 0 ]]; then
  echo "没有找到已解压的 $APP_NAME。"
  echo "如果下载的 zip 还在“下载”里，请先解压，再重新运行本脚本。"
else
  for app in "${APPS[@]}"; do
    plist="$app/Contents/Info.plist"
    executable="$app/Contents/MacOS/MingPan"
    echo "---"
    echo "路径: $app"
    if [[ ! -f "$plist" ]]; then
      echo "缺少 Info.plist，这不是完整的应用包。"
      continue
    fi

    bundle_version="$(value "$plist" CFBundleShortVersionString)"
    bundle_id="$(value "$plist" CFBundleIdentifier)"
    minimum_os="$(value "$plist" LSMinimumSystemVersion)"
    echo "版本: ${bundle_version:-未知}"
    echo "Bundle ID: ${bundle_id:-未知}"
    echo "最低系统 (LSMinimumSystemVersion): ${minimum_os:-未知}"

    if [[ -n "$minimum_os" && -n "$OS_VERSION" ]] && version_gt "$minimum_os" "$OS_VERSION"; then
      echo "结论: 最低系统版本高于本机 macOS，这个包确实无法在这台 Mac 上运行/安装。"
    elif [[ "$bundle_version" == "0.1.0" ]]; then
      echo "结论: 你拿到的是 0.1.0；0.1.0 要求 macOS 14，macOS 12 请使用 0.1.1 的 ${ARCH} 包。"
    elif [[ "$bundle_version" == "0.1.1" ]]; then
      echo "结论: 这是 0.1.1，最低系统 ${minimum_os:-未知}，版本和最低系统要求与本机兼容。"
    else
      echo "结论: 不是已知的 0.1.0/0.1.1 版本，请核对下载来源。"
    fi

    if [[ -f "$executable" ]]; then
      echo "可执行文件: $(file -b "$executable" 2>/dev/null || true)"
      if command -v lipo >/dev/null 2>&1; then
        echo "可执行文件架构: $(lipo -archs "$executable" 2>/dev/null || true)"
      fi
      if command -v xcrun >/dev/null 2>&1 && xcrun --find vtool >/dev/null 2>&1; then
        minos="$(xcrun vtool -show-build "$executable" 2>/dev/null | awk '/minos/ {print $2; exit}')"
        [[ -n "$minos" ]] && echo "可执行文件 minos: $minos"
      fi
    else
      echo "缺少可执行文件: $executable"
    fi

    echo "签名校验:"
    codesign --verify --deep --strict --verbose=2 "$app" 2>&1 | sed 's/^/  /' || true
    echo "签名信息:"
    codesign -dv --verbose=2 "$app" 2>&1 | sed -n '1,18p' | sed 's/^/  /' || true

    echo "Gatekeeper 检查 (spctl):"
    spctl -a -vv "$app" 2>&1 | sed 's/^/  /' || true

    echo "隔离属性 (com.apple.quarantine):"
    if xattr -p com.apple.quarantine "$app" >/dev/null 2>&1; then
      echo "  有浏览器隔离属性。首次打开会被 Gatekeeper 拦截，这是签名未公证时的预期行为。"
      echo "  临时解决：右键应用 → 打开；或在终端执行："
      echo "    xattr -dr com.apple.quarantine \"$app\""
      echo "  然后：open \"$app\""
    else
      echo "  没有浏览器隔离属性。"
    fi
  done
fi

section "下载目录里的 MingDisk zip"
ZIPS=()
shopt -s nullglob 2>/dev/null || true
for candidate in "$HOME"/Downloads/MingDisk-*.zip "$HOME"/Desktop/MingDisk-*.zip; do
  ZIPS+=("$candidate")
done

if [[ "${#ZIPS[@]}" -eq 0 ]]; then
  echo "在“下载”或桌面上没有找到 MingDisk-*.zip。"
else
  for archive in "${ZIPS[@]}"; do
    echo "---"
    echo "文件: $archive"
    echo "大小: $(ls -lh "$archive" 2>/dev/null | awk '{print $5}')"

    if xattr -p com.apple.quarantine "$archive" >/dev/null 2>&1; then
      echo "隔离属性: 有（从浏览器下载的文件通常会有）"
    else
      echo "隔离属性: 无"
    fi

    plist_in_zip="$(unzip -Z1 "$archive" 2>/dev/null | grep -m1 '/Contents/Info.plist$' || true)"
    if [[ -n "$plist_in_zip" && -n "$TMP" ]]; then
      if unzip -p "$archive" "$plist_in_zip" > "$TMP/Info.plist" 2>/dev/null; then
        echo "包内版本: $(value "$TMP/Info.plist" CFBundleShortVersionString)"
        echo "包内最低系统: $(value "$TMP/Info.plist" LSMinimumSystemVersion)"
      else
        echo "无法读取 zip 内的 Info.plist。"
      fi
    else
      echo "无法在 zip 内找到 Info.plist，或临时目录不可用。"
    fi
  done
fi

section "建议"
echo "1. 先确认应用版本是 0.1.1，不是 0.1.0。"
echo "2. 确认下载的是 MingDisk-0.1.1-$ARCH.zip；0.1.1 最低支持 macOS 12.0。"
echo "3. 如果 Gatekeeper 拦截，右键点击应用选择“打开”，或执行上面的 xattr 命令。"
echo "4. 仍然安装失败，请把本脚本的完整输出和系统弹窗截图一起发回。"
