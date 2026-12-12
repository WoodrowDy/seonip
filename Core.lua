local ADDON_NAME, ns = ...

ns.UNASSIGNED = 0

local PREFIX = "|cff33ff99선입|r: "
local SEND_INTERVAL = 0.3
local LINK_TIMEOUT = 3

local function Print(msg)
	print(PREFIX .. tostring(msg))
end
ns.Print = Print

local function Trim(s)
	return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

--------------------------------------------------------------------------------
-- 저장 데이터
--------------------------------------------------------------------------------

function ns.InitDB()
	SeonipDB = SeonipDB or {}
	local db = SeonipDB
	db.session = db.session or {}
	db.session.instance = db.session.instance or ns.UNASSIGNED
	db.session.entries = db.session.entries or {}
	db.learned = db.learned or {}
	ns.db = db
	if ns.History then
		ns.History.Init()
	end

	ns.bundled = {}
	ns.bundledByID = {}
	for _, inst in ipairs(ns.INSTANCES or {}) do
		local items = {}
		for _, itemID in ipairs(inst.items or {}) do
			items[itemID] = true
		end
		ns.bundled[inst.key] = {
			ids = inst.ids or {},
			name = inst.name or {},
			suffix = inst.suffix or {},
			status = inst.status or "",
			raid = inst.raid or false,
			items = items,
		}
		for _, id in ipairs(inst.ids or {}) do
			ns.bundledByID[id] = ns.bundledByID[id] or {}
			table.insert(ns.bundledByID[id], inst.key)
		end
	end
end

--------------------------------------------------------------------------------
-- 던전
--------------------------------------------------------------------------------

-- 번들 던전 이름. 한국어 이름이 따로 없으면 게임이 주는 지역 이름을 쓰고,
-- 한 인스턴스를 여러 구역으로 나눈 던전은 구역 이름을 뒤에 붙인다.
local function BundledName(bundled)
	local locale = GetLocale and GetLocale() or "koKR"
	if bundled.name[locale] then
		return bundled.name[locale]
	end
	local id = bundled.ids[1]
	local base = id and GetRealZoneText and GetRealZoneText(id)
	if base and base ~= "" and locale ~= "enUS" then
		local shared = ns.bundledByID[id] and #ns.bundledByID[id] > 1
		if not shared then
			return base
		end
		if bundled.suffix[locale] then
			return base .. ": " .. bundled.suffix[locale]
		end
	end
	return bundled.name.enUS or bundled.name.koKR or "?"
end

function ns.GetInstanceName(key)
	if key == ns.UNASSIGNED then
		return "던전 미지정"
	end
	local bundled = ns.bundled[key]
	if bundled then
		return BundledName(bundled)
	end
	local learned = ns.db.learned[key]
	if learned and learned.name then
		return learned.name
	end
	return "던전 #" .. tostring(key)
end

-- 드랍 목록이 클래식 자료 기준이거나 아직 확인되지 않은 던전이면 그 설명을 돌려준다.
function ns.GetInstanceNote(key)
	local bundled = ns.bundled[key]
	if not bundled then
		return nil
	end
	if bundled.status == "classic" or bundled.status == "classicref" then
		return "클래식 기준 목록"
	elseif bundled.status == "pending" then
		return "드랍 미확인"
	end
end

function ns.GetInstanceList()
	local seen, list = {}, {}
	for key in pairs(ns.bundled) do
		seen[key] = true
		list[#list + 1] = key
	end
	for key in pairs(ns.db.learned) do
		if not seen[key] then
			list[#list + 1] = key
		end
	end
	local names = {}
	for _, key in ipairs(list) do
		names[key] = ns.GetInstanceName(key)
	end
	table.sort(list, function(a, b)
		if names[a] == names[b] then
			return tostring(a) < tostring(b)
		end
		return names[a] < names[b]
	end)
	table.insert(list, 1, ns.UNASSIGNED)
	return list
end

function ns.IsRaid(key)
	local bundled = ns.bundled[key]
	return bundled ~= nil and bundled.raid
end

function ns.GetSelectedInstance()
	return ns.db.session.instance
end

function ns.SelectInstance(key)
	ns.db.session.instance = key
	ns.RequestCandidateData(key)
end

-- 지금 들어와 있는 던전·공격대의 instanceID 와 이름. 인스턴스 밖이면 nil.
function ns.GetCurrentInstance()
	local name, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
	if (instanceType == "party" or instanceType == "raid") and instanceID and instanceID > 0 then
		return instanceID, name
	end
end

-- 지금 있는 인스턴스에 해당하는 던전 키. 번들 목록에 있으면 그 키(구역이 나뉜 던전은 첫 구역),
-- 없으면 instanceID 로 새로 등록해서 돌려준다.
function ns.RegisterCurrentInstance()
	local id, name = ns.GetCurrentInstance()
	if not id then
		return
	end
	local keys = ns.bundledByID[id]
	if keys then
		return keys[1]
	end
	local learned = ns.db.learned[id] or { items = {} }
	learned.name = name or learned.name
	learned.items = learned.items or {}
	ns.db.learned[id] = learned
	return id
end

--------------------------------------------------------------------------------
-- 아이템 후보와 검색
--------------------------------------------------------------------------------

function ns.GetCandidates(key)
	local seen, list = {}, {}
	local bundled = ns.bundled[key]
	if bundled then
		for itemID in pairs(bundled.items) do
			seen[itemID] = true
			list[#list + 1] = itemID
		end
	end
	local learned = ns.db.learned[key]
	if learned and learned.items then
		for itemID in pairs(learned.items) do
			if not seen[itemID] then
				list[#list + 1] = itemID
			end
		end
	end
	table.sort(list)
	return list
end

function ns.RequestCandidateData(key)
	if not (C_Item and C_Item.RequestLoadItemDataByID) then
		return
	end
	for _, itemID in ipairs(ns.GetCandidates(key)) do
		C_Item.RequestLoadItemDataByID(itemID)
	end
end

-- 선택한 던전의 후보 중 이름에 query 가 들어간 것을 돌려준다.
-- 두 번째 반환값은 이름을 아직 받아오지 못한 후보 수.
function ns.Search(key, query)
	local q = Trim(query):lower()
	local results, pending = {}, 0
	for _, itemID in ipairs(ns.GetCandidates(key)) do
		local name = C_Item.GetItemNameByID(itemID)
		if name then
			if q == "" or name:lower():find(q, 1, true) then
				results[#results + 1] = { itemID = itemID, name = name }
			end
		else
			pending = pending + 1
		end
	end
	table.sort(results, function(a, b)
		if a.name == b.name then
			return a.itemID < b.itemID
		end
		return a.name < b.name
	end)
	return results, pending
end

-- 아이템 링크나 숫자 ID 로 입력한 값에서 itemID 를 꺼낸다.
function ns.ParseItemInput(text)
	text = Trim(text)
	local fromLink = text:match("item:(%d+)")
	if fromLink then
		return tonumber(fromLink)
	end
	if text:match("^%d+$") then
		return tonumber(text)
	end
end

function ns.GetItemLink(itemID)
	local _, link = C_Item.GetItemInfo(itemID)
	return link
end

--------------------------------------------------------------------------------
-- 선입 목록
--------------------------------------------------------------------------------

function ns.GetEntries()
	return ns.db.session.entries
end

function ns.AddEntry(player, itemID)
	player = Trim(player)
	itemID = tonumber(itemID)
	if player == "" then
		return false, "선입자를 먼저 골라 주세요."
	end
	if not itemID then
		return false, "아이템을 찾지 못했습니다."
	end
	if C_Item.DoesItemExistByID and not C_Item.DoesItemExistByID(itemID) then
		return false, "없는 아이템입니다: " .. itemID
	end
	local entries = ns.GetEntries()
	for _, entry in ipairs(entries) do
		if entry.player == player and entry.itemID == itemID then
			return false, "이미 목록에 있습니다."
		end
	end
	entries[#entries + 1] = { player = player, itemID = itemID }

	local key = ns.GetSelectedInstance()
	if key ~= ns.UNASSIGNED then
		local bundled = ns.bundled[key]
		if not (bundled and bundled.items[itemID]) then
			local learned = ns.db.learned[key] or { name = ns.GetInstanceName(key), items = {} }
			learned.items = learned.items or {}
			learned.items[itemID] = true
			ns.db.learned[key] = learned
		end
	end
	if C_Item.RequestLoadItemDataByID then
		C_Item.RequestLoadItemDataByID(itemID)
	end
	return true
end

function ns.RemoveEntry(index)
	local entries = ns.GetEntries()
	if entries[index] then
		table.remove(entries, index)
		return true
	end
	return false
end

function ns.ClearEntries()
	ns.db.session.entries = {}
end

--------------------------------------------------------------------------------
-- 공유
--------------------------------------------------------------------------------

function ns.BuildShareLines()
	local key = ns.GetSelectedInstance()
	local lines = {}
	if key == ns.UNASSIGNED then
		lines[1] = "[선입 목록]"
	else
		lines[1] = "[선입 목록] " .. ns.GetInstanceName(key)
	end
	for _, entry in ipairs(ns.GetEntries()) do
		local link = ns.GetItemLink(entry.itemID) or ("아이템 #" .. entry.itemID)
		lines[#lines + 1] = entry.player .. " - " .. link
	end
	return lines
end

-- 선입 목록에 올라 있는 아이템 이름만 쉼표로 이어 붙인 글. 같은 아이템은 한 번만 적는다.
function ns.BuildCopyText()
	local lines, seen = {}, {}
	for _, entry in ipairs(ns.GetEntries()) do
		if not seen[entry.itemID] then
			seen[entry.itemID] = true
			lines[#lines + 1] = C_Item.GetItemNameByID(entry.itemID) or ("아이템 #" .. entry.itemID)
		end
	end
	return table.concat(lines, ", ")
end

function ns.GetShareChannel()
	if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
		return "INSTANCE_CHAT"
	end
	if IsInRaid() then
		return "RAID"
	end
	if IsInGroup() then
		return "PARTY"
	end
end

local function SendLine(line, channel)
	if C_ChatInfo and C_ChatInfo.SendChatMessage then
		C_ChatInfo.SendChatMessage(line, channel)
	else
		SendChatMessage(line, channel)
	end
end

-- 목록에 있는 아이템의 링크를 모두 받아온 뒤 callback 을 한 번 부른다.
function ns.EnsureLinks(callback)
	local waiting, done = 0, false
	local function Finish()
		if not done then
			done = true
			callback()
		end
	end
	local requested = {}
	for _, entry in ipairs(ns.GetEntries()) do
		local itemID = entry.itemID
		if not requested[itemID] and not ns.GetItemLink(itemID) then
			requested[itemID] = true
			local exists = not C_Item.DoesItemExistByID or C_Item.DoesItemExistByID(itemID)
			if exists and Item and Item.CreateFromItemID then
				waiting = waiting + 1
				Item:CreateFromItemID(itemID):ContinueOnItemLoad(function()
					waiting = waiting - 1
					if waiting == 0 then
						Finish()
					end
				end)
			end
		end
	end
	if waiting == 0 then
		Finish()
	else
		C_Timer.After(LINK_TIMEOUT, Finish)
	end
end

-- 여러 줄을 파티말·공대말로 보낸다. 무리에 속해 있지 않으면 내 채팅창에만 표시한다.
function ns.SendLines(lines)
	local channel = ns.GetShareChannel()
	if not channel then
		Print("파티나 공격대에 속해 있지 않아 이 창에만 표시합니다.")
		for _, line in ipairs(lines) do
			print(line)
		end
		return
	end
	if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
		Print("지금은 채팅 전송이 제한되어 있습니다. 전투가 끝난 뒤 다시 공유해 주세요.")
		return
	end
	for i, line in ipairs(lines) do
		if i == 1 then
			SendLine(line, channel)
		else
			C_Timer.After((i - 1) * SEND_INTERVAL, function()
				SendLine(line, channel)
			end)
		end
	end
end

function ns.Share()
	if #ns.GetEntries() == 0 then
		Print("공유할 선입이 없습니다.")
		return
	end
	ns.EnsureLinks(function()
		ns.SendLines(ns.BuildShareLines())
	end)
end

--------------------------------------------------------------------------------
-- 내보내기 · 점검
--------------------------------------------------------------------------------

-- 직접 넣어 쌓인 던전별 아이템을 db/instances.toml 형식으로 만든다.
function ns.BuildExportText()
	local keys = {}
	for key in pairs(ns.db.learned) do
		keys[#keys + 1] = key
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	local nameField = (GetLocale and GetLocale() == "koKR") and "name_ko" or "name_en"
	local out = {}
	for _, key in ipairs(keys) do
		local learned = ns.db.learned[key]
		local items = {}
		for itemID in pairs(learned.items or {}) do
			items[#items + 1] = itemID
		end
		table.sort(items)
		if #items > 0 then
			out[#out + 1] = "[[instance]]"
			if type(key) == "number" then
				out[#out + 1] = string.format('key = "I%d"', key)
				out[#out + 1] = "ids = [" .. key .. "]"
				out[#out + 1] = string.format("%s = %q", nameField, learned.name or "")
			else
				out[#out + 1] = string.format("key = %q", key)
			end
			out[#out + 1] = "items = [" .. table.concat(items, ", ") .. "]"
			out[#out + 1] = ""
		end
	end
	return table.concat(out, "\n")
end

-- 클라이언트에 모험 안내서 데이터가 들어 있는지 살펴보고 결과를 출력한다.
function ns.ProbeEncounterJournal()
	local names = {
		"EJ_GetNumTiers", "EJ_SelectTier", "EJ_GetInstanceByIndex",
		"EJ_SelectInstance", "EJ_GetNumLoot",
	}
	local missing = {}
	for _, name in ipairs(names) do
		if type(_G[name]) ~= "function" then
			missing[#missing + 1] = name
		end
	end
	if not (C_EncounterJournal and C_EncounterJournal.GetLootInfoByIndex) then
		missing[#missing + 1] = "C_EncounterJournal.GetLootInfoByIndex"
	end
	if #missing > 0 then
		Print("모험 안내서 함수 없음: " .. table.concat(missing, ", "))
		return
	end
	local ok, err = pcall(function()
		local tiers = EJ_GetNumTiers() or 0
		Print("모험 안내서 단계 수: " .. tiers)
		local total = 0
		for tier = 1, tiers do
			EJ_SelectTier(tier)
			local index = 1
			while true do
				local instanceID, name = EJ_GetInstanceByIndex(index, false)
				if not instanceID then
					break
				end
				EJ_SelectInstance(instanceID)
				local numLoot = EJ_GetNumLoot() or 0
				print(string.format("  [%d] %s - 드랍 %d개", instanceID, tostring(name), numLoot))
				total = total + 1
				index = index + 1
			end
		end
		Print("던전 " .. total .. "개 확인")
	end)
	if not ok then
		Print("모험 안내서 조회 중 오류: " .. tostring(err))
	end
end

--------------------------------------------------------------------------------
-- 명령어 · 이벤트
--------------------------------------------------------------------------------

local function HandleSlash(msg)
	msg = Trim(msg)
	local cmd, rest = msg:match("^(%S+)%s*(.*)$")
	cmd = (cmd or ""):lower()
	if cmd == "" then
		if ns.UI then
			ns.UI.Toggle("seonip")
		end
	elseif cmd == "share" or cmd == "공유" then
		ns.Share()
	elseif cmd == "clear" or cmd == "초기화" then
		ns.ClearEntries()
		Print("선입 목록을 비웠습니다.")
		if ns.UI then
			ns.UI.Refresh()
		end
	elseif cmd == "add" or cmd == "추가" then
		local player, item = rest:match("^(%S+)%s+(.+)$")
		local ok, err = ns.AddEntry(player, ns.ParseItemInput(item or ""))
		if ok then
			Print(player .. " 선입을 추가했습니다.")
			if ns.UI then
				ns.UI.Refresh()
			end
		else
			Print(err or "사용법: /선입 추가 이름 아이템링크")
		end
	elseif cmd == "copy" or cmd == "복사" then
		if #ns.GetEntries() == 0 then
			Print("복사할 선입이 없습니다.")
		elseif ns.UI then
			ns.UI.ShowText("선입 아이템 이름 - 복사 (Ctrl+C)", ns.BuildCopyText())
		end
	elseif cmd == "history" or cmd == "이력" or ((cmd == "분배" or cmd == "give") and rest == "") then
		if ns.UI then
			ns.UI.Toggle("history")
		end
	elseif cmd == "give" or cmd == "분배" or cmd == "전달" then
		local player, link, note = rest:match("^(%S+)%s+(|c.-|h|r)%s*(.*)$")
		if not player then
			player, link, note = rest:match("^(%S+)%s+(%d+)%s*(.*)$")
		end
		local session, err = ns.History.Record(player, ns.ParseItemInput(link or ""), link and link:find("|H") and link or nil, note)
		if session then
			Print(player .. " 님 분배 기록을 추가했습니다.")
			if ns.UI then
				ns.UI.Refresh()
			end
		else
			Print(err or "사용법: /선입 분배 이름 아이템링크 메모")
		end
	elseif cmd == "export" or cmd == "내보내기" then
		local text = ns.BuildExportText()
		if text == "" then
			Print("내보낼 기록이 없습니다.")
		elseif ns.UI then
			ns.UI.ShowText("선입 목록 - 내보내기 (Ctrl+C)", text)
		end
	elseif cmd == "ej" then
		ns.ProbeEncounterJournal()
	else
		Print("명령어: /선입, /선입 공유, /선입 복사, /선입 초기화, /선입 추가 이름 아이템링크, /선입 이력, /선입 분배 이름 아이템링크 메모, /선입 내보내기")
	end
end

if CreateFrame then
	local events = CreateFrame("Frame")
	events:RegisterEvent("ADDON_LOADED")
	events:RegisterEvent("PLAYER_ENTERING_WORLD")
	events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
	events:RegisterEvent("GROUP_ROSTER_UPDATE")
	events:SetScript("OnEvent", function(_, event, arg1)
		if event == "ADDON_LOADED" then
			if arg1 == ADDON_NAME then
				ns.InitDB()
				ns.RequestCandidateData(ns.GetSelectedInstance())
			end
		elseif not ns.db then
			return
		elseif event == "PLAYER_ENTERING_WORLD" then
			ns.RegisterCurrentInstance()
		end
		if ns.db and ns.UI then
			ns.UI.RequestRefresh()
		end
	end)

	SLASH_SEONIP1 = "/seonip"
	SLASH_SEONIP2 = "/선입"
	SlashCmdList["SEONIP"] = HandleSlash
end
