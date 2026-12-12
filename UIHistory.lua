local _, ns = ...

-- 공격대 분배 이력 탭. 선입 탭과 같은 틀에 지난 기록 선택과 메모 칸을 더한다.
local History = ns.History
local UI = ns.UI

local selectedSession

local function CurrentSession()
	local sessions = History.GetSessions()
	for _, session in ipairs(sessions) do
		if session == selectedSession then
			return session
		end
	end
	selectedSession = sessions[1]
	return selectedSession
end

-- 고른 공격대의 가장 최근 기록을 보여 준다.
local function ShowSessionFor(key)
	for _, session in ipairs(History.GetSessions()) do
		if session.instanceID == key then
			selectedSession = session
			return
		end
	end
end

-- 거래 자동 기록처럼 창 밖에서 생긴 기록도 바로 보이게 한다.
History.onRecord = function(session)
	selectedSession = session
end

UI.RegisterTab("history", "공격대 분배 이력", "공격대 분배 이력", 140, function(parent)
	local panel
	panel = UI.CreatePanel(parent, {
		instanceLabel = "공격대",
		playerLabel = "받는 사람",
		unassignedLabel = "공격대 미지정 (지금 있는 곳 기준)",
		raidsFirst = true,
		resultRows = 5,
		entryRows = 6,
		listGap = 30,
		selectable = true,
		getInstance = History.GetSelectedInstance,
		setInstance = function(key)
			History.SelectInstance(key)
			ShowSessionFor(key)
			panel.selectedIndex, panel.offset = nil, 0
		end,
		add = function(self, player, itemID)
			local session, result = History.Record(player, itemID, nil, "", History.GetSelectedInstance())
			if not session then
				return false, result
			end
			selectedSession, self.selectedIndex = session, result
			return true
		end,
		entries = function()
			local session = CurrentSession()
			return session and session.entries or {}
		end,
		entryText = function(entry)
			local text = string.format("%s  %s - %s", date("%H:%M", entry.time), entry.player, History.GetEntryLink(entry))
			if entry.note ~= "" then
				text = text .. "  |cffaaaaaa" .. entry.note .. "|r"
			end
			return text
		end,
		remove = function(index)
			return History.RemoveEntry(CurrentSession(), index)
		end,
		onShow = function()
			if History.GetSelectedInstance() == ns.UNASSIGNED then
				local current = ns.RegisterCurrentInstance()
				if current then
					History.SelectInstance(current)
					ShowSessionFor(current)
				end
			end
		end,
		onRefresh = function(self, entries)
			local session = CurrentSession()
			local selected = self.selectedIndex and entries[self.selectedIndex]
			self.session:GenerateMenu()
			if not self.note:HasFocus() then
				self.note:SetText(selected and selected.note or "")
			end
			self.note:SetEnabled(selected ~= nil)
			if not self.people:HasFocus() then
				self.people:SetText(session and tostring(History.GetPeople(session)) or "")
			end
			self.people:SetEnabled(session ~= nil)
			self.split:SetText(session and History.BuildSplitLine(session) or "메모에 골드를 적으면 인당 금액을 계산합니다.")
			self.share:SetEnabled(#entries > 0)
			self.copy:SetEnabled(#entries > 0)
			self.delete:SetEnabled(session ~= nil)
		end,
	})

	-- 지난 기록 선택: 날짜와 공격대
	panel.session = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
	panel.session:SetPoint("TOPLEFT", 16, panel.listTop + 4)
	panel.session:SetWidth(368)
	panel.session:SetDefaultText("분배 기록 없음")
	panel.session:SetupMenu(function(_, root)
		for _, session in ipairs(History.GetSessions()) do
			local title = string.format("%s (%d)", History.GetSessionTitle(session), #session.entries)
			root:CreateRadio(title, function(s)
				return CurrentSession() == s
			end, function(s)
				selectedSession = s
				panel.selectedIndex, panel.offset = nil, 0
				panel.Refresh()
			end, session)
		end
		root:SetScrollMode(300)
	end)

	-- 선택한 줄의 메모
	local noteLabel = UI.CreateLabel(panel, "메모")
	noteLabel:SetPoint("TOPLEFT", 16, panel.rowsBottom - 12)
	panel.note = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
	panel.note:SetSize(310, 22)
	panel.note:SetPoint("TOPLEFT", 62, panel.rowsBottom - 6)
	panel.note:SetAutoFocus(false)
	panel.note.hint = panel.note:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	panel.note.hint:SetPoint("LEFT", 2, 0)
	panel.note.hint:SetText("줄을 고른 뒤 적고 Enter · 숫자는 골드로 계산")
	panel.note:HookScript("OnTextChanged", function(self)
		self.hint:SetShown(self:GetText() == "")
	end)
	panel.note:SetScript("OnEnterPressed", function(self)
		if panel.selectedIndex and History.SetNote(CurrentSession(), panel.selectedIndex, self:GetText()) then
			self:ClearFocus()
			panel.Refresh()
		else
			self:ClearFocus()
		end
	end)
	panel.note:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)

	-- 메모의 골드를 나눌 인원과 계산 결과
	local peopleLabel = UI.CreateLabel(panel, "인원")
	peopleLabel:SetPoint("TOPLEFT", 16, panel.rowsBottom - 40)
	panel.people = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
	panel.people:SetSize(36, 22)
	panel.people:SetPoint("TOPLEFT", 62, panel.rowsBottom - 34)
	panel.people:SetAutoFocus(false)
	panel.people:SetNumeric(true)
	panel.people:SetMaxLetters(3)
	local function SavePeople(self)
		History.SetPeople(CurrentSession(), self:GetText())
		self:ClearFocus()
		panel.Refresh()
	end
	panel.people:SetScript("OnEnterPressed", SavePeople)
	panel.people:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
		panel.Refresh()
	end)
	panel.split = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	panel.split:SetPoint("LEFT", panel.people, "RIGHT", 10, 0)
	panel.split:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
	panel.split:SetJustifyH("LEFT")
	panel.split:SetWordWrap(false)

	panel.share = UI.CreateButton(panel, "공유", 90)
	panel.share:SetPoint("BOTTOMRIGHT", -16, 14)
	panel.share:SetScript("OnClick", function()
		History.Share(CurrentSession())
	end)

	panel.copy = UI.CreateButton(panel, "복사", 70)
	panel.copy:SetPoint("RIGHT", panel.share, "LEFT", -6, 0)
	panel.copy:SetScript("OnClick", function()
		local session = CurrentSession()
		if session then
			UI.ShowText("공격대 분배 이력 - 복사 (Ctrl+C)", History.BuildCopyText(session))
		end
	end)

	panel.delete = UI.CreateButton(panel, "이 기록 삭제", 110)
	panel.delete:SetPoint("BOTTOMLEFT", 16, 14)
	panel.delete:SetScript("OnClick", function()
		local session = CurrentSession()
		if not session then
			return
		end
		StaticPopup_ShowGenericConfirmation(History.GetSessionTitle(session) .. " 기록을 지울까요?", function()
			History.RemoveSession(session)
			selectedSession = nil
			panel.selectedIndex, panel.offset = nil, 0
			panel.Refresh()
		end)
	end)

	return panel
end)
