-- UI.lua 와 UIHistory.lua 를 게임 밖에서 돌려 보기 위한 프레임 대역. wowstub.lua 다음에 불러온다.
local ui = { frames = {}, confirmed = {} }

local methods = {}

local function Widget(kind, name, parent, template)
	local w = { kind = kind, name = name, parent = parent, template = template, scripts = {}, shown = true, text = "", enabled = true }
	setmetatable(w, { __index = function(_, key)
		if methods[key] then
			return methods[key]
		end
		if type(key) == "string" and key:match("^%u") then
			return function() end
		end
	end })
	if template == "BasicFrameTemplateWithInset" then
		w.TitleText = Widget("FontString")
	elseif template == "SearchBoxTemplate" then
		w.Instructions = Widget("FontString")
	end
	return w
end

function methods:SetScript(name, fn) self.scripts[name] = fn end
function methods:HookScript(name, fn)
	local old = self.scripts[name]
	self.scripts[name] = function(...)
		if old then old(...) end
		fn(...)
	end
end
function methods:Run(name, ...)
	assert(self.scripts[name], "script 없음: " .. name)
	return self.scripts[name](self, ...)
end
function methods:Show()
	local was = self.shown
	self.shown = true
	if not was and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function methods:Hide() self.shown = false end
function methods:SetShown(shown)
	if shown then self:Show() else self:Hide() end
end
function methods:IsShown() return self.shown end
function methods:SetText(text)
	self.text = text or ""
	if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end
end
function methods:GetText() return self.text end
function methods:SetEnabled(enabled) self.enabled = enabled and true or false end
function methods:IsEnabled() return self.enabled end
function methods:HasFocus() return self.focus or false end
function methods:SetFocus() self.focus = true end
function methods:ClearFocus() self.focus = false end
function methods:CreateFontString() return Widget("FontString", nil, self) end
function methods:CreateTexture() return Widget("Texture", nil, self) end
function methods:SetupMenu(generator) self.generator = generator end
function methods:GenerateMenu()
	local items = {}
	local root = {}
	function root:CreateRadio(text, isSelected, onSelect, data)
		items[#items + 1] = { kind = "radio", text = text, selected = isSelected(data), select = function() onSelect(data) end }
	end
	function root:CreateButton(text, onClick)
		items[#items + 1] = { kind = "button", text = text, select = onClick }
	end
	function root:CreateTitle(text)
		items[#items + 1] = { kind = "title", text = text }
	end
	function root:SetScrollMode(extent)
		assert(type(extent) == "number")
	end
	self.menu = items
	self.generator(self, root)
end

function CreateFrame(kind, name, parent, template)
	local w = Widget(kind, name, parent, template)
	ui.frames[#ui.frames + 1] = w
	if name then
		_G[name] = w
	end
	return w
end

UIParent = Widget("Frame", "UIParent")
GameTooltip = Widget("GameTooltip", "GameTooltip")
UISpecialFrames = {}
SlashCmdList = {}
tinsert = table.insert
ChatFrameUtil = { InsertLink = function() end }

function hooksecurefunc(tbl, name, hook)
	local original = tbl[name]
	tbl[name] = function(...)
		local result = original(...)
		hook(...)
		return result
	end
end

function StaticPopup_ShowGenericConfirmation(text, callback)
	ui.confirmed[#ui.confirmed + 1] = text
	callback()
end

ui.player = "나"
ui.party = {}
function UnitName(unit)
	if unit == "player" then return ui.player end
	local index = tonumber(unit:match("^party(%d+)$"))
	return index and ui.party[index]
end
function GetNumGroupMembers() return #ui.party + 1 end
function GetRaidRosterInfo(index)
	if index == 1 then return ui.player end
	return ui.party[index - 1]
end

return ui
