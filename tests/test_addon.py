import sys
import unittest
from pathlib import Path

from lupa import lua51

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import build_data  # noqa: E402
import changelog  # noqa: E402
import diff_data  # noqa: E402


def load_addon(instances_lua=None):
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    stub = lua.execute((ROOT / "tests" / "wowstub.lua").read_text(encoding="utf-8"))
    ns = lua.table()
    for name in ("Data/Instances.lua", "Core.lua", "History.lua"):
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
        self.assertEqual(ns.BuildCopyText(), "가시나무 줄기, 남작의 망토")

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


class HistoryTest(unittest.TestCase):
    LINK_100 = "|cffa335ee|Hitem:100::::::::|h[가시나무 줄기]|h|r"

    def in_raid(self, stub, name="하이잘 정상", instance_id=3100):
        stub.instance.name, stub.instance.type, stub.instance.id = name, "raid", instance_id
        stub.inRaid = True

    def test_records_are_grouped_per_run(self):
        _, stub, ns = load_addon()
        self.in_raid(stub)
        history = ns.History
        history.Record("법사", 100, None, "주사위 98")
        stub.now += 600
        history.Record("도적", 200)
        sessions = history.GetSessions()
        self.assertEqual(len(sessions), 1)
        self.assertEqual(len(sessions[1].entries), 2)
        self.assertTrue(history.GetSessionTitle(sessions[1]).endswith(" 하이잘 정상"))
        self.assertRegex(history.GetSessionTitle(sessions[1]), r"^\d{4}-\d{2}-\d{2} ")

        stub.now += 7 * 3600
        history.Record("사제", 100)
        self.assertEqual(len(history.GetSessions()), 2)
        self.assertEqual(history.GetSessions()[1].entries[1].player, "사제")

        self.in_raid(stub, "오닉시아의 둥지", 249)
        history.Record("전사", 200)
        self.assertEqual(len(history.GetSessions()), 3)

    def test_note_share_and_copy(self):
        _, stub, ns = load_addon()
        self.in_raid(stub)
        history = ns.History
        session, index = history.Record("법사", 100, self.LINK_100)
        history.Record("도적", 200)
        self.assertTrue(history.SetNote(session, index, " 선입 "))
        lines = list(history.BuildShareLines(session).values())
        self.assertTrue(lines[0].startswith("[분배 이력] "))
        self.assertEqual(lines[1], "법사 - " + self.LINK_100 + " (선입)")
        self.assertTrue(lines[2].startswith("도적 - |cff0070dd|Hitem:200"))
        copy = history.BuildCopyText(session).split("\n")
        self.assertEqual(copy[1], "법사, 가시나무 줄기, 선입")
        self.assertEqual(copy[2], "도적, 남작의 망토, ")
        history.Share(session)
        stub.runTimers()
        self.assertEqual(len(stub.sent), 3)
        self.assertEqual(stub.sent[1].channel, "RAID")
        self.assertTrue(history.RemoveEntry(session, 1))
        self.assertTrue(history.RemoveSession(session))
        self.assertEqual(len(history.GetSessions()), 0)

    def test_gold_in_notes_is_split_per_person(self):
        _, stub, ns = load_addon()
        self.in_raid(stub)
        history = ns.History
        self.assertEqual(history.ParseGold("1,500골 주사위 98"), 1500)
        self.assertEqual(history.ParseGold("낙찰 800"), 800)
        self.assertEqual(history.ParseGold("선입"), 0)
        session, _ = history.Record("법사", 100, None, "1,500골")
        history.Record("도적", 200, None, "낙찰 800")
        history.Record("사제", 100, None, "선입")
        self.assertEqual(history.GetPeople(session), 1)
        self.assertFalse(history.SetPeople(session, 0))
        self.assertTrue(history.SetPeople(session, 20))
        self.assertEqual(history.GetSplit(session), (2300, 20, 115, 0))
        lines = list(history.BuildShareLines(session).values())
        self.assertEqual(len(lines), 5)
        self.assertEqual(lines[-1], "합계 2,300골 · 20명 · 인당 115골")
        self.assertEqual(history.BuildCopyText(session).split("\n")[-1], lines[-1])
        history.SetPeople(session, 7)
        self.assertEqual(history.BuildSplitLine(session), "합계 2,300골 · 7명 · 인당 328골 (남음 4골)")
        history.SetNote(session, 1, "")
        history.SetNote(session, 2, "")
        self.assertIsNone(history.BuildSplitLine(session))
        self.assertEqual(len(history.BuildShareLines(session)), 4)

    def trade(self, stub, ns, target, links, complete=True):
        history = ns.History
        history.OnEvent("TRADE_SHOW")
        stub.trade.target = target
        for i in range(1, 7):
            stub.trade.slots[i] = None
        for i, link in enumerate(links, 1):
            stub.trade.slots[i] = link
        history.OnEvent("TRADE_PLAYER_ITEM_CHANGED", 1)
        history.OnEvent("TRADE_ACCEPT_UPDATE", 1, 1)
        if complete:
            history.OnEvent("UI_INFO_MESSAGE", 1, "거래 완료")
        else:
            history.OnEvent("UI_ERROR_MESSAGE", 1, "거래 취소")
        history.OnEvent("TRADE_CLOSED")
        stub.runTimers()

    def test_completed_trade_is_recorded(self):
        _, stub, ns = load_addon()
        self.in_raid(stub)
        low = "|cffffffff|Hitem:300::::::::|h[Recipe: Flask]|h|r"
        self.trade(stub, ns, "법사", [self.LINK_100, low])
        sessions = ns.History.GetSessions()
        self.assertEqual(len(sessions), 1)
        entries = list(sessions[1].entries.values())
        self.assertEqual([(e.player, e.itemID) for e in entries], [("법사", 100)])
        self.assertEqual(entries[0].link, self.LINK_100)

    def test_cancelled_or_solo_trade_is_not_recorded(self):
        _, stub, ns = load_addon()
        self.in_raid(stub)
        self.trade(stub, ns, "법사", [self.LINK_100], complete=False)
        self.assertEqual(len(ns.History.GetSessions()), 0)
        stub.inRaid = False
        self.trade(stub, ns, "법사", [self.LINK_100])
        self.assertEqual(len(ns.History.GetSessions()), 0)

    def test_trade_after_leaving_instance_uses_recent_instance(self):
        _, stub, ns = load_addon()
        self.in_raid(stub)
        ns.History.OnEvent("PLAYER_ENTERING_WORLD")
        stub.instance.type, stub.instance.id = "none", 0
        stub.now += 1200
        self.trade(stub, ns, "법사", [self.LINK_100])
        self.assertTrue(ns.History.GetSessionTitle(ns.History.GetSessions()[1]).endswith("하이잘 정상"))


RAIDS = """
local _, ns = ...
ns.INSTANCES = {
    { key = "SFK", ids = { 33 }, name = { enUS = "Shadowfang Keep" }, status = "beta", items = { 200 } },
    { key = "HYJAL", ids = { 2981 }, name = { enUS = "Hyjal Summit" }, status = "live", raid = true, items = { 100, 300 } },
}
"""


def load_ui(instances_lua=RAIDS):
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    stub = lua.execute((ROOT / "tests" / "wowstub.lua").read_text(encoding="utf-8"))
    ui = lua.execute((ROOT / "tests" / "uistub.lua").read_text(encoding="utf-8"))
    ns = lua.table()
    load = lua.execute("return function(src, name) return assert(loadstring(src, name)) end")
    for name in ("Data/Instances.lua", "Core.lua", "History.lua", "UI.lua", "UIHistory.lua"):
        source = (ROOT / name).read_text(encoding="utf-8")
        if name.startswith("Data"):
            source = instances_lua
        load(source, name)("Seonip", ns)
    ns.InitDB()
    return lua, stub, ui, ns


def menu(dropdown):
    dropdown.GenerateMenu(dropdown)
    return [(item.kind, item.text) for item in dropdown.menu.values()]


def pick(dropdown, text):
    dropdown.GenerateMenu(dropdown)
    for item in dropdown.menu.values():
        if item.text == text:
            item.select()
            return
    raise AssertionError(f"메뉴에 없음: {text}")


class UITest(unittest.TestCase):
    def panels(self, lua):
        frame = lua.globals().SeonipFrame
        found = {}
        for widget in lua.eval("function(ui) return ui.frames end")(self.ui).values():
            if widget.cfg is not None:
                found[widget.cfg.playerLabel] = widget
        return frame, found["선입자"], found["받는 사람"]

    def test_two_tabs_share_the_same_flow(self):
        lua, stub, self.ui, ns = load_ui()
        stub.zones[2981] = "하이잘 정상"
        ns.UI.Toggle("seonip")
        frame, seonip, history = self.panels(lua)
        self.assertTrue(frame.IsShown(frame))
        self.assertEqual(frame.TitleText.text, "선입 목록")
        self.assertTrue(seonip.IsShown(seonip))
        self.assertFalse(history.IsShown(history))
        self.assertEqual(menu(seonip.instance), [
            ("radio", "던전 미지정"), ("title", "던전"), ("radio", "그림자송곳니 성채"),
            ("title", "공격대"), ("radio", "하이잘 정상"),
        ])
        self.assertEqual(menu(history.instance)[1:3], [("title", "공격대"), ("radio", "하이잘 정상")])

        # 선입: 던전 선택 -> 검색 결과 클릭 -> 목록
        pick(seonip.instance, "그림자송곳니 성채")
        seonip.search.SetText(seonip.search, "망토")
        row = seonip.resultRows[1]
        self.assertEqual(row.itemID, 200)
        row.Run(row, "OnClick")
        self.assertEqual([(e.player, e.itemID) for e in ns.GetEntries().values()], [("나", 200)])
        self.assertTrue(seonip.share.IsEnabled(seonip.share))
        self.assertEqual(seonip.listLabel.text, "선입 목록 (1)")

        # 분배 이력: 공격대 선택 -> 검색 결과 클릭 -> 메모
        ns.UI.Toggle("history")
        self.assertEqual(frame.TitleText.text, "공격대 분배 이력")
        self.assertTrue(history.IsShown(history))
        self.assertFalse(seonip.IsShown(seonip))
        pick(history.instance, "하이잘 정상")
        history.search.SetText(history.search, "가시")
        row = history.resultRows[1]
        self.assertEqual(row.itemID, 100)
        row.Run(row, "OnClick")
        sessions = ns.History.GetSessions()
        self.assertEqual(len(sessions), 1)
        self.assertTrue(ns.History.GetSessionTitle(sessions[1]).endswith(" 하이잘 정상"))
        self.assertEqual(sessions[1].instanceID, "HYJAL")
        self.assertEqual(history.selectedIndex, 1)
        history.note.SetText(history.note, "주사위 98")
        history.note.Run(history.note, "OnEnterPressed")
        self.assertEqual(sessions[1].entries[1].note, "주사위 98")
        self.assertIn("주사위 98", history.entryRows[1].text.text)
        self.assertEqual(menu(history.session)[0][0], "radio")
        self.ui.party[1], self.ui.party[2] = "법사", "도적"
        history.note.SetText(history.note, "1,500골")
        history.note.Run(history.note, "OnEnterPressed")
        self.assertEqual(history.people.text, "1")
        history.people.SetText(history.people, "3")
        history.people.Run(history.people, "OnEnterPressed")
        self.assertEqual(history.split.text, "합계 1,500골 · 3명 · 인당 500골")
        self.assertEqual(len(ns.GetEntries()), 1)

        # 같은 탭을 다시 부르면 닫힌다
        ns.UI.Toggle("history")
        self.assertFalse(frame.IsShown(frame))

    def test_trade_in_raid_lands_in_the_same_run_as_manual_records(self):
        lua, stub, self.ui, ns = load_ui()
        stub.zones[2981] = "하이잘 정상"
        stub.instance.name, stub.instance.type, stub.instance.id = "하이잘 정상", "raid", 2981
        stub.inRaid = True
        ns.UI.Toggle("history")
        _, _, history = self.panels(lua)
        self.assertEqual(ns.History.GetSelectedInstance(), "HYJAL")
        ns.History.Record("법사", 300, None, "", "HYJAL")
        ns.History.Record("도적", 100)
        self.assertEqual(len(ns.History.GetSessions()), 1)
        ns.UI.Refresh()
        self.assertTrue(history.entryRows[2].IsShown(history.entryRows[2]))
        history.entryRows[1].remove.Run(history.entryRows[1].remove, "OnClick")
        self.assertEqual(len(ns.History.GetSessions()[1].entries), 1)
        history.delete.Run(history.delete, "OnClick")
        self.assertEqual(len(ns.History.GetSessions()), 0)
        self.assertEqual(len(self.ui.confirmed), 1)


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

    def test_supplement_adds_raids_and_joins_by_instance_id(self):
        supplement = [
            {"key": "SHADOW", "name_en": "Other Name", "ids": [33], "status": "live", "items": [200, 900]},
            {"key": "HYJAL", "name_en": "Hyjal Summit", "ids": [2981], "status": "live", "items": [500]},
        ]
        merged = build_data.merge(self.BASE, [], supplement)
        self.assertEqual([inst["key"] for inst in merged], ["SFK", "HYJAL"])
        self.assertEqual(sorted(merged[0]["items"]), [100, 200, 900])
        self.assertEqual(merged[0]["status"], "beta")
        _, _, ns = load_addon(build_data.render(merged))
        self.assertFalse(ns.IsRaid("SFK"))
        self.assertFalse(ns.IsRaid("HYJAL"))
        supplement[1]["kind"] = "raid"
        _, _, ns = load_addon(build_data.render(build_data.merge(self.BASE, [], supplement)))
        self.assertTrue(ns.IsRaid("HYJAL"))
        extra = [{"key": "HYJAL", "remove": [500], "items": [501]}]
        merged = build_data.merge(self.BASE, extra, supplement)
        self.assertEqual(sorted(merged[1]["items"]), [501])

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


class ChangelogTest(unittest.TestCase):
    TEXT = "# 변경 이력\n\n## 0.3.1\n\n- 첫 줄\n\n## 0.3.0\n\n- 옛 줄\n"

    def test_versions(self):
        self.assertEqual(changelog.top_version(self.TEXT), "0.3.1")
        self.assertEqual(changelog.next_patch("0.3.9"), "0.3.10")

    def test_add_creates_new_section_on_top(self):
        text = changelog.add_entry(self.TEXT, "0.3.2", "새 줄")
        self.assertEqual(changelog.top_version(text), "0.3.2")
        self.assertTrue(text.startswith("# 변경 이력\n\n## 0.3.2\n\n- 새 줄\n\n## 0.3.1\n\n- 첫 줄\n"))

    def test_add_appends_to_existing_top_section(self):
        text = changelog.add_entry(self.TEXT, "0.3.1", "둘째 줄")
        self.assertIn("## 0.3.1\n\n- 첫 줄\n- 둘째 줄\n\n## 0.3.0\n", text)
        self.assertEqual(text.count("## 0.3.1"), 1)


class DiffDataTest(unittest.TestCase):
    def test_reports_added_and_removed_per_instance(self):
        old = {"BRD": {"key": "BRD", "name_en": "Blackrock Depths", "items": [1, 2]},
               "SFK": {"key": "SFK", "name_en": "Shadowfang Keep", "items": [9]}}
        new = {"BRD": {"key": "BRD", "name_en": "Blackrock Depths", "items": [2, 3]},
               "SFK": {"key": "SFK", "name_en": "Shadowfang Keep", "items": [9]}}
        changes = diff_data.diff(old, new)
        self.assertEqual(changes, [("Blackrock Depths", [3], [1])])
        text = diff_data.render(changes, {3: "Golem Heart"})
        self.assertIn("### Blackrock Depths (+1 / -1)", text)
        self.assertIn("- 추가: 3 Golem Heart", text)
        self.assertIn("- 제거: 1", text)
        self.assertEqual(diff_data.render([], {}), "드랍 목록 변경 없음")


if __name__ == "__main__":
    unittest.main()
