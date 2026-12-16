#!/usr/bin/env python3
"""Check that English and Chinese UI localizations cover every UI string.

This is a zero-dependency build-time guard. It scans the SwiftUI target for
Chinese string literals, then verifies that the same keys exist in both
Localizable.strings tables and that format specifier counts agree.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
UI_SOURCES = ROOT / "Sources" / "MingPan"
STRINGS_FILES = {
    "en": ROOT / "Resources" / "en.lproj" / "Localizable.strings",
    "zh-Hans": ROOT / "Resources" / "zh-Hans.lproj" / "Localizable.strings",
}
INFO_PLIST_FILES = {
    "en": ROOT / "Resources" / "en.lproj" / "InfoPlist.strings",
    "zh-Hans": ROOT / "Resources" / "zh-Hans.lproj" / "InfoPlist.strings",
}
PLACEHOLDER = re.compile(r"%(?:\d+\$)?(?:@|d|ld|lld|f|s)")


def parse_strings(path: Path) -> dict[str, str]:
    entries: dict[str, str] = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("/*") or line.startswith("//"):
            continue
        match = re.match(
            r'"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)";', line
        )
        if not match:
            raise SystemExit(f"无法解析 {path.relative_to(ROOT)}: {line!r}")
        key = match.group(1).replace('\\"', '"').replace("\\\\", "\\")
        value = match.group(2).replace('\\"', '"').replace("\\\\", "\\")
        if key in entries:
            raise SystemExit(f"{path.relative_to(ROOT)} 中 key 重复: {key!r}")
        entries[key] = value
    return entries


def ui_chinese_keys() -> set[str]:
    keys: set[str] = set()
    literal = re.compile(r'"((?:[^"\\]|\\.)*)"')
    for path in sorted(UI_SOURCES.glob("*.swift")):
        source = path.read_text(encoding="utf-8")
        for match in literal.finditer(source):
            value = match.group(1)
            if re.search(r"[\u4e00-\u9fff]", value):
                keys.add(value)
    return keys


def main() -> int:
    errors: list[str] = []
    warnings: list[str] = []

    source_keys = ui_chinese_keys()
    tables = {language: parse_strings(path) for language, path in STRINGS_FILES.items()}

    if set(tables["en"]) != set(tables["zh-Hans"]):
        only_en = sorted(set(tables["en"]) - set(tables["zh-Hans"]))
        only_zh = sorted(set(tables["zh-Hans"]) - set(tables["en"]))
        errors.append(f"中英文 key 集合不一致；仅英文 {len(only_en)}，仅中文 {len(only_zh)}")

    for language, table in tables.items():
        missing = sorted(source_keys - set(table))
        if missing:
            errors.append(f"{language} 缺少 {len(missing)} 个 UI 字符串 key")
            for key in missing[:20]:
                errors.append(f"  - {key}")

        for key, value in table.items():
            if PLACEHOLDER.findall(key) and len(PLACEHOLDER.findall(key)) != len(
                PLACEHOLDER.findall(value)
            ):
                errors.append(
                    f"{language} 占位符数量不一致: {key!r} -> {value!r}"
                )

    unused = sorted(set(tables["en"]) - source_keys)
    if unused:
        warnings.append(f"有 {len(unused)} 个未在 UI 源码中找到的字符串 key")

    for language, path in INFO_PLIST_FILES.items():
        if not path.exists():
            errors.append(f"缺少 {path.relative_to(ROOT)}")
            continue
        table = parse_strings(path)
        for required in ("CFBundleDisplayName", "CFBundleName"):
            if required not in table:
                errors.append(f"{path.relative_to(ROOT)} 缺少 {required}")

    if errors:
        print("Localization check failed:")
        for error in errors:
            print(f"  {error}")
        return 1

    print(
        f"Localization check passed: {len(source_keys)} UI keys, "
        f"en={len(tables['en'])}, zh-Hans={len(tables['zh-Hans'])}"
    )
    for warning in warnings:
        print(f"Warning: {warning}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
