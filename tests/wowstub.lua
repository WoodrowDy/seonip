-- 게임 밖에서 Core.lua 를 돌리기 위한 최소한의 WoW API 대역.
local stub = { sent = {}, printed = {}, timers = {}, inGroup = false, inRaid = false, lockdown = false }

stub.items = {
	[100] = { name = "가시나무 줄기", quality = 4, link = "|cffa335ee|Hitem:100::::::::|h[가시나무 줄기]|h|r" },
	[200] = { name = "남작의 망토", quality = 3, link = "|cff0070dd|Hitem:200::::::::|h[남작의 망토]|h|r" },
	[300] = { name = "Recipe: Flask", quality = 1, link = "|cffffffff|Hitem:300::::::::|h[Recipe: Flask]|h|r" },
}
stub.instance = { name = "Nowhere", type = "none", id = 0 }

function print(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[#parts + 1] = tostring((select(i, ...)))
	end
	stub.printed[#stub.printed + 1] = table.concat(parts, " ")
end

stub.zones = { [229] = "검은바위 첨탑", [33] = "그림자송곳니 성채" }
function GetLocale() return "koKR" end
function GetRealZoneText(id) return stub.zones[id] or "" end
function GetInstanceInfo()
	return stub.instance.name, stub.instance.type, 1, "", 5, 0, false, stub.instance.id
end
function IsInRaid() return stub.inRaid end
function IsInGroup(category)
	if category then return false end
	return stub.inGroup or stub.inRaid
end

stub.now = 1797000000
function time() return stub.now end
function date(fmt, t) return os.date(fmt, t or stub.now) end

stub.trade = { target = nil, slots = {} }
MAX_TRADABLE_ITEMS = 6
ERR_TRADE_COMPLETE = "거래 완료"
ERR_TRADE_CANCELLED = "거래 취소"
function GetUnitName() return stub.trade.target end
function GetTradePlayerItemLink(slot) return stub.trade.slots[slot] end

C_Item = {}
function C_Item.GetItemQualityByID(id) return stub.items[id] and stub.items[id].quality end
function C_Item.GetItemNameByID(id) return stub.items[id] and stub.items[id].name end
function C_Item.GetItemInfo(id)
	local item = stub.items[id]
	if item then return item.name, item.link end
end
function C_Item.DoesItemExistByID(id) return stub.items[id] ~= nil end
function C_Item.RequestLoadItemDataByID() end

C_ChatInfo = {}
function C_ChatInfo.SendChatMessage(msg, channel)
	stub.sent[#stub.sent + 1] = { msg = msg, channel = channel }
end
function C_ChatInfo.InChatMessagingLockdown() return stub.lockdown end

C_Timer = {}
function C_Timer.After(delay, fn) stub.timers[#stub.timers + 1] = fn end
function stub.runTimers()
	local timers = stub.timers
	stub.timers = {}
	for _, fn in ipairs(timers) do fn() end
end

return stub
