local _, ns = ...

local UI = {}
ns.UI = UI

local RESULT_ROWS = 7
local ENTRY_ROWS = 7
local ROW_HEIGHT = 20
local WIDTH = 380

local frame, exportFrame
local selectedPlayer
local entryOffset = 0
local refreshQueued = false

local function ItemText(itemID, fallbackName)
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

local function EnsureSelectedPlayer()
	local names = GetGroupNames()
	for _, name in ipairs(names) do
		if name == selectedPlayer then
			return
		end
	end
	selectedPlayer = names[1]
end

local function AddItem(itemID)
	EnsureSelectedPlayer()
	local ok, err = ns.AddEntry(selectedPlayer, itemID)
	if not ok then
		ns.Print(err)
		return false
	end
	entryOffset = math.max(0, #ns.GetEntries() - ENTRY_ROWS)
	UI.Refresh()
	return true
end

local function CreateRow(parent, onClick)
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
	if onClick then
		row:SetScript("OnClick", onClick)
	end
	return row
end

local function CreateLabel(parent, text)
	local label = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetText(text)
	return label
end

local function Build()
	frame = CreateFrame("Frame", "SeonipFrame", UIParent, "BasicFrameTemplateWithInset")
	frame:SetSize(WIDTH, 520)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("HIGH")
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:Hide()
	if frame.TitleText then
		frame.TitleText:SetText("선입 목록")
	end
	tinsert(UISpecialFrames, "SeonipFrame")

	local inner = WIDTH - 32

	-- 던전
	local dungeonLabel = CreateLabel(frame, "던전")
	dungeonLabel:SetPoint("TOPLEFT", 16, -36)
	frame.dungeon = CreateFrame("DropdownButton", nil, frame, "WowStyle1DropdownTemplate")
	frame.dungeon:SetPoint("TOPLEFT", 70, -30)
	frame.dungeon:SetWidth(inner - 54)
	frame.dungeon:SetupMenu(function(_, root)
		local currentID, currentName = ns.GetCurrentInstance()
		if currentID and not ns.bundledByID[currentID] and not ns.db.learned[currentID] then
			root:CreateButton("현재 던전 추가: " .. tostring(currentName), function()
				ns.SelectInstance(ns.RegisterCurrentInstance())
				UI.Refresh()
			end)
		end
		for _, key in ipairs(ns.GetInstanceList()) do
			root:CreateRadio(ns.GetInstanceName(key), function(k)
				return ns.GetSelectedInstance() == k
			end, function(k)
				ns.SelectInstance(k)
				UI.Refresh()
			end, key)
		end
	end)

	-- 선입자
	local playerLabel = CreateLabel(frame, "선입자")
	playerLabel:SetPoint("TOPLEFT", 16, -66)
	frame.player = CreateFrame("DropdownButton", nil, frame, "WowStyle1DropdownTemplate")
	frame.player:SetPoint("TOPLEFT", 70, -60)
	frame.player:SetWidth(inner - 54)
	frame.player:SetupMenu(function(_, root)
		EnsureSelectedPlayer()
		for _, name in ipairs(GetGroupNames()) do
			root:CreateRadio(name, function(n)
				return selectedPlayer == n
			end, function(n)
				selectedPlayer = n
			end, name)
		end
	end)

	-- 검색
	frame.search = CreateFrame("EditBox", nil, frame, "SearchBoxTemplate")
	frame.search:SetSize(inner - 4, 22)
	frame.search:SetPoint("TOPLEFT", 20, -92)
	frame.search:SetAutoFocus(false)
	if frame.search.Instructions then
		frame.search.Instructions:SetText("아이템 이름 검색 · 링크 Shift+클릭 · ID 입력 후 Enter")
	end
	frame.search:HookScript("OnTextChanged", function()
		UI.RefreshResults()
	end)
	frame.search:SetScript("OnEnterPressed", function(self)
		local itemID = ns.ParseItemInput(self:GetText())
		if itemID and AddItem(itemID) then
			self:SetText("")
		end
		self:ClearFocus()
	end)
	frame.search:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)

	-- 검색 결과
	frame.resultInfo = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	frame.resultInfo:SetPoint("TOPLEFT", 18, -120)
	frame.resultInfo:SetPoint("RIGHT", -18, 0)
	frame.resultInfo:SetJustifyH("LEFT")
	frame.resultRows = {}
	for i = 1, RESULT_ROWS do
		local row = CreateRow(frame, function(self)
			if self.itemID then
				AddItem(self.itemID)
			end
		end)
		row:SetPoint("TOPLEFT", 16, -136 - (i - 1) * ROW_HEIGHT)
		row:SetPoint("RIGHT", -16, 0)
		frame.resultRows[i] = row
	end

	-- 선입 목록
	local listTop = -136 - RESULT_ROWS * ROW_HEIGHT - 12
	frame.listLabel = CreateLabel(frame, "선입 목록")
	frame.listLabel:SetPoint("TOPLEFT", 16, listTop)
	frame.entryRows = {}
	for i = 1, ENTRY_ROWS do
		local row = CreateRow(frame)
		row:SetPoint("TOPLEFT", 16, listTop - 18 - (i - 1) * ROW_HEIGHT)
		row:SetPoint("RIGHT", -40, 0)
		row.remove = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
		row.remove:SetSize(22, 18)
		row.remove:SetText("X")
		row.remove:SetPoint("LEFT", row, "RIGHT", 2, 0)
		row.remove:SetScript("OnClick", function()
			if row.entryIndex and ns.RemoveEntry(row.entryIndex) then
				UI.Refresh()
			end
		end)
		frame.entryRows[i] = row
	end
	frame:EnableMouseWheel(true)
	frame:SetScript("OnMouseWheel", function(_, delta)
		local maxOffset = math.max(0, #ns.GetEntries() - ENTRY_ROWS)
		entryOffset = math.min(maxOffset, math.max(0, entryOffset - delta))
		UI.RefreshEntries()
	end)

	-- 버튼
	frame.share = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.share:SetSize(90, 24)
	frame.share:SetPoint("BOTTOMRIGHT", -16, 14)
	frame.share:SetText("공유")
	frame.share:SetScript("OnClick", function()
		ns.Share()
	end)

	frame.copy = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.copy:SetSize(70, 24)
	frame.copy:SetPoint("RIGHT", frame.share, "LEFT", -6, 0)
	frame.copy:SetText("복사")
	frame.copy:SetScript("OnClick", function()
		UI.ShowText("선입 아이템 이름 - 복사 (Ctrl+C)", ns.BuildCopyText())
	end)

	frame.clear = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.clear:SetSize(70, 24)
	frame.clear:SetPoint("BOTTOMLEFT", 16, 14)
	frame.clear:SetText("초기화")

	frame.history = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.history:SetSize(90, 24)
	frame.history:SetPoint("LEFT", frame.clear, "RIGHT", 6, 0)
	frame.history:SetText("전달 이력")
	frame.history:SetScript("OnClick", function()
		ns.HistoryUI.Toggle()
	end)
	frame.clear:SetScript("OnClick", function()
		if #ns.GetEntries() == 0 then
			return
		end
		StaticPopup_ShowGenericConfirmation("선입 목록을 모두 지울까요?", function()
			ns.ClearEntries()
			entryOffset = 0
			UI.Refresh()
		end)
	end)

	frame:SetScript("OnShow", function()
		if ns.GetSelectedInstance() == ns.UNASSIGNED and #ns.GetEntries() == 0 then
			local current = ns.RegisterCurrentInstance()
			if current then
				ns.SelectInstance(current)
			end
		end
		ns.RequestCandidateData(ns.GetSelectedInstance())
		UI.Refresh()
	end)

	-- 검색창에 포커스가 있을 때 아이템을 Shift+클릭하면 바로 목록에 넣는다.
	if ChatFrameUtil and ChatFrameUtil.InsertLink then
		hooksecurefunc(ChatFrameUtil, "InsertLink", function(link)
			if frame:IsShown() and frame.search:HasFocus() and type(link) == "string" then
				local itemID = ns.ParseItemInput(link)
				if itemID and AddItem(itemID) then
					frame.search:SetText("")
				end
			end
		end)
	end
end

function UI.RefreshResults()
	if not frame then
		return
	end
	local key = ns.GetSelectedInstance()
	local results, pending = ns.Search(key, frame.search:GetText())
	for i = 1, RESULT_ROWS do
		local row = frame.resultRows[i]
		local result = results[i]
		if result then
			row.itemID = result.itemID
			row.text:SetText(ItemText(result.itemID, result.name))
			row:Show()
		else
			row.itemID = nil
			row:Hide()
		end
	end

	local info
	if #ns.GetCandidates(key) == 0 then
		info = "등록된 드랍 목록이 없습니다. 링크나 ID로 넣어 주세요."
	elseif #results > RESULT_ROWS then
		info = string.format("%d개 중 %d개 표시 · 검색어로 좁혀 주세요", #results, RESULT_ROWS)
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
	frame.resultInfo:SetText(info)
end

function UI.RefreshEntries()
	if not frame then
		return
	end
	local entries = ns.GetEntries()
	entryOffset = math.min(entryOffset, math.max(0, #entries - ENTRY_ROWS))
	for i = 1, ENTRY_ROWS do
		local row = frame.entryRows[i]
		local index = i + entryOffset
		local entry = entries[index]
		if entry then
			row.itemID = entry.itemID
			row.entryIndex = index
			row.text:SetText(entry.player .. " - " .. ItemText(entry.itemID))
			row:Show()
			row.remove:Show()
		else
			row.itemID = nil
			row.entryIndex = nil
			row:Hide()
			row.remove:Hide()
		end
	end
	frame.listLabel:SetText(string.format("선입 목록 (%d)", #entries))
	frame.share:SetEnabled(#entries > 0)
	frame.copy:SetEnabled(#entries > 0)
end

function UI.Refresh()
	if not frame then
		return
	end
	EnsureSelectedPlayer()
	frame.dungeon:GenerateMenu()
	frame.player:GenerateMenu()
	UI.RefreshResults()
	UI.RefreshEntries()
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

function UI.Toggle()
	if not frame then
		Build()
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
