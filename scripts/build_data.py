#!/usr/bin/env python3
"""선입 목록 애드온의 던전 드랍 데이터를 만들고 검증한다.

    build_data.py generate                  db/instances.toml -> Data/Instances.lua
    build_data.py check                     Data/Instances.lua 가 원본과 맞는지 확인
    build_data.py latest-build              wago.tools 에 올라온 최신 포에버 빌드
    build_data.py validate --build B        아이템 ID 가 그 빌드에 실제로 있는지 확인
    build_data.py probe --build B           클라이언트에 모험 안내서 드랍 데이터가 있는지 확인
"""
import argparse
import csv
import io
import json
import sys
import urllib.request
from pathlib import Path

try:
    import tomllib
except ModuleNotFoundError:  # Python 3.10 이하
    import tomli as tomllib

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "db" / "instances.toml"
OUTPUT = ROOT / "Data" / "Instances.lua"
WAGO = "https://wago.tools"
PRODUCT = "wowf"
STATUSES = ("partial", "complete")

HEADER = (
    "-- scripts/build_data.py 가 db/instances.toml 에서 만든 파일입니다. "
    "직접 고치지 마세요.\n"
    "local _, ns = ...\n\n"
)


class DataError(Exception):
    pass


def load_instances(path=SOURCE):
    with open(path, "rb") as f:
        raw = tomllib.load(f)
    instances = raw.get("instance", [])
    seen = set()
    for inst in instances:
        iid = inst.get("id")
        if not isinstance(iid, int) or iid <= 0:
            raise DataError(f"id 가 올바르지 않습니다: {iid!r}")
        if iid in seen:
            raise DataError(f"id 가 겹칩니다: {iid}")
        seen.add(iid)
        if not (inst.get("name_ko") or inst.get("name_en")):
            raise DataError(f"{iid}: name_ko 나 name_en 이 필요합니다")
        status = inst.setdefault("status", "partial")
        if status not in STATUSES:
            raise DataError(f"{iid}: status 는 {STATUSES} 중 하나여야 합니다")
        items = inst.setdefault("items", [])
        if any(not isinstance(i, int) or i <= 0 for i in items):
            raise DataError(f"{iid}: items 에는 양의 정수만 넣을 수 있습니다")
        if len(set(items)) != len(items):
            raise DataError(f"{iid}: items 에 겹치는 ID 가 있습니다")
    return sorted(instances, key=lambda inst: inst["id"])


def lua_string(value):
    escaped = value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
    return f'"{escaped}"'


def render(instances):
    lines = [HEADER + "ns.INSTANCES = {\n"]
    for inst in instances:
        names = []
        if inst.get("name_ko"):
            names.append(f"koKR = {lua_string(inst['name_ko'])}")
        if inst.get("name_en"):
            names.append(f"enUS = {lua_string(inst['name_en'])}")
        items = ", ".join(str(i) for i in sorted(inst["items"]))
        lines.append("\t{\n")
        lines.append(f"\t\tid = {inst['id']},\n")
        lines.append(f"\t\tname = {{ {', '.join(names)} }},\n")
        lines.append(f"\t\tstatus = {lua_string(inst['status'])},\n")
        lines.append(f"\t\titems = {{ {items} }},\n")
        lines.append("\t},\n")
    lines.append("}\n")
    return "".join(lines)


def fetch(url):
    request = urllib.request.Request(url, headers={"User-Agent": "seonip-data"})
    with urllib.request.urlopen(request, timeout=120) as response:
        return response.read().decode("utf-8-sig")


def read_table(table, build, csv_dir=None):
    if csv_dir:
        text = (Path(csv_dir) / f"{table}.csv").read_text(encoding="utf-8-sig")
    else:
        text = fetch(f"{WAGO}/db2/{table}/csv?build={build}")
    return list(csv.DictReader(io.StringIO(text)))


def column(rows, table, *candidates):
    if not rows:
        return None
    for name in candidates:
        if name in rows[0]:
            return name
    raise DataError(f"{table}: {candidates} 열을 찾지 못했습니다 (있는 열: {list(rows[0])})")


def version_key(version):
    return tuple(int(part) for part in version.split(".") if part.isdigit())


def latest_build(payload):
    data = json.loads(payload)
    if isinstance(data, dict):
        builds = data.get(PRODUCT, [])
    else:
        builds = [b for b in data if b.get("product") == PRODUCT]
    versions = [b["version"] for b in builds if b.get("version")]
    if not versions:
        raise DataError(f"{PRODUCT} 빌드를 찾지 못했습니다")
    return max(versions, key=version_key)


def named_items(build, csv_dir=None):
    rows = read_table("ItemSparse", build, csv_dir)
    id_col = column(rows, "ItemSparse", "ID")
    name_col = column(rows, "ItemSparse", "Display_lang", "Display")
    return {int(r[id_col]): r[name_col] for r in rows if r[name_col].strip()}


def validate(instances, names):
    problems = []
    for inst in instances:
        label = inst.get("name_ko") or inst.get("name_en")
        for item in sorted(inst["items"]):
            if item not in names:
                problems.append(f"{label} ({inst['id']}): 아이템 {item} 이 이 빌드에 없습니다")
    return problems


def probe(build, csv_dir=None):
    lines = []
    for table in ("JournalInstance", "JournalEncounter", "JournalEncounterItem"):
        try:
            rows = read_table(table, build, csv_dir)
            lines.append(f"{table}: {len(rows)}행")
        except Exception as error:  # 표가 없으면 그 사실만 적는다
            lines.append(f"{table}: 받지 못함 ({error})")
    return lines


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("generate")
    sub.add_parser("check")
    sub.add_parser("latest-build")
    for name in ("validate", "probe"):
        p = sub.add_parser(name)
        p.add_argument("--build", required=True)
        p.add_argument("--csv-dir")
    args = parser.parse_args(argv)

    try:
        if args.command == "generate":
            OUTPUT.write_text(render(load_instances()), encoding="utf-8")
            print(f"{OUTPUT.relative_to(ROOT)} 갱신")
        elif args.command == "check":
            if OUTPUT.read_text(encoding="utf-8") != render(load_instances()):
                print("Data/Instances.lua 가 db/instances.toml 과 다릅니다. generate 를 실행하세요.")
                return 1
            print("Data/Instances.lua 최신")
        elif args.command == "latest-build":
            print(latest_build(fetch(f"{WAGO}/api/builds")))
        elif args.command == "validate":
            problems = validate(load_instances(), named_items(args.build, args.csv_dir))
            for problem in problems:
                print(problem)
            if problems:
                return 1
            print(f"{args.build}: 모든 아이템 확인")
        elif args.command == "probe":
            print("\n".join(probe(args.build, args.csv_dir)))
    except DataError as error:
        print(f"오류: {error}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
