#!/usr/bin/env python3
"""선입 목록 애드온의 던전 드랍 데이터를 만든다.

    build_data.py generate    db/lootified.json + db/dcf.json + db/instances.toml -> Data/Instances.lua
    build_data.py check       Data/Instances.lua 가 원본과 맞는지 확인
"""
import argparse
import json
import sys
from pathlib import Path

try:
    import tomllib
except ModuleNotFoundError:  # Python 3.10 이하
    import tomli as tomllib

ROOT = Path(__file__).resolve().parent.parent
BASE = ROOT / "db" / "lootified.json"
SUPPLEMENT = ROOT / "db" / "dcf.json"
EXTRA = ROOT / "db" / "instances.toml"
OUTPUT = ROOT / "Data" / "Instances.lua"

HEADER = (
    "-- scripts/build_data.py 가 db/lootified.json, db/dcf.json, db/instances.toml 에서 만든 파일입니다. "
    "직접 고치지 마세요.\n"
    "-- 던전 드랍 목록 출처: Lootified Continued (GPL-3.0) "
    "https://github.com/atr2982/Lootified-Continued\n"
    "-- 신규 공격대 드랍 출처: Dungeon Crawler Forever (GPL-3.0-or-later) "
    "https://github.com/perweum/dungeon-crawler-forever\n"
    "local _, ns = ...\n\n"
)


class DataError(Exception):
    pass


def check_items(key, field, items):
    if any(not isinstance(i, int) or isinstance(i, bool) or i <= 0 for i in items):
        raise DataError(f"{key}: {field} 에는 양의 정수만 넣을 수 있습니다")
    if len(set(items)) != len(items):
        raise DataError(f"{key}: {field} 에 겹치는 ID 가 있습니다")


def load_base(path=BASE):
    if not Path(path).exists():
        return []
    with open(path, encoding="utf-8") as f:
        return json.load(f).get("instances", [])


def load_extra(path=EXTRA):
    with open(path, "rb") as f:
        return tomllib.load(f).get("instance", [])


def find_target(merged, order, inst):
    """보충 목록의 인스턴스가 기본 목록의 어느 항목에 해당하는지 찾는다."""
    if inst["key"] in merged:
        return merged[inst["key"]]
    ids = set(inst.get("ids", []))
    matches = [merged[key] for key in order if ids & set(merged[key]["ids"])]
    return matches[0] if len(matches) == 1 else None


def merge(base, extra, supplement=()):
    merged, order = {}, []
    for inst in base:
        key = inst["key"]
        if key in merged:
            raise DataError(f"기본 목록에 키가 겹칩니다: {key}")
        check_items(key, "items", inst.get("items", []))
        merged[key] = {
            "key": key,
            "ids": list(inst.get("ids", [])),
            "name_en": inst.get("name_en", ""),
            "name_ko": "",
            "suffix_ko": "",
            "status": inst.get("status", ""),
            "kind": inst.get("kind", ""),
            "items": set(inst.get("items", [])),
        }
        order.append(key)

    for inst in supplement:
        key = inst["key"]
        check_items(key, "items", inst.get("items", []))
        target = find_target(merged, order, inst)
        if target is None:
            target = merged[key] = {
                "key": key,
                "ids": list(inst.get("ids", [])),
                "name_en": inst.get("name_en", ""),
                "name_ko": "",
                "suffix_ko": "",
                "status": inst.get("status", ""),
                "kind": inst.get("kind", ""),
                "items": set(),
            }
            order.append(key)
        target["items"] |= set(inst.get("items", []))

    seen = set()
    for inst in extra:
        key = inst.get("key")
        if not isinstance(key, str) or not key:
            raise DataError(f"key 가 올바르지 않습니다: {key!r}")
        if key in seen:
            raise DataError(f"db/instances.toml 에 키가 겹칩니다: {key}")
        seen.add(key)
        items, remove = inst.get("items", []), inst.get("remove", [])
        check_items(key, "items", items)
        check_items(key, "remove", remove)
        target = merged.get(key)
        if target is None:
            if not (inst.get("name_ko") or inst.get("name_en")):
                raise DataError(f"{key}: 새 던전에는 name_ko 나 name_en 이 필요합니다")
            target = merged[key] = {
                "key": key, "ids": [], "name_en": "", "name_ko": "",
                "suffix_ko": "", "status": "", "kind": "", "items": set(),
            }
            order.append(key)
        if "ids" in inst:
            check_items(key, "ids", inst["ids"])
            target["ids"] = list(inst["ids"])
        for field in ("name_ko", "name_en", "suffix_ko", "status", "kind"):
            if inst.get(field):
                target[field] = inst[field]
        target["items"] |= set(items)
        target["items"] -= set(remove)
    return [merged[key] for key in order]


def load_instances(base_path=BASE, extra_path=EXTRA, supplement_path=SUPPLEMENT):
    return merge(load_base(base_path), load_extra(extra_path), load_base(supplement_path))


def lua_string(value):
    escaped = value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
    return f'"{escaped}"'


def render(instances):
    lines = [HEADER + "ns.INSTANCES = {\n"]
    for inst in instances:
        names = []
        if inst["name_ko"]:
            names.append(f"koKR = {lua_string(inst['name_ko'])}")
        if inst["name_en"]:
            names.append(f"enUS = {lua_string(inst['name_en'])}")
        lines.append("\t{\n")
        lines.append(f"\t\tkey = {lua_string(inst['key'])},\n")
        lines.append(f"\t\tids = {{ {', '.join(str(i) for i in inst['ids'])} }},\n")
        lines.append(f"\t\tname = {{ {', '.join(names)} }},\n")
        if inst["suffix_ko"]:
            lines.append(f"\t\tsuffix = {{ koKR = {lua_string(inst['suffix_ko'])} }},\n")
        lines.append(f"\t\tstatus = {lua_string(inst['status'])},\n")
        if inst.get("kind") == "raid":
            lines.append("\t\traid = true,\n")
        lines.append(f"\t\titems = {{ {', '.join(str(i) for i in sorted(inst['items']))} }},\n")
        lines.append("\t},\n")
    lines.append("}\n")
    return "".join(lines)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("command", choices=("generate", "check"))
    args = parser.parse_args(argv)
    try:
        rendered = render(load_instances())
        if args.command == "generate":
            OUTPUT.write_text(rendered, encoding="utf-8")
            print(f"{OUTPUT.relative_to(ROOT)} 갱신")
        elif OUTPUT.read_text(encoding="utf-8") != rendered:
            print("Data/Instances.lua 가 원본과 다릅니다. generate 를 실행하세요.")
            return 1
        else:
            print("Data/Instances.lua 최신")
    except DataError as error:
        print(f"오류: {error}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
