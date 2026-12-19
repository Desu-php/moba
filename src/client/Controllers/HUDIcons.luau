--!strict
local Atlas = require(script.Parent.AbilityIconAtlas)
local spellPages = require(script.Parent.SpellIconIndex)
local sheets: {[string]: () -> any} = {
	SpellIconData1 = function() return require(script.Parent.SpellIconData1) end,
	SpellIconData2 = function() return require(script.Parent.SpellIconData2) end,
	SpellIconData3 = function() return require(script.Parent.SpellIconData3) end,
	SpellIconData4 = function() return require(script.Parent.SpellIconData4) end,
	OrangeNinja = function() return require(script.Parent.NarutoIconData) end,
	Sasuke = function() return require(script.Parent.SasukeIconData) end,
	Nagato = function() return require(script.Parent.NagatoIconData) end,
	Kakashi = function() return require(script.Parent.KakashiIconData) end,
	Madara = function() return require(script.Parent.MadaraIconData) end,
	Obito = function() return require(script.Parent.ObitoIconData) end,
	Guy = function() return require(script.Parent.GuyIconData) end,
	Neji = function() return require(script.Parent.NejiIconData) end,
	Itachi = function() return require(script.Parent.ItachiIconData) end,
	Zabuza = function() return require(script.Parent.ZabuzaIconData) end,
}
local loaded: {[string]: {draw: (GuiObject, string) -> ()}} = {}
local Icons = {}

-- The draft, portrait and live HUD share the same decoded texture.
function Icons.paint(parent: GuiObject, hero: string, key: string)
	local page = spellPages[key] or hero
	local renderer = loaded[page]
	if not renderer then
		local sheet = sheets[page]
		if not sheet then return end
		renderer = Atlas.new(sheet())
		loaded[page] = renderer
	end
	renderer.draw(parent, key)
end

function Icons.draw(parent: GuiObject, hero: string, key: string): Frame
	local canvas = Instance.new("Frame")
	canvas.Name = "Icon"
	canvas.Size = UDim2.fromScale(1, 1)
	canvas.BackgroundTransparency = 1
	if parent:GetAttribute("RoundArt") then canvas:SetAttribute("RoundArt", true) end
	Icons.paint(canvas, hero, key)
	canvas.Parent = parent
	return canvas
end

function Icons.update(button: GuiButton, hero: string, id: string, art: string?)
	local key = art or id
	if button:GetAttribute("AbilityId") == id and button:GetAttribute("IconKey") == key
		and button:GetAttribute("IconHero") == hero then return end
	button:SetAttribute("AbilityId", id)
	button:SetAttribute("IconKey", key)
	button:SetAttribute("IconHero", hero)
	local symbol = button:FindFirstChild("Symbol") :: Frame
	local old = symbol:FindFirstChild("Icon")
	if old then old:Destroy() end
	Icons.draw(symbol, hero, key)
end

return Icons
