local _, ns = ...

-- 창 하나에 탭 두 개(선입 / 공격대 분배 이력)를 두고, 두 탭이 같은 패널 틀을 쓴다.
local UI = {}
ns.UI = UI

local ROW_HEIGHT = 20
local WIDTH, HEIGHT = 400, 530
local TOP = -58 -- 탭 아래 첫 줄의 위치

local frame, exportFrame
local tabs, tabOrder = {}, {}
local activeTab
local refreshQueued = false

function UI.ItemText(itemID, fallbackName)
	return ns.GetItemLink(itemID) or fallbackName or ("아이템 #" .. itemID .. " (불러오는 중)")
end

local function ShowItemTooltip(owner, itemID)
	if not itemID then
		return
	end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetItemByID(itemID)
	GameTooltip:Show()
end

local function GetGroupNames()
	local names, seen = {}, {}
	local function Add(name)
		if name and name ~= "" and not seen[name] then
			seen[name] = true
			names[#names + 1] = name
		end
	end
	Add(UnitName("player"))
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do
			Add((GetRaidRosterInfo(i)))
		end
	elseif IsInGroup() then
		for i = 1, GetNumGroupMembers() - 1 do
			Add((UnitName("party" .. i)))
		end
	end
	return names
end

local function CreateRow(parent)
	local row = CreateFrame("Button", nil, parent)
	row:SetHeight(ROW_HEIGHT)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.text:SetPoint("LEFT", 4, 0)
	row.text:SetPoint("RIGHT", -4, 0)
	row.text:SetJustifyH("LEFT")
	row.text:SetWordWrap(false)
	row:SetScript("OnEnter", function(self)
		ShowItemTooltip(self, self.itemID)
	end)
	row:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	return row
end

function UI.CreateLabel(parent, text)
	local label = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetText(text)
	return label
end

function UI.CreateButton(parent, text, width)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(width, 24)
	button:SetText(text)
	return button
end

-- 인스턴스 선택 → 사람 선택 → 아이템 검색 → 목록. 두 탭이 함께 쓰는 틀.
-- cfg: instanceLabel, playerLabel, raidsFirst, resultRows, entryRows, listGap, selectable,
--      unassignedLabel, getInstance(), setInstance(key), add(panel, player, itemID), entries(), entryText(entry),
--      remove(index), listTitle(count), onShow(panel), onRefresh(panel, entries)
function UI.CreatePanel(parent, cfg)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetAllPoints(parent)
	panel:Hide()
	panel.cfg = cfg
	panel.offset = 0

	local inner = WIDTH - 32

	local function EnsureSelectedPlayer()
		local names = GetGroupNames()
		for _, name in ipairs(names) do
			if name == panel.selectedPlayer then
				return
			end
		end
		panel.selectedPlayer = names[1]
	end

	function panel.AddItem(itemID)
		EnsureSelectedPlayer()
		local ok, err = cfg.add(panel, panel.selectedPlayer, itemID)
		if not ok then
			ns.Print(err)
			return false
		end
		panel.offset = math.max(0, #cfg.entries() - cfg.entryRows)
		panel.Refresh()
		return true
	end

	-- 인스턴스
	local instanceLabel = UI.CreateLabel(panel, cfg.instanceLabel)
	instanceLabel:SetPoint("TOPLEFT", 16, TOP - 6)
	panel.instance = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
	panel.instance:SetPoint("TOPLEFT", 70, TOP)
	panel.instance:SetWidth(inner - 54)
	panel.instance:SetupMenu(function(_, root)
		local currentID, currentName = ns.GetCurrentInstance()
		if currentID and not ns.bundledByID[currentID] and not ns.db.learned[currentID] then
			root:CreateButton("현재 인스턴스 추가: " .. tostring(currentName), function()
				cfg.setInstance(ns.RegisterCurrentInstance())
				panel.Refresh()
			end)
		end
		local function AddInstance(key)
			local name = key == ns.UNASSIGNED and cfg.unassignedLabel or ns.GetInstanceName(key)
			root:CreateRadio(name, function(k)
				return cfg.getInstance() == k
			end, function(k)
				cfg.setInstance(k)
				panel.Refresh()
			end, key)
		end
		local list = ns.GetInstanceList()
		local function AddGroup(title, raid)
			root:CreateTitle(title)
			for _, key in ipairs(list) do
				if key ~= ns.UNASSIGNED and ns.IsRaid(key) == raid then
					AddInstance(key)
				end
			end
		end
		AddInstance(ns.UNASSIGNED)
		if cfg.raidsFirst then
			AddGroup("공격대", true)
			AddGroup("던전", false)
		else
			AddGroup("던전", false)
			AddGroup("공격대", true)
		end
		root:SetScrollMode(400)
	end)

	-- 사람
	local playerLabel = UI.CreateLabel(panel, cfg.playerLabel)
	playerLabel:SetPoint("TOPLEFT", 16, TOP - 36)
	panel.player = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
	panel.player:SetPoint("TOPLEFT", 70, TOP - 30)
	panel.player:SetWidth(inner - 54)
	panel.player:SetupMenu(function(_, root)
		EnsureSelectedPlayer()
		for _, name in ipairs(GetGroupNames()) do
			root:CreateRadio(name, function(n)
				return panel.selectedPlayer == n
			end, function(n)
				panel.selectedPlayer = n
			end, name)
		end
	end)

	-- 검색
	panel.search = CreateFrame("EditBox", nil, panel, "SearchBoxTemplate")
	panel.search:SetSize(inner - 4, 22)
	panel.search:SetPoint("TOPLEFT", 20, TOP - 62)
	panel.search:SetAutoFocus(false)
	if panel.search.Instructions then
		panel.search.Instructions:SetText("아이템 이름 검색 · 링크 Shift+클릭 · ID 입력 후 Enter")
	end
	panel.search:HookScript("OnTextChanged", function()
		panel.RefreshResults()
	end)
	panel.search:SetScript("OnEnterPressed", function(self)
		local itemID = ns.ParseItemInput(self:GetText())
		if itemID and panel.AddItem(itemID) then
			self:SetText("")
		end
		self:ClearFocus()
	end)
	panel.search:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)

	-- 검색 결과
	panel.resultInfo = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	panel.resultInfo:SetPoint("TOPLEFT", 18, TOP - 90)
	panel.resultInfo:SetPoint("RIGHT", -18, 0)
	panel.resultInfo:SetJustifyH("LEFT")
	panel.resultRows = {}
	for i = 1, cfg.resultRows do
		local row = CreateRow(panel)
		row:SetScript("OnClick", function(self)
			if self.itemID then
				panel.AddItem(self.itemID)
			end
		end)
		row:SetPoint("TOPLEFT", 16, TOP - 106 - (i - 1) * ROW_HEIGHT)
		row:SetPoint("RIGHT", -16, 0)
		panel.resultRows[i] = row
	end

	-- 목록
	panel.listTop = TOP - 106 - cfg.resultRows * ROW_HEIGHT - 12
	if cfg.listTitle then
		panel.listLabel = UI.CreateLabel(panel, "")
		panel.listLabel:SetPoint("TOPLEFT", 16, panel.listTop)
	end
	local rowsTop = panel.listTop - (cfg.listGap or 18)
	panel.entryRows = {}
	for i = 1, cfg.entryRows do
		local row = CreateRow(panel)
		row:SetPoint("TOPLEFT", 16, rowsTop - (i - 1) * ROW_HEIGHT)
		row:SetPoint("RIGHT", -40, 0)
		if cfg.selectable then
			row.selected = row:CreateTexture(nil, "BACKGROUND")
			row.selected:SetAllPoints()
			row.selected:SetColorTexture(1, 0.82, 0, 0.15)
			row.selected:Hide()
			row:SetScript("OnClick", function(self)
				panel.selectedIndex = self.entryIndex
				panel.Refresh()
			end)
		end
		row.remove = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
		row.remove:SetSize(22, 18)
		row.remove:SetText("X")
		row.remove:SetPoint("LEFT", row, "RIGHT", 2, 0)
		row.remove:SetScript("OnClick", function()
			if row.entryIndex and cfg.remove(row.entryIndex) then
				panel.selectedIndex = nil
				panel.Refresh()
			end
		end)
		panel.entryRows[i] = row
	end
	panel.rowsBottom = rowsTop - cfg.entryRows * ROW_HEIGHT
	panel:EnableMouseWheel(true)
	panel:SetScript("OnMouseWheel", function(_, delta)
		local maxOffset = math.max(0, #cfg.entries() - cfg.entryRows)
		panel.offset = math.min(maxOffset, math.max(0, panel.offset - delta))
		panel.RefreshEntries()
	end)

	function panel.RefreshResults()
		local key = cfg.getInstance()
		local results, pending = ns.Search(key, panel.search:GetText())
		for i = 1, cfg.resultRows do
			local row = panel.resultRows[i]
			local result = results[i]
			if result then
				row.itemID = result.itemID
				row.text:SetText(UI.ItemText(result.itemID, result.name))
				row:Show()
			else
				row.itemID = nil
				row:Hide()
			end
		end

		local info
		if #ns.GetCandidates(key) == 0 then
			info = "등록된 드랍 목록이 없습니다. 링크나 ID로 넣어 주세요."
		elseif #results > cfg.resultRows then
			info = string.format("%d개 중 %d개 표시 · 검색어로 좁혀 주세요", #results, cfg.resultRows)
		elseif #results == 0 and pending == 0 then
			info = "검색 결과가 없습니다."
		else
			info = string.format("검색 결과 %d개", #results)
		end
		if pending > 0 then
			info = info .. string.format(" (불러오는 중 %d개)", pending)
		end
		local note = ns.GetInstanceNote(key)
		if note then
			info = info .. " · " .. note
		end
		panel.resultInfo:SetText(info)
	end

	function panel.RefreshEntries()
		local entries = cfg.entries()
		panel.offset = math.min(panel.offset, math.max(0, #entries - cfg.entryRows))
		if panel.selectedIndex and not entries[panel.selectedIndex] then
			panel.selectedIndex = nil
		end
		for i = 1, cfg.entryRows do
			local row = panel.entryRows[i]
			local index = i + panel.offset
			local entry = entries[index]
			if entry then
				row.itemID = entry.itemID
				row.entryIndex = index
				row.text:SetText(cfg.entryText(entry))
				if row.selected then
					row.selected:SetShown(index == panel.selectedIndex)
				end
				row:Show()
				row.remove:Show()
			else
				row.itemID = nil
				row.entryIndex = nil
				row:Hide()
				row.remove:Hide()
			end
		end
		if panel.listLabel then
			panel.listLabel:SetText(cfg.listTitle(#entries))
		end
		if cfg.onRefresh then
			cfg.onRefresh(panel, entries)
		end
	end

	function panel.Refresh()
		EnsureSelectedPlayer()
		panel.instance:GenerateMenu()
		panel.player:GenerateMenu()
		panel.RefreshResults()
		panel.RefreshEntries()
	end

	return panel
end

-- 탭 등록. factory(frame) 은 창이 처음 열릴 때 한 번 불려 패널을 만든다.
function UI.RegisterTab(id, label, title, width, factory)
	tabs[id] = { id = id, label = label, title = title, width = width, factory = factory }
	tabOrder[#tabOrder + 1] = id
end

function UI.SelectTab(id)
	if not tabs[id] then
		id = tabOrder[1]
	end
	activeTab = id
	ns.db.tab = id
	for _, tabID in ipairs(tabOrder) do
		local tab = tabs[tabID]
		local active = tabID == id
		tab.panel:SetShown(active)
		if active then
			tab.button:LockHighlight()
		else
			tab.button:UnlockHighlight()
		end
	end
	if frame.TitleText then
		frame.TitleText:SetText(tabs[id].title)
	end
	local panel = tabs[id].panel
	if panel.cfg.onShow then
		panel.cfg.onShow(panel)
	end
	ns.RequestCandidateData(panel.cfg.getInstance())
	panel.Refresh()
end

local function ActivePanel()
	return activeTab and tabs[activeTab].panel
end

local function Build()
	frame = CreateFrame("Frame", "SeonipFrame", UIParent, "BasicFrameTemplateWithInset")
	frame:SetSize(WIDTH, HEIGHT)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("HIGH")
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:Hide()
	tinsert(UISpecialFrames, "SeonipFrame")

	local previous
	for _, id in ipairs(tabOrder) do
		local tab = tabs[id]
		tab.button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
		tab.button:SetSize(tab.width, 22)
		tab.button:SetText(tab.label)
		if previous then
			tab.button:SetPoint("LEFT", previous, "RIGHT", 4, 0)
		else
			tab.button:SetPoint("TOPLEFT", 16, -28)
		end
		tab.button:SetScript("OnClick", function()
			UI.SelectTab(id)
		end)
		previous = tab.button
		tab.panel = tab.factory(frame)
	end

	frame:SetScript("OnShow", function()
		UI.SelectTab(activeTab or ns.db.tab)
	end)

	-- 검색창에 포커스가 있을 때 아이템을 Shift+클릭하면 바로 목록에 넣는다.
	if ChatFrameUtil and ChatFrameUtil.InsertLink then
		hooksecurefunc(ChatFrameUtil, "InsertLink", function(link)
			local panel = ActivePanel()
			if frame:IsShown() and panel and panel.search:HasFocus() and type(link) == "string" then
				local itemID = ns.ParseItemInput(link)
				if itemID and panel.AddItem(itemID) then
					panel.search:SetText("")
				end
			end
		end)
	end
end

function UI.Refresh()
	local panel = frame and ActivePanel()
	if panel then
		panel.Refresh()
	end
end

-- 이벤트가 몰려도 한 번만 다시 그린다.
function UI.RequestRefresh()
	if not frame or not frame:IsShown() or refreshQueued then
		return
	end
	refreshQueued = true
	C_Timer.After(0.2, function()
		refreshQueued = false
		if frame:IsShown() then
			UI.Refresh()
		end
	end)
end

-- tab 을 주면 그 탭을 연다. 이미 그 탭이 열려 있으면 닫는다.
function UI.Toggle(tab)
	if not frame then
		Build()
	end
	if tab and tabs[tab] and (not frame:IsShown() or activeTab ~= tab) then
		activeTab = tab
		if frame:IsShown() then
			UI.SelectTab(tab)
		else
			frame:Show()
		end
		return
	end
	frame:SetShown(not frame:IsShown())
end

function UI.ShowText(title, text)
	if not exportFrame then
		exportFrame = CreateFrame("Frame", "SeonipExportFrame", UIParent, "BasicFrameTemplateWithInset")
		exportFrame:SetSize(460, 320)
		exportFrame:SetPoint("CENTER")
		exportFrame:SetFrameStrata("DIALOG")
		tinsert(UISpecialFrames, "SeonipExportFrame")

		local scroll = CreateFrame("ScrollFrame", nil, exportFrame, "UIPanelScrollFrameTemplate")
		scroll:SetPoint("TOPLEFT", 12, -32)
		scroll:SetPoint("BOTTOMRIGHT", -32, 12)
		local edit = CreateFrame("EditBox", nil, scroll)
		edit:SetMultiLine(true)
		edit:SetAutoFocus(false)
		edit:SetFontObject("ChatFontNormal")
		edit:SetWidth(400)
		edit:SetScript("OnEscapePressed", function()
			exportFrame:Hide()
		end)
		scroll:SetScrollChild(edit)
		exportFrame.edit = edit
	end
	if exportFrame.TitleText then
		exportFrame.TitleText:SetText(title)
	end
	exportFrame.edit:SetText(text)
	exportFrame:Show()
	exportFrame.edit:SetFocus()
	exportFrame.edit:HighlightText()
end

--------------------------------------------------------------------------------
-- 선입 탭
--------------------------------------------------------------------------------

UI.RegisterTab("seonip", "선입", "선입 목록", 80, function(parent)
	local panel = UI.CreatePanel(parent, {
		instanceLabel = "던전",
		playerLabel = "선입자",
		raidsFirst = false,
		resultRows = 7,
		entryRows = 7,
		getInstance = ns.GetSelectedInstance,
		setInstance = ns.SelectInstance,
		add = function(_, player, itemID)
			return ns.AddEntry(player, itemID)
		end,
		entries = ns.GetEntries,
		entryText = function(entry)
			return entry.player .. " - " .. UI.ItemText(entry.itemID)
		end,
		remove = ns.RemoveEntry,
		listTitle = function(count)
			return string.format("선입 목록 (%d)", count)
		end,
		onShow = function()
			if ns.GetSelectedInstance() == ns.UNASSIGNED and #ns.GetEntries() == 0 then
				local current = ns.RegisterCurrentInstance()
				if current then
					ns.SelectInstance(current)
				end
			end
		end,
		onRefresh = function(panel, entries)
			panel.share:SetEnabled(#entries > 0)
			panel.copy:SetEnabled(#entries > 0)
		end,
	})

	panel.share = UI.CreateButton(panel, "공유", 90)
	panel.share:SetPoint("BOTTOMRIGHT", -16, 14)
	panel.share:SetScript("OnClick", function()
		ns.Share()
	end)

	panel.copy = UI.CreateButton(panel, "복사", 70)
	panel.copy:SetPoint("RIGHT", panel.share, "LEFT", -6, 0)
	panel.copy:SetScript("OnClick", function()
		UI.ShowText("선입 아이템 이름 - 복사 (Ctrl+C)", ns.BuildCopyText())
	end)

	panel.clear = UI.CreateButton(panel, "초기화", 70)
	panel.clear:SetPoint("BOTTOMLEFT", 16, 14)
	panel.clear:SetScript("OnClick", function()
		if #ns.GetEntries() == 0 then
			return
		end
		StaticPopup_ShowGenericConfirmation("선입 목록을 모두 지울까요?", function()
			ns.ClearEntries()
			panel.offset = 0
			panel.Refresh()
		end)
	end)

	return panel
end)
