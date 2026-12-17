#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
OUT="$ROOT/dist/release"
rm -rf "$OUT"
mkdir -p "$OUT"

for arch in arm64 x86_64; do
  DIST="$OUT/$arch" ARCH="$arch" ZIP_NAME="MingDisk-$VERSION-$arch" "$ROOT/scripts/build_app.sh"
  cp "$OUT/$arch/MingDisk-$VERSION-$arch.zip" "$OUT/"
done

(
  cd "$OUT"
  shasum -a 256 "MingDisk-$VERSION-arm64.zip" "MingDisk-$VERSION-x86_64.zip" > SHA256SUMS.txt
  cat SHA256SUMS.txt
)

"$ROOT/scripts/check_minimum_os.sh"

echo ""
echo "发布包已生成："
echo "  $OUT/MingDisk-$VERSION-arm64.zip"
echo "  $OUT/MingDisk-$VERSION-x86_64.zip"
echo "  $OUT/SHA256SUMS.txt"
