import sys
import unittest
from pathlib import Path

from lupa import lua51

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import build_data  # noqa: E402


def load_addon(instances_lua=None):
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    stub = lua.execute((ROOT / "tests" / "wowstub.lua").read_text(encoding="utf-8"))
    ns = lua.table()
    for name in ("Data/Instances.lua", "Core.lua"):
        source = (ROOT / name).read_text(encoding="utf-8")
        if name.startswith("Data") and instances_lua is not None:
            source = instances_lua
        lua.execute("return function(src, name) return assert(loadstring(src, name)) end")(source, name)("Seonip", ns)
    ns.InitDB()
    return lua, stub, ns


BUNDLED = """
local _, ns = ...
ns.INSTANCES = {
    { key = "LBRS", ids = { 229 }, name = { enUS = "Lower Blackrock Spire" }, suffix = { koKR = "하층" }, status = "classic", items = { 100, 300 } },
    { key = "UBRS", ids = { 229 }, name = { enUS = "Upper Blackrock Spire" }, suffix = { koKR = "상층" }, status = "classic", items = { 200 } },
    { key = "SFK", ids = { 33 }, name = { enUS = "Shadowfang Keep" }, status = "beta", items = { 200 } },
    { key = "DROWNED", ids = {}, name = { enUS = "The Drowned City" }, status = "live", items = { 300 } },
}
"""


class CoreTest(unittest.TestCase):
    def test_parse_item_input(self):
        _, _, ns = load_addon()
        self.assertEqual(ns.ParseItemInput("|cffa335ee|Hitem:100::::::::|h[가시나무 줄기]|h|r"), 100)
        self.assertEqual(ns.ParseItemInput(" 200 "), 200)
        self.assertIsNone(ns.ParseItemInput("줄기"))

    def test_instance_names_use_client_zone_name(self):
        _, _, ns = load_addon(BUNDLED)
        self.assertEqual(ns.GetInstanceName("SFK"), "그림자송곳니 성채")
        self.assertEqual(ns.GetInstanceName("LBRS"), "검은바위 첨탑: 하층")
        self.assertEqual(ns.GetInstanceName("UBRS"), "검은바위 첨탑: 상층")
        self.assertEqual(ns.GetInstanceName("DROWNED"), "The Drowned City")
        self.assertEqual(ns.GetInstanceNote("LBRS"), "클래식 기준 목록")
        self.assertIsNone(ns.GetInstanceNote("SFK"))
        self.assertEqual(list(ns.GetInstanceList().values())[0], 0)
        self.assertEqual(len(ns.GetInstanceList()), 5)

    def test_search_is_substring_and_scoped_to_instance(self):
        _, _, ns = load_addon(BUNDLED)
        results, pending = ns.Search("LBRS", "줄기")
        self.assertEqual([r.itemID for r in results.values()], [100])
        self.assertEqual(pending, 0)
        results, _ = ns.Search("LBRS", "recipe")
        self.assertEqual([r.itemID for r in results.values()], [300])
        results, _ = ns.Search("LBRS", "")
        self.assertEqual(len(results), 2)
        results, _ = ns.Search(0, "")
        self.assertEqual(len(results), 0)

    def test_add_remove_and_duplicates(self):
        _, _, ns = load_addon(BUNDLED)
        self.assertTrue(ns.AddEntry("법사", 100))
        ok, _ = ns.AddEntry("법사", 100)
        self.assertFalse(ok)
        self.assertTrue(ns.AddEntry("사제", 100))
        ok, _ = ns.AddEntry("사제", 999)
        self.assertFalse(ok)
        ok, _ = ns.AddEntry("", 100)
        self.assertFalse(ok)
        self.assertEqual(len(ns.GetEntries()), 2)
        self.assertTrue(ns.RemoveEntry(1))
        self.assertEqual(ns.GetEntries()[1].player, "사제")

    def test_manual_items_are_learned_per_instance(self):
        _, _, ns = load_addon(BUNDLED)
        ns.SelectInstance("LBRS")
        ns.AddEntry("도적", 200)
        ns.AddEntry("법사", 100)
        self.assertEqual(list(ns.GetCandidates("LBRS").values()), [100, 200, 300])
        text = ns.BuildExportText()
        self.assertIn('key = "LBRS"', text)
        self.assertIn("items = [200]", text)

    def test_current_instance(self):
        _, stub, ns = load_addon(BUNDLED)
        stub.instance.name, stub.instance.type, stub.instance.id = "그림자송곳니 성채", "party", 33
        self.assertEqual(ns.RegisterCurrentInstance(), "SFK")
        stub.instance.name, stub.instance.type, stub.instance.id = "새 던전", "party", 3999
        self.assertEqual(ns.RegisterCurrentInstance(), 3999)
        self.assertEqual(ns.GetInstanceName(3999), "새 던전")
        ns.SelectInstance(3999)
        ns.AddEntry("법사", 100)
        text = ns.BuildExportText()
        self.assertIn('key = "I3999"', text)
        self.assertIn("ids = [3999]", text)

    def test_share_goes_to_party_with_links(self):
        _, stub, ns = load_addon(BUNDLED)
        ns.SelectInstance("SFK")
        ns.AddEntry("법사", 100)
        ns.AddEntry("도적", 200)
        stub.inGroup = True
        ns.Share()
        stub.runTimers()
        sent = [(m.msg, m.channel) for m in stub.sent.values()]
        self.assertEqual(sent[0], ("[선입 목록] 그림자송곳니 성채", "PARTY"))
        self.assertEqual(sent[1][0], "법사 - |cffa335ee|Hitem:100::::::::|h[가시나무 줄기]|h|r")
        self.assertEqual(len(sent), 3)
        self.assertTrue(all(len(msg.encode("utf-8")) <= 255 for msg, _ in sent))

    def test_copy_text_lists_item_names_only(self):
        _, _, ns = load_addon(BUNDLED)
        ns.SelectInstance("SFK")
        ns.AddEntry("법사", 100)
        ns.AddEntry("사제", 100)
        ns.AddEntry("도적", 200)
        self.assertEqual(ns.BuildCopyText(), "가시나무 줄기\n남작의 망토")

    def test_share_channel_and_lockdown(self):
        _, stub, ns = load_addon()
        ns.AddEntry("법사", 100)
        ns.Share()
        self.assertEqual(len(stub.sent), 0)
        stub.inRaid = True
        self.assertEqual(ns.GetShareChannel(), "RAID")
        stub.lockdown = True
        ns.Share()
        self.assertEqual(len(stub.sent), 0)
        stub.lockdown = False
        ns.Share()
        stub.runTimers()
        self.assertEqual(stub.sent[1].channel, "RAID")

    def test_shipped_data_loads(self):
        _, _, ns = load_addon()
        keys = list(ns.GetInstanceList().values())
        self.assertGreater(len(keys), 30)
        self.assertGreater(len(ns.GetCandidates("SFK")), 10)


class BuildDataTest(unittest.TestCase):
    BASE = [
        {"key": "SFK", "name_en": "Shadowfang Keep", "ids": [33], "status": "beta", "items": [100, 200]},
    ]

    def test_extra_file_merges_into_base(self):
        extra = [
            {"key": "SFK", "suffix_ko": "성채", "items": [300], "remove": [200]},
            {"key": "I3999", "ids": [3999], "name_ko": "새 던전", "items": [100]},
        ]
        merged = build_data.merge(self.BASE, extra)
        self.assertEqual(sorted(merged[0]["items"]), [100, 300])
        self.assertEqual(merged[1]["ids"], [3999])
        _, _, ns = load_addon(build_data.render(merged))
        self.assertEqual(list(ns.GetCandidates("SFK").values()), [100, 300])
        self.assertEqual(ns.GetInstanceName("I3999"), "새 던전")

    def test_rejects_bad_data(self):
        for extra in (
            [{"key": "SFK", "items": [1, 1]}],
            [{"key": "SFK"}, {"key": "SFK"}],
            [{"key": "NEW", "items": [1]}],
            [{"items": [1]}],
            [{"key": "SFK", "items": [-1]}],
        ):
            with self.assertRaises(build_data.DataError):
                build_data.merge(self.BASE, extra)

    def test_committed_data_file_is_current(self):
        self.assertEqual(build_data.main(["check"]), 0)


if __name__ == "__main__":
    unittest.main()
