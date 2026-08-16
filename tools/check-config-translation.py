#!/usr/bin/env python3
"""对比 Config.zig 的配置字段与 docs_zh_CN.zig 的翻译条目。

汉化分支刻意不改 Config.zig，配置项文档的中文放在 src/config/docs_zh_CN.zig，
由 helpgen 在生成 help_strings 时查表，查不到就回落英文。因此上游新增配置项
不会导致构建失败，只会静默显示英文——本脚本就是用来把这类漏翻揪出来的。

用法:
    python3 tools/check-config-translation.py          # 报告漏翻/冗余
    python3 tools/check-config-translation.py --strict # 有漏翻时退出码 1（供 CI 用）

退出码:
    0  翻译表与 Config.zig 一致（或仅有冗余条目且未加 --strict）
    1  存在漏翻（--strict 下）或翻译表语法异常
"""

import argparse
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CONFIG = ROOT / "src/config/Config.zig"
DOCS = ROOT / "src/config/docs_zh_CN.zig"

# Config 结构体的字段都写在文件顶层，形如 `foo: T = ...,` 或 `@"foo-bar": T = ...,`
FIELD_RE = re.compile(r'^(?:@"([a-z0-9-]+)"|([a-z][a-z0-9-]*)):')
DECL_RE = re.compile(r'^pub const (?:@"([^"]+)"|(\w+))\s*=', re.MULTILINE)


def parse_documented_fields():
    """只取带独立文档注释的字段。

    Config.zig 中有一批字段紧贴在前一个字段之后、共用同一段说明
    （例如 font-family-bold 之于 font-family），helpgen 只为带 doc comment
    的字段生成 help string，这里必须保持同样口径，否则会误报漏翻。
    """
    if not CONFIG.exists():
        sys.exit(f"找不到 Config.zig: {CONFIG}")
    lines = CONFIG.read_text(encoding="utf-8").split("\n")
    names = set()
    for i, line in enumerate(lines):
        m = FIELD_RE.match(line)
        if not m:
            continue
        if i > 0 and lines[i - 1].lstrip().startswith("///"):
            names.add(m.group(1) or m.group(2))
    if not names:
        sys.exit("未能从 Config.zig 解析出任何字段，格式可能已变，请检查本脚本的正则")
    return names


def parse(path, regex, label):
    if not path.exists():
        sys.exit(f"找不到 {label}: {path}")
    text = path.read_text(encoding="utf-8")
    names = {m.group(1) or m.group(2) for m in regex.finditer(text)}
    if not names:
        sys.exit(f"未能从 {label} 解析出任何条目，格式可能已变，请检查本脚本的正则")
    return names


def main():
    ap = argparse.ArgumentParser(add_help=False)
    ap.add_argument("--strict", action="store_true")
    ap.add_argument("-h", "--help", action="help")
    args = ap.parse_args()

    fields = parse_documented_fields()
    translated = parse(DOCS, DECL_RE, "docs_zh_CN.zig")

    missing = sorted(fields - translated)
    stale = sorted(translated - fields)

    print(f"Config.zig 带文档的字段 {len(fields)} 个，翻译表条目 {len(translated)} 个")

    if missing:
        print(f"\n漏翻 {len(missing)} 项（上游新增，当前显示英文）：")
        for name in missing:
            print(f"  {name}")
    if stale:
        print(f"\n冗余 {len(stale)} 项（上游已移除，可从翻译表删掉）：")
        for name in stale:
            print(f"  {name}")
    if not missing and not stale:
        print("\n翻译表与 Config.zig 完全对应。")

    if missing and args.strict:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
