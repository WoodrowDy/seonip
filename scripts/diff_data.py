#!/usr/bin/env python3
"""드랍 목록 두 버전을 비교해 던전별로 추가·제거된 아이템을 보여 준다.

    diff_data.py <이전 lootified.json> <새 lootified.json> [Lootified-Continued 경로]
    diff_data.py --summary <이전> <새>      바뀐 던전 이름만 한 줄로

저장소 경로를 주면 아이템 ID 옆에 영어 이름을 붙인다.
"""
import json
import re
import sys
from pathlib import Path

NAME = re.compile(r'\[(\d+)\] = \{\s*name = "([^"]+)"')


def load(path):
    with open(path, encoding="utf-8") as f:
        return {inst["key"]: inst for inst in json.load(f).get("instances", [])}


def load_names(repo):
    names = {}
    for filename in ("ForeverDB.lua", "Items.lua"):
        path = Path(repo) / "Data" / filename
        if path.exists():
            for item_id, name in NAME.findall(path.read_text(encoding="utf-8")):
                names.setdefault(int(item_id), name)
    return names


def diff(old, new):
    changes = []
    for key in list(new) + [k for k in old if k not in new]:
        before = set(old.get(key, {}).get("items", []))
        after = set(new.get(key, {}).get("items", []))
        if before != after:
            name = (new.get(key) or old[key]).get("name_en") or key
            changes.append((name, sorted(after - before), sorted(before - after)))
    return changes


def render(changes, names):
    if not changes:
        return "드랍 목록 변경 없음"
    label = lambda item: f"{item} {names[item]}" if item in names else str(item)
    lines = []
    for name, added, removed in changes:
        lines.append(f"### {name} (+{len(added)} / -{len(removed)})")
        lines.extend(f"- 추가: {label(item)}" for item in added)
        lines.extend(f"- 제거: {label(item)}" for item in removed)
        lines.append("")
    return "\n".join(lines).rstrip() + "\n"


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    summary = argv[:1] == ["--summary"]
    if summary:
        argv = argv[1:]
    if len(argv) not in (2, 3):
        print(__doc__)
        return 2
    changes = diff(load(argv[0]), load(argv[1]))
    if summary:
        print(", ".join(name for name, _, _ in changes))
    else:
        print(render(changes, load_names(argv[2]) if len(argv) == 3 else {}), end="")
    return 0


if __name__ == "__main__":
    sys.exit(main())
