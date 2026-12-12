local _, ns = ...

-- 공격대 분배 이력: 레이드 한 번을 한 묶음으로, 누구에게 무엇을 넘겼는지와 메모를 남긴다.
local History = {}
ns.History = History

local SESSION_GAP = 6 * 60 * 60 -- 같은 인스턴스라도 이만큼 지나면 새 묶음으로 본다
local RECENT_INSTANCE = 3 * 60 * 60 -- 인스턴스를 나온 뒤 넘겨도 그 인스턴스의 이력으로 본다
local MIN_QUALITY = 3 -- 거래 자동 기록은 희귀 등급 이상만

local function Trim(s)
	return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function GroupSize()
	return GetNumGroupMembers and GetNumGroupMembers() or 0
end

function History.Init()
	local db = ns.db
	db.history = db.history or {}
	db.history.sessions = db.history.sessions or {}
	db.history.instance = db.history.instance or ns.UNASSIGNED
end

-- 분배 이력 탭에서 고른 공격대. 아이템 검색 범위와 직접 넣는 기록의 묶음을 정한다.
function History.GetSelectedInstance()
	return ns.db.history.instance
end

function History.SelectInstance(key)
	ns.db.history.instance = key or ns.UNASSIGNED
	ns.RequestCandidateData(ns.db.history.instance)
end

-- 최근 것이 앞에 오는 묶음 목록.
function History.GetSessions()
	return ns.db.history.sessions
end

function History.GetSessionTitle(session)
	return session.date .. " " .. session.instanceName
end

function History.NoteInstance()
	local id, name = ns.GetCurrentInstance()
	if id then
		ns.db.history.lastInstance = { id = id, name = name, time = time() }
	end
end

-- 게임이 알려 준 인스턴스를 드랍 목록의 키로 바꾼다. 목록에 하나로 정해져 있을 때만 바꾼다.
local function Normalize(id, name)
	local keys = ns.bundledByID[id]
	if keys and #keys == 1 then
		return keys[1], ns.GetInstanceName(keys[1])
	end
	return id, name
end

local function CurrentContext()
	local id, name = ns.GetCurrentInstance()
	if id then
		return Normalize(id, name)
	end
	local last = ns.db.history.lastInstance
	if last and time() - last.time < RECENT_INSTANCE then
		return Normalize(last.id, last.name)
	end
	return 0, "인스턴스 밖"
end

local function FindOrCreateSession(key)
	local id, name
	if key ~= nil and key ~= ns.UNASSIGNED then
		id, name = key, ns.GetInstanceName(key)
	else
		id, name = CurrentContext()
	end
	local now = time()
	for _, session in ipairs(History.GetSessions()) do
		if session.instanceID == id and now - session.lastTime < SESSION_GAP then
			return session
		end
	end
	local session = {
		instanceID = id,
		instanceName = name or "?",
		date = date("%Y-%m-%d", now),
		lastTime = now,
		entries = {},
	}
	table.insert(History.GetSessions(), 1, session)
	return session
end

-- key 를 주면 그 공격대의 묶음에, 안 주면 지금 있는(또는 방금 나온) 인스턴스의 묶음에 넣는다.
function History.Record(player, itemID, link, note, key)
	player = Trim(player)
	itemID = tonumber(itemID)
	if player == "" then
		return nil, "받는 사람을 적어 주세요."
	end
	if not itemID then
		return nil, "아이템을 찾지 못했습니다."
	end
	local session = FindOrCreateSession(key)
	local now = time()
	session.lastTime = now
	session.groupSize = math.max(session.groupSize or 0, GroupSize())
	session.entries[#session.entries + 1] = {
		time = now,
		player = player,
		itemID = itemID,
		link = link,
		note = Trim(note),
	}
	if C_Item.RequestLoadItemDataByID then
		C_Item.RequestLoadItemDataByID(itemID)
	end
	if History.onRecord then
		History.onRecord(session)
	end
	return session, #session.entries
end

-- 메모에 적힌 첫 숫자를 골드로 본다. 쉼표는 무시한다. "1,500골 주사위 98" -> 1500
function History.ParseGold(note)
	local digits = tostring(note or ""):gsub(",", ""):match("%d+")
	return tonumber(digits) or 0
end

-- 나눌 인원. 직접 정한 값이 없으면 기록할 때 본 파티·공격대 인원을 쓴다.
function History.GetPeople(session)
	return session.people or math.max(session.groupSize or 0, 1)
end

function History.SetPeople(session, people)
	people = math.floor(tonumber(people) or 0)
	if not session or people < 1 then
		return false
	end
	session.people = people
	return true
end

-- 메모의 골드 합계, 인당 금액(내림), 나누고 남는 금액.
function History.GetSplit(session)
	local total = 0
	for _, entry in ipairs(session.entries) do
		total = total + History.ParseGold(entry.note)
	end
	local people = History.GetPeople(session)
	local share = math.floor(total / people)
	return total, people, share, total - share * people
end

local function FormatGold(amount)
	local text = tostring(amount)
	local count
	repeat
		text, count = text:gsub("^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return text .. "골"
end

-- "합계 2,300골 · 20명 · 인당 115골". 메모에 골드가 없으면 nil.
function History.BuildSplitLine(session)
	local total, people, share, rest = History.GetSplit(session)
	if total == 0 then
		return nil
	end
	local line = string.format("합계 %s · %d명 · 인당 %s", FormatGold(total), people, FormatGold(share))
	if rest > 0 then
		line = line .. " (남음 " .. FormatGold(rest) .. ")"
	end
	return line
end

function History.SetNote(session, index, note)
	local entry = session and session.entries[index]
	if entry then
		entry.note = Trim(note)
		return true
	end
	return false
end

function History.RemoveEntry(session, index)
	if session and session.entries[index] then
		table.remove(session.entries, index)
		return true
	end
	return false
end

function History.RemoveSession(session)
	for i, candidate in ipairs(History.GetSessions()) do
		if candidate == session then
			table.remove(History.GetSessions(), i)
			return true
		end
	end
	return false
end

function History.GetEntryLink(entry)
	return entry.link or ns.GetItemLink(entry.itemID) or ("아이템 #" .. entry.itemID)
end

function History.GetEntryName(entry)
	return C_Item.GetItemNameByID(entry.itemID) or ("아이템 #" .. entry.itemID)
end

function History.BuildShareLines(session)
	local lines = { "[분배 이력] " .. History.GetSessionTitle(session) }
	for _, entry in ipairs(session.entries) do
		local line = entry.player .. " - " .. History.GetEntryLink(entry)
		if entry.note ~= "" then
			line = line .. " (" .. entry.note .. ")"
		end
		lines[#lines + 1] = line
	end
	lines[#lines + 1] = History.BuildSplitLine(session)
	return lines
end

-- 받는 사람, 아이템 이름, 메모를 쉼표로 나눈 글. 한 줄에 한 건.
function History.BuildCopyText(session)
	local lines = { History.GetSessionTitle(session) }
	for _, entry in ipairs(session.entries) do
		lines[#lines + 1] = table.concat({ entry.player, History.GetEntryName(entry), entry.note }, ", ")
	end
	lines[#lines + 1] = History.BuildSplitLine(session)
	return table.concat(lines, "\n")
end

function History.Share(session)
	if not session or #session.entries == 0 then
		ns.Print("공유할 분배 이력이 없습니다.")
		return
	end
	ns.SendLines(History.BuildShareLines(session))
end

--------------------------------------------------------------------------------
-- 거래 자동 기록
--------------------------------------------------------------------------------

local pending -- 지금 열려 있는 거래에서 내가 올린 아이템
local bothAccepted = false

-- 거래가 성사되지 않았을 때 뜨는 안내의 전역 문자열 이름.
local TRADE_FAILURES = {
	"ERR_TRADE_CANCELLED", "ERR_TRADE_BAG_FULL", "ERR_TRADE_TARGET_BAG_FULL",
	"ERR_TRADE_MAX_COUNT_EXCEEDED", "ERR_TRADE_TARGET_MAX_COUNT_EXCEEDED",
	"ERR_TRADE_TARGET_DEAD", "ERR_TRADE_TOO_FAR",
}

local function Snapshot()
	local target = GetUnitName and GetUnitName("NPC", true)
	local items = {}
	for slot = 1, MAX_TRADABLE_ITEMS or 6 do
		local link = GetTradePlayerItemLink(slot)
		local itemID = link and ns.ParseItemInput(link)
		if itemID then
			items[#items + 1] = { itemID = itemID, link = link }
		end
	end
	if target and target ~= "" and #items > 0 then
		pending = { player = target, items = items }
	else
		pending = nil
	end
end

local function Commit()
	local trade = pending
	pending, bothAccepted = nil, false
	if not trade or not IsInGroup() then
		return
	end
	local recorded = 0
	for _, item in ipairs(trade.items) do
		local quality = C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(item.itemID)
		if not quality or quality >= MIN_QUALITY then
			History.Record(trade.player, item.itemID, item.link)
			recorded = recorded + 1
		end
	end
	if recorded > 0 then
		ns.Print(string.format("%s 님에게 넘긴 아이템 %d개를 분배 이력에 기록했습니다.", trade.player, recorded))
		if ns.UI then
			ns.UI.Refresh()
		end
	end
end

function History.OnEvent(event, arg1, arg2)
	if event == "TRADE_SHOW" then
		pending, bothAccepted = nil, false
	elseif event == "TRADE_PLAYER_ITEM_CHANGED" then
		Snapshot()
	elseif event == "TRADE_ACCEPT_UPDATE" then
		Snapshot()
		bothAccepted = arg1 == 1 and arg2 == 1
	elseif event == "UI_INFO_MESSAGE" then
		local ok, complete = pcall(function()
			return arg2 == ERR_TRADE_COMPLETE
		end)
		if ok and complete then
			Commit()
		end
	elseif event == "UI_ERROR_MESSAGE" then
		if pending then
			local ok, failed = pcall(function()
				for _, name in ipairs(TRADE_FAILURES) do
					if _G[name] and arg2 == _G[name] then
						return true
					end
				end
				return false
			end)
			if ok and failed then
				pending, bothAccepted = nil, false
			end
		end
	elseif event == "TRADE_CLOSED" then
		-- 완료 안내를 읽지 못하는 경우에 대비해, 양쪽이 수락한 뒤 닫혔으면 잠시 뒤 기록한다.
		if pending and bothAccepted then
			C_Timer.After(1, function()
				if pending and bothAccepted then
					Commit()
				end
			end)
		else
			pending = nil
		end
	elseif event == "PLAYER_ENTERING_WORLD" then
		History.NoteInstance()
	end
end

History.EVENTS = {
	"TRADE_SHOW", "TRADE_PLAYER_ITEM_CHANGED", "TRADE_ACCEPT_UPDATE",
	"TRADE_CLOSED", "UI_INFO_MESSAGE", "UI_ERROR_MESSAGE",
}

if CreateFrame then
	local frame = CreateFrame("Frame")
	for _, event in ipairs(History.EVENTS) do
		frame:RegisterEvent(event)
	end
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:SetScript("OnEvent", function(_, event, ...)
		if ns.db then
			History.OnEvent(event, ...)
		end
	end)
end
