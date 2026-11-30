import sys
import tempfile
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
    { id = 229, name = { koKR = "검은바위 첨탑", enUS = "Blackrock Spire" }, status = "partial", items = { 100, 300 } },
}
"""


class CoreTest(unittest.TestCase):
    def test_parse_item_input(self):
        _, _, ns = load_addon()
        self.assertEqual(ns.ParseItemInput("|cffa335ee|Hitem:100::::::::|h[가시나무 줄기]|h|r"), 100)
        self.assertEqual(ns.ParseItemInput(" 200 "), 200)
        self.assertIsNone(ns.ParseItemInput("줄기"))

    def test_search_is_substring_and_scoped_to_instance(self):
        _, _, ns = load_addon(BUNDLED)
        results, pending = ns.Search(229, "줄기")
        self.assertEqual([r.itemID for r in results.values()], [100])
        self.assertEqual(pending, 0)
        results, _ = ns.Search(229, "recipe")
        self.assertEqual([r.itemID for r in results.values()], [300])
        results, _ = ns.Search(229, "")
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
        ns.SelectInstance(229)
        ns.AddEntry("도적", 200)
        ns.AddEntry("법사", 100)
        self.assertEqual(list(ns.GetCandidates(229).values()), [100, 200, 300])
        text = ns.BuildExportText()
        self.assertIn("id = 229", text)
        self.assertIn("items = [200]", text)

    def test_current_instance_is_registered(self):
        _, stub, ns = load_addon()
        stub.instance.name, stub.instance.type, stub.instance.id = "스칼로맨스", "party", 289
        self.assertEqual(ns.RegisterCurrentInstance(), 289)
        self.assertEqual(ns.GetInstanceName(289), "스칼로맨스")
        self.assertEqual(list(ns.GetInstanceList().values()), [0, 289])

    def test_share_goes_to_party_with_links(self):
        _, stub, ns = load_addon(BUNDLED)
        ns.SelectInstance(229)
        ns.AddEntry("법사", 100)
        ns.AddEntry("도적", 200)
        stub.inGroup = True
        ns.Share()
        stub.runTimers()
        sent = [(m.msg, m.channel) for m in stub.sent.values()]
        self.assertEqual(sent[0], ("[선입 목록] 검은바위 첨탑", "PARTY"))
        self.assertEqual(sent[1][0], "법사 - |cffa335ee|Hitem:100::::::::|h[가시나무 줄기]|h|r")
        self.assertEqual(len(sent), 3)
        self.assertTrue(all(len(msg.encode("utf-8")) <= 255 for msg, _ in sent))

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


class BuildDataTest(unittest.TestCase):
    def write(self, text):
        path = Path(tempfile.mkdtemp()) / "instances.toml"
        path.write_text(text, encoding="utf-8")
        return path

    def test_render_loads_in_addon(self):
        path = self.write(
            '[[instance]]\nid = 229\nname_ko = "검은바위 첨탑"\nstatus = "complete"\nitems = [300, 100]\n'
        )
        rendered = build_data.render(build_data.load_instances(path))
        _, _, ns = load_addon(rendered)
        self.assertEqual(ns.GetInstanceName(229), "검은바위 첨탑")
        self.assertFalse(ns.IsInstancePartial(229))
        self.assertEqual(list(ns.GetCandidates(229).values()), [100, 300])

    def test_rejects_bad_data(self):
        for text in (
            '[[instance]]\nid = 1\nname_ko = "a"\nitems = [1, 1]\n',
            '[[instance]]\nid = 1\nname_ko = "a"\nstatus = "done"\n',
            '[[instance]]\nid = 1\nname_ko = "a"\n[[instance]]\nid = 1\nname_ko = "b"\n',
            "[[instance]]\nid = 1\n",
        ):
            with self.assertRaises(build_data.DataError):
                build_data.load_instances(self.write(text))

    def test_validate_against_item_table(self):
        csv_dir = Path(tempfile.mkdtemp())
        (csv_dir / "ItemSparse.csv").write_text("ID,Display_lang\n100,Staff\n300,\n", encoding="utf-8")
        names = build_data.named_items("x", csv_dir)
        instances = [{"id": 229, "name_ko": "첨탑", "items": [100, 300, 400]}]
        problems = build_data.validate(instances, names)
        self.assertEqual(len(problems), 2)

    def test_latest_build_picks_highest_forever_version(self):
        payload = '{"wowf": [{"version": "1.60.1.70685"}, {"version": "1.60.1.71037"}], "wow": [{"version": "12.1.0.99999"}]}'
        self.assertEqual(build_data.latest_build(payload), "1.60.1.71037")

    def test_committed_data_file_is_current(self):
        self.assertEqual(build_data.main(["check"]), 0)


if __name__ == "__main__":
    unittest.main()
