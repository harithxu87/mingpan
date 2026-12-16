#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="$ROOT/dist/明盘.app"
TARGET="/Applications/明盘.app"

if [[ ! -d "$SOURCE" ]]; then
  echo "还没有构建产物。请先运行 scripts/build_app.sh。" >&2
  exit 1
fi

if [[ -d "$TARGET" ]]; then
  # This is our own installed bundle at a fixed path. Quit a running copy before
  # replacing it so the new executable is what the user opens next. pkill also
  # covers copies installed under an older bundle identifier.
  osascript -e 'tell application id "io.github.harithxu87.mingpan" to quit' >/dev/null 2>&1 || true
  pkill -x MingPan >/dev/null 2>&1 || true
  rm -rf "$TARGET"
fi

ditto "$SOURCE" "$TARGET"
open "$TARGET"

echo "已安装到：$TARGET"
echo "已打开明盘。第一次扫描时，请按界面提示决定是否授予“完全磁盘访问权限”。"
