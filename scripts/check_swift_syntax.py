"""Standalone Swift syntax check (tree-sitter, no Xcode/macOS required).

Checks every .swift file under ios/DSHRemote for syntax errors only — it does not
type-check SwiftUI APIs. Useful on Windows before pushing to GitHub Actions.

Usage:
    python ios/scripts/check_swift_syntax.py [root_dir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from tree_sitter import Language, Parser
import tree_sitter_swift as tss

SWIFT_LANGUAGE = Language(tss.language())


def collect_problems(root) -> list:
    problems = []
    stack = [root]
    while stack:
        node = stack.pop()
        if node.type == "ERROR" or node.is_missing:
            problems.append(node)
        stack.extend(node.children)
    return problems


def main() -> int:
    base = Path(__file__).resolve().parent.parent / "DSHRemote"
    if len(sys.argv) > 1:
        base = Path(sys.argv[1])
    parser = Parser(SWIFT_LANGUAGE)
    files = sorted(base.rglob("*.swift"))
    failed = False
    for path in files:
        source = path.read_bytes()
        tree = parser.parse(source)
        problems = collect_problems(tree.root_node)
        if not problems:
            print(f"OK   {path.relative_to(base.parent)}")
            continue
        failed = True
        for node in problems:
            row, col = node.start_point
            text = source[node.start_byte:min(node.end_byte, node.start_byte + 80)]
            snippet = text.decode("utf-8", "replace").replace("\n", " ")
            print(f"FAIL {path.relative_to(base.parent)}:{row + 1}:{col + 1} "
                  f"{node.type} {snippet!r}")
    if not files:
        print("no .swift files found")
        return 1
    print(f"\n{len(files)} file(s) checked, "
          f"{'FAILED' if failed else 'all parsed'}")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
