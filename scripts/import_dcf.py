#!/usr/bin/env python3
"""Dungeon Crawler Forever 저장소의 드랍 표에서 신규 공격대 드랍을 db/dcf.json 으로 옮긴다.

    import_dcf.py <dungeon-crawler-forever 저장소 경로>

Lootified Continued 에 아직 없는 공격대만 보충한다. 아이템 ID 만 가져온다.
"""
import json
import subprocess
import sys
from pathlib import Path

from lupa import lua51

ROOT = Path(__file__).resolve().parent.parent
OUTPUT = ROOT / "db" / "dcf.json"
UPSTREAM = "https://github.com/perweum/dungeon-crawler-forever"
LOOT = Path("addon") / "DungeonCrawlerForever" / "Data" / "Loot.lua"

# 포에버에서 새로 생긴 아이템 ID 는 이 값보다 큽니다. 클래식 아이템은 이보다 작습니다.
FOREVER_ITEM_MIN = 200000

# 가져올 인스턴스. forever_only 가 참이면 포에버에서 새로 생긴 아이템만 가져온다.
TARGETS = [
    {"map": 2981, "key": "HYJAL", "name_en": "Hyjal Summit", "forever_only": False},
    {"map": 3052, "key": "BARROW", "name_en": "The Barrow Deeps", "forever_only": False},
    {"map": 249, "key": "ONY", "name_en": "Onyxia's Lair", "forever_only": True},
]


def read_loot(repo):
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    ns = lua.table()
    source = (repo / LOOT).read_text(encoding="utf-8")
    lua.execute("return function(src) return assert(loadstring(src)) end")(source)("DungeonCrawlerForever", ns)
    return ns.Loot


def read_instances(repo):
    loot = read_loot(repo)
    instances = []
    for target in TARGETS:
        bosses = loot[target["map"]]
        if bosses is None:
            continue
        items = set()
        for drops in bosses.values():
            for drop in drops.values():
                item = drop[1]
                if isinstance(item, int) and (item >= FOREVER_ITEM_MIN or not target["forever_only"]):
                    items.add(item)
        if not items:
            continue
        instances.append({
            "key": target["key"],
            "name_en": target["name_en"],
            "kind": "raid",
            "status": "live",
            "ids": [target["map"]],
            "items": sorted(items),
        })
    return instances


def read_commit(repo):
    try:
        return subprocess.run(
            ["git", "-C", str(repo), "rev-parse", "HEAD"],
            check=True, capture_output=True, text=True,
        ).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return ""


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    if len(argv) != 1:
        print(__doc__)
        return 2
    repo = Path(argv[0])
    data = {
        "source": {
            "name": "Dungeon Crawler Forever",
            "url": UPSTREAM,
            "license": "GPL-3.0-or-later",
            "derived_from": "AtlasLoot Forever (GPL-2.0)",
            "commit": read_commit(repo),
        },
        "instances": read_instances(repo),
    }
    OUTPUT.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    total = sum(len(i["items"]) for i in data["instances"])
    print(f"{OUTPUT.relative_to(ROOT)}: 공격대 {len(data['instances'])}개, 아이템 {total}개")
    return 0


if __name__ == "__main__":
    sys.exit(main())
