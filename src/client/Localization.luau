--!strict
-- One translator per client. No translation requests are needed to render the UI.
local Players = game:GetService("Players")
local Service = game:GetService("LocalizationService")
local Collection = game:GetService("CollectionService")
local Text = require(script.Parent.LocalizationText)
local catalogs: {{[string]:string}} = {
	require("./Locales/Interface"), require("./Locales/Village"), require("./Locales/Shop"),
	require("./Locales/Techniques"), require("./Locales/Controls"), require("./Locales/CombatHud"),
	require("./Locales/Combat"), require("./Locales/Account"),
	require("./Locales/TouchFixes"), require("./Locales/QuickPlay"),
}
local player = Players.LocalPlayer
local function preference()
	return if player.LocaleId ~= "" then player.LocaleId else Service.RobloxLocaleId
end
local automatic = preference()
local language = Text.resolve(player:GetAttribute("Language"),automatic)
local translate = Text.compile(catalogs,language)
local changed = Instance.new("BindableEvent")
local I18n = {Changed = changed.Event,names=Text.names,languages=Text.languages}
type Target = TextLabel | TextButton | TextBox
type Binding = {source:string, literal:string?, cleanup:RBXScriptConnection}
-- A live label may have no other Luau references (e.g. a scoreboard cell).
-- Keep its binding until Roblox destroys the label or streams out the sign.
local bound: {[Target]:Binding} = {}

local function unbind(target:Target)
	local state = bound[target]
	if state then state.cleanup:Disconnect() end
	bound[target] = nil
end

local function render(target:Target, binding:Binding)
	local value = translate(binding.source)
	-- Keep numbers, user names and input fields in their natural direction.
	-- Arabic messages may begin with a Latin hotkey, a number or an icon.
	if not target:IsA("TextBox") then
		local rtl = language=="ar" and value:find("[\216-\219]")~=nil
		if rtl then
			-- UBA treats the spaces around a slash as separate directional
			-- runs. Isolate scores before substituting any player-supplied text.
			value=value:gsub("(%d[%d /]* / [%d /]*%d)","\u{2066}%1\u{2069}")
		end
		local direction = if rtl then Enum.TextDirection.RightToLeft else Enum.TextDirection.Auto
		if target.TextDirection~=direction then target.TextDirection=direction end
	end
	if binding.literal then
		local literal = binding.literal :: string
		value = value:gsub("{player}",function() return literal end)
	end
	if target:IsA("TextBox") then
		target.PlaceholderText = value
	elseif target.Text ~= value then
		target.Text = value
	end
end

function I18n.set(target:Target, source:string, literal:string?)
	local state = bound[target]
	if state and state.source == source and state.literal == literal then return end
	if not state then
		target.AutoLocalize = false
		local cleanup = target.Destroying:Once(function() unbind(target) end)
		state = {source=source, literal=literal, cleanup=cleanup}
		bound[target] = state
	else
		state.source = source
		state.literal = literal
	end
	render(target,state)
end

function I18n.source(target:Target):string
	local state = bound[target]
	return if state then state.source else target.Text
end

function I18n.text(source:string):string
	return translate(source)
end

local function refresh()
	local locale = Text.resolve(player:GetAttribute("Language"),automatic)
	if language == locale then return end
	language = locale
	translate = Text.compile(catalogs,language)
	for target,state in bound do render(target,state) end
	changed:Fire(locale)
end

-- Player.LocaleId is the account language. A translator change reflects an
-- in-experience preference. Never block the first screen on a cloud response.
player:GetAttributeChangedSignal("Language"):Connect(refresh)
player:GetPropertyChangedSignal("LocaleId"):Connect(function()
	automatic=preference()
	refresh()
end)
task.spawn(function()
	local ok,translator = pcall(function() return Service:GetTranslatorForPlayerAsync(player) end)
	if ok and translator then
		-- An asynchronous response must never overwrite a manual selection.
		local function updateAutomatic()
			automatic=if translator.LocaleId~="" then translator.LocaleId else preference()
			refresh()
		end
		translator:GetPropertyChangedSignal("LocaleId"):Connect(updateAutomatic)
		updateAutomatic()
	end
end)

-- Replicated structure labels carry their source separately from the client text.
local tag = "LocalizedSign"
local signs: {[Instance]:RBXScriptConnection} = {}
local function attach(sign:Instance)
	if not sign:IsA("TextLabel") or signs[sign] then return end
	local function update()
		local source = sign:GetAttribute("Caption")
		if typeof(source) == "string" then I18n.set(sign,source) end
	end
	signs[sign] = sign:GetAttributeChangedSignal("Caption"):Connect(update)
	update()
end
Collection:GetInstanceAddedSignal(tag):Connect(attach)
Collection:GetInstanceRemovedSignal(tag):Connect(function(sign)
	local connection = signs[sign]
	if connection then connection:Disconnect(); signs[sign] = nil end
	if sign:IsA("TextLabel") then unbind(sign) end
end)
for _,sign in Collection:GetTagged(tag) do attach(sign) end

return I18n
