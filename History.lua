local _, ns = ...

-- 전달 이력: 레이드나 던전 한 번을 한 묶음으로, 누구에게 무엇을 넘겼는지와 메모를 남긴다.
local History = {}
ns.History = History

local SESSION_GAP = 6 * 60 * 60 -- 같은 인스턴스라도 이만큼 지나면 새 묶음으로 본다
local RECENT_INSTANCE = 3 * 60 * 60 -- 인스턴스를 나온 뒤 넘겨도 그 인스턴스의 이력으로 본다
local MIN_QUALITY = 3 -- 거래 자동 기록은 희귀 등급 이상만

local function Trim(s)
	return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

function History.Init()
	local db = ns.db
	db.history = db.history or {}
	db.history.sessions = db.history.sessions or {}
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

local function CurrentContext()
	local id, name = ns.GetCurrentInstance()
	if id then
		return id, name
	end
	local last = ns.db.history.lastInstance
	if last and time() - last.time < RECENT_INSTANCE then
		return last.id, last.name
	end
	return 0, "인스턴스 밖"
end

local function FindOrCreateSession()
	local id, name = CurrentContext()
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

function History.Record(player, itemID, link, note)
	player = Trim(player)
	itemID = tonumber(itemID)
	if player == "" then
		return nil, "받는 사람을 적어 주세요."
	end
	if not itemID then
		return nil, "아이템을 찾지 못했습니다."
	end
	local session = FindOrCreateSession()
	local now = time()
	session.lastTime = now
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
	return session, #session.entries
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
	local lines = { "[전달 이력] " .. History.GetSessionTitle(session) }
	for _, entry in ipairs(session.entries) do
		local line = entry.player .. " - " .. History.GetEntryLink(entry)
		if entry.note ~= "" then
			line = line .. " (" .. entry.note .. ")"
		end
		lines[#lines + 1] = line
	end
	return lines
end

-- 받는 사람, 아이템 이름, 메모를 쉼표로 나눈 글. 한 줄에 한 건.
function History.BuildCopyText(session)
	local lines = { History.GetSessionTitle(session) }
	for _, entry in ipairs(session.entries) do
		lines[#lines + 1] = table.concat({ entry.player, History.GetEntryName(entry), entry.note }, ", ")
	end
	return table.concat(lines, "\n")
end

function History.Share(session)
	if not session or #session.entries == 0 then
		ns.Print("공유할 전달 이력이 없습니다.")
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
		ns.Print(string.format("%s 님에게 넘긴 아이템 %d개를 전달 이력에 기록했습니다.", trade.player, recorded))
		if ns.HistoryUI then
			ns.HistoryUI.Refresh()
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
