local _, ns = ...

local History = ns.History
local HistoryUI = {}
ns.HistoryUI = HistoryUI

local ROWS = 9
local ROW_HEIGHT = 20
local WIDTH = 440

local frame
local selectedSession
local selectedIndex
local offset = 0

local function CurrentSession()
	local sessions = History.GetSessions()
	for _, session in ipairs(sessions) do
		if session == selectedSession then
			return session
		end
	end
	selectedSession = sessions[1]
	selectedIndex = nil
	offset = 0
	return selectedSession
end

local function CreateInput(parent, width, hint)
	local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	box:SetSize(width, 22)
	box:SetAutoFocus(false)
	box.hint = box:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	box.hint:SetPoint("LEFT", 2, 0)
	box.hint:SetText(hint)
	box:HookScript("OnTextChanged", function(self)
		self.hint:SetShown(self:GetText() == "")
	end)
	box:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	return box
end

local function Build()
	frame = CreateFrame("Frame", "SeonipHistoryFrame", UIParent, "BasicFrameTemplateWithInset")
	frame:SetSize(WIDTH, 420)
	if SeonipFrame and SeonipFrame:IsShown() then
		frame:SetPoint("TOPLEFT", SeonipFrame, "TOPRIGHT", 4, 0)
	else
		frame:SetPoint("CENTER", 200, 0)
	end
	frame:SetFrameStrata("HIGH")
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:Hide()
	if frame.TitleText then
		frame.TitleText:SetText("전달 이력")
	end
	tinsert(UISpecialFrames, "SeonipHistoryFrame")

	local inner = WIDTH - 32

	-- 묶음 선택: 날짜와 인스턴스
	frame.session = CreateFrame("DropdownButton", nil, frame, "WowStyle1DropdownTemplate")
	frame.session:SetPoint("TOPLEFT", 16, -30)
	frame.session:SetWidth(inner)
	frame.session:SetDefaultText("기록 없음")
	frame.session:SetupMenu(function(_, root)
		for _, session in ipairs(History.GetSessions()) do
			local title = string.format("%s (%d)", History.GetSessionTitle(session), #session.entries)
			root:CreateRadio(title, function(s)
				return CurrentSession() == s
			end, function(s)
				selectedSession, selectedIndex, offset = s, nil, 0
				HistoryUI.Refresh()
			end, session)
		end
	end)

	-- 이력 목록
	frame.rows = {}
	for i = 1, ROWS do
		local row = CreateFrame("Button", nil, frame)
		row:SetHeight(ROW_HEIGHT)
		row:SetPoint("TOPLEFT", 16, -62 - (i - 1) * ROW_HEIGHT)
		row:SetPoint("RIGHT", -40, 0)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row.selected = row:CreateTexture(nil, "BACKGROUND")
		row.selected:SetAllPoints()
		row.selected:SetColorTexture(1, 0.82, 0, 0.15)
		row.selected:Hide()
		row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.text:SetPoint("LEFT", 4, 0)
		row.text:SetPoint("RIGHT", -4, 0)
		row.text:SetJustifyH("LEFT")
		row.text:SetWordWrap(false)
		row:SetScript("OnEnter", function(self)
			if self.itemID then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetItemByID(self.itemID)
				GameTooltip:Show()
			end
		end)
		row:SetScript("OnLeave", function()
			GameTooltip:Hide()
		end)
		row:SetScript("OnClick", function(self)
			selectedIndex = self.entryIndex
			HistoryUI.Refresh()
		end)
		row.remove = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
		row.remove:SetSize(22, 18)
		row.remove:SetText("X")
		row.remove:SetPoint("LEFT", row, "RIGHT", 2, 0)
		row.remove:SetScript("OnClick", function()
			if History.RemoveEntry(CurrentSession(), row.entryIndex) then
				selectedIndex = nil
				HistoryUI.Refresh()
			end
		end)
		frame.rows[i] = row
	end
	frame:EnableMouseWheel(true)
	frame:SetScript("OnMouseWheel", function(_, delta)
		local session = CurrentSession()
		local maxOffset = math.max(0, (session and #session.entries or 0) - ROWS)
		offset = math.min(maxOffset, math.max(0, offset - delta))
		HistoryUI.Refresh()
	end)

	local bottom = -62 - ROWS * ROW_HEIGHT - 10

	-- 선택한 줄의 메모
	frame.noteLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.noteLabel:SetPoint("TOPLEFT", 16, bottom - 4)
	frame.noteLabel:SetText("메모")
	frame.note = CreateInput(frame, inner - 50, "줄을 고른 뒤 적고 Enter")
	frame.note:SetPoint("TOPLEFT", 62, bottom)
	frame.note:SetScript("OnEnterPressed", function(self)
		if selectedIndex and History.SetNote(CurrentSession(), selectedIndex, self:GetText()) then
			HistoryUI.Refresh()
		end
		self:ClearFocus()
	end)

	-- 직접 추가
	frame.addLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.addLabel:SetPoint("TOPLEFT", 16, bottom - 34)
	frame.addLabel:SetText("추가")
	frame.addPlayer = CreateInput(frame, 100, "받는 사람")
	frame.addPlayer:SetPoint("TOPLEFT", 62, bottom - 30)
	frame.addItem = CreateInput(frame, inner - 50 - 100 - 64, "아이템 링크 · ID")
	frame.addItem:SetPoint("LEFT", frame.addPlayer, "RIGHT", 8, 0)
	frame.addButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.addButton:SetSize(50, 22)
	frame.addButton:SetPoint("LEFT", frame.addItem, "RIGHT", 6, 0)
	frame.addButton:SetText("추가")
	local function AddManual()
		local text = frame.addItem:GetText()
		local link = text:find("|H", 1, true) and text or nil
		local session, result = History.Record(frame.addPlayer:GetText(), ns.ParseItemInput(text), link)
		if not session then
			ns.Print(result)
			return
		end
		selectedSession, selectedIndex = session, result
		offset = math.max(0, #session.entries - ROWS)
		frame.addItem:SetText("")
		frame.addItem:ClearFocus()
		HistoryUI.Refresh()
	end
	frame.addButton:SetScript("OnClick", AddManual)
	frame.addItem:SetScript("OnEnterPressed", AddManual)

	-- 버튼
	frame.share = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.share:SetSize(90, 24)
	frame.share:SetPoint("BOTTOMRIGHT", -16, 14)
	frame.share:SetText("공유")
	frame.share:SetScript("OnClick", function()
		History.Share(CurrentSession())
	end)

	frame.copy = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.copy:SetSize(70, 24)
	frame.copy:SetPoint("RIGHT", frame.share, "LEFT", -6, 0)
	frame.copy:SetText("복사")
	frame.copy:SetScript("OnClick", function()
		local session = CurrentSession()
		if session then
			ns.UI.ShowText("전달 이력 - 복사 (Ctrl+C)", History.BuildCopyText(session))
		end
	end)

	frame.delete = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.delete:SetSize(110, 24)
	frame.delete:SetPoint("BOTTOMLEFT", 16, 14)
	frame.delete:SetText("이 기록 삭제")
	frame.delete:SetScript("OnClick", function()
		local session = CurrentSession()
		if not session then
			return
		end
		StaticPopup_ShowGenericConfirmation(History.GetSessionTitle(session) .. " 기록을 지울까요?", function()
			History.RemoveSession(session)
			selectedSession, selectedIndex, offset = nil, nil, 0
			HistoryUI.Refresh()
		end)
	end)

	frame:SetScript("OnShow", function()
		HistoryUI.Refresh()
	end)

	-- 아이템 칸에 포커스가 있을 때 Shift+클릭한 링크를 넣는다.
	if ChatFrameUtil and ChatFrameUtil.InsertLink then
		hooksecurefunc(ChatFrameUtil, "InsertLink", function(link)
			if frame:IsShown() and frame.addItem:HasFocus() and type(link) == "string" then
				frame.addItem:SetText(link)
			end
		end)
	end
end

function HistoryUI.Refresh()
	if not frame or not frame:IsShown() then
		return
	end
	local session = CurrentSession()
	local entries = session and session.entries or {}
	offset = math.min(offset, math.max(0, #entries - ROWS))
	if selectedIndex and not entries[selectedIndex] then
		selectedIndex = nil
	end
	frame.session:GenerateMenu()

	for i = 1, ROWS do
		local row = frame.rows[i]
		local index = i + offset
		local entry = entries[index]
		if entry then
			row.itemID = entry.itemID
			row.entryIndex = index
			local text = string.format("%s  %s - %s", date("%H:%M", entry.time), entry.player, History.GetEntryLink(entry))
			if entry.note ~= "" then
				text = text .. "  |cffaaaaaa" .. entry.note .. "|r"
			end
			row.text:SetText(text)
			row.selected:SetShown(index == selectedIndex)
			row:Show()
			row.remove:Show()
		else
			row.itemID, row.entryIndex = nil, nil
			row:Hide()
			row.remove:Hide()
		end
	end

	local selected = selectedIndex and entries[selectedIndex]
	if not frame.note:HasFocus() then
		frame.note:SetText(selected and selected.note or "")
	end
	frame.note:SetEnabled(selected ~= nil)
	frame.share:SetEnabled(#entries > 0)
	frame.copy:SetEnabled(#entries > 0)
	frame.delete:SetEnabled(session ~= nil)
end

function HistoryUI.Toggle()
	if not frame then
		Build()
	end
	frame:SetShown(not frame:IsShown())
end
