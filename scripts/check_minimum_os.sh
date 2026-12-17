#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

MAX_VERSION="12.2.1"
PLIST_MIN="$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' Resources/Info.plist)"

python3 - "$PLIST_MIN" "$MAX_VERSION" <<'PY'
import sys
def parse(v):
    return tuple(int(x) for x in v.split('.'))
actual, maximum = map(parse, sys.argv[1:3])
if actual > maximum:
    raise SystemExit(f"LSMinimumSystemVersion {sys.argv[1]} is higher than supported {sys.argv[2]}")
print(f"LSMinimumSystemVersion {sys.argv[1]} <= {sys.argv[2]}")
PY

for arch in arm64 x86_64; do
  APP="$ROOT/dist/release/$arch/明盘.app"
  BIN="$APP/Contents/MacOS/MingPan"
  if [[ ! -x "$BIN" ]]; then
    echo "缺少构建产物：$BIN" >&2
    exit 1
  fi
  MINOS="$(xcrun vtool -show-build "$BIN" 2>/dev/null | awk '/minos/ {print $2; exit}')"
  if [[ -z "$MINOS" ]]; then
    echo "无法读取 $arch 的最低系统版本" >&2
    exit 1
  fi
  python3 - "$MINOS" "$MAX_VERSION" "$arch" <<'PY'
import sys
def parse(v):
    return tuple(int(x) for x in v.split('.'))
actual, maximum, arch = parse(sys.argv[1]), parse(sys.argv[2]), sys.argv[3]
if actual > maximum:
    raise SystemExit(f"{arch} binary minos {sys.argv[1]} is higher than supported {sys.argv[2]}")
print(f"{arch} binary minos {sys.argv[1]} <= {sys.argv[2]}")
PY
done
