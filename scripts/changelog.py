#!/usr/bin/env python3
"""CHANGELOG.md 의 버전 항목을 읽고 고친다.

    changelog.py top                    맨 위 버전
    changelog.py next                   맨 위 버전에서 수 버전을 하나 올린 값
    changelog.py add <버전> <한 줄>     그 버전 항목에 한 줄 추가 (없으면 맨 위에 새로 만든다)
"""
import re
import sys
from pathlib import Path

PATH = Path(__file__).resolve().parent.parent / "CHANGELOG.md"
HEADING = re.compile(r"^## (\d+\.\d+\.\d+)\s*$", re.MULTILINE)


def top_version(text):
    match = HEADING.search(text)
    if not match:
        raise ValueError("CHANGELOG.md 에 버전 항목이 없습니다")
    return match.group(1)


def next_patch(version):
    major, minor, patch = (int(part) for part in version.split("."))
    return f"{major}.{minor}.{patch + 1}"


def add_entry(text, version, line):
    bullet = f"- {line}\n"
    match = HEADING.search(text)
    if match and match.group(1) == version:
        following = HEADING.search(text, match.end())
        end = following.start() if following else len(text)
        section = text[match.end():end].rstrip("\n")
        tail = text[end:]
        return text[:match.end()] + section + "\n" + bullet + ("\n" + tail if tail else "")
    start = match.start() if match else len(text)
    head = text[:start]
    if not head.endswith("\n\n"):
        head = head.rstrip("\n") + "\n\n"
    return head + f"## {version}\n\n{bullet}\n" + text[start:]


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    text = PATH.read_text(encoding="utf-8")
    if argv == ["top"]:
        print(top_version(text))
    elif argv == ["next"]:
        print(next_patch(top_version(text)))
    elif len(argv) == 3 and argv[0] == "add":
        PATH.write_text(add_entry(text, argv[1], argv[2]), encoding="utf-8")
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
