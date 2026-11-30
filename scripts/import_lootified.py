#!/usr/bin/env python3
"""Lootified Continued 저장소의 던전 데이터를 db/lootified.json 으로 옮긴다.

    import_lootified.py <Lootified-Continued 저장소 경로>

보스·희귀 몹·잡몹 드랍의 아이템 ID 만 가져온다.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

from lupa import lua51

ROOT = Path(__file__).resolve().parent.parent
OUTPUT = ROOT / "db" / "lootified.json"
UPSTREAM = "https://github.com/atr2982/Lootified-Continued"


def lua_list(table):
    return [] if table is None else list(table.values())


def read_instances(repo):
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    ns = lua.table()
    source = (repo / "Data" / "Instances.lua").read_text(encoding="utf-8")
    lua.execute("return function(src) return assert(loadstring(src)) end")(source)("Lootified", ns)
    instances = []
    for inst in ns.Data.Instances.values():
        items = set()
        for boss in lua_list(inst.bosses):
            items.update(i for i in lua_list(boss.loot) if isinstance(i, int))
        items.update(i for i in lua_list(inst.trash) if isinstance(i, int))
        if not items:
            continue
        instances.append({
            "key": inst.key,
            "name_en": inst.name,
            "kind": inst.kind,
            "status": inst.status or "",
            "ids": [i for i in lua_list(inst.instanceIDs) if isinstance(i, int)],
            "items": sorted(items),
        })
    return instances


def read_build(repo):
    path = repo / "Data" / "BuildInfo.lua"
    if not path.exists():
        return ""
    match = re.search(r'DATA_BUILD\s*=\s*"([^"]+)"', path.read_text(encoding="utf-8"))
    return match.group(1) if match else ""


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
            "name": "Lootified Continued",
            "url": UPSTREAM,
            "license": "GPL-3.0",
            "commit": read_commit(repo),
            "data_build": read_build(repo),
        },
        "instances": read_instances(repo),
    }
    OUTPUT.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    total = sum(len(i["items"]) for i in data["instances"])
    print(f"{OUTPUT.relative_to(ROOT)}: 던전 {len(data['instances'])}개, 아이템 {total}개")
    return 0


if __name__ == "__main__":
    sys.exit(main())
