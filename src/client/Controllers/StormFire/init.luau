--!strict
local Shared = game.ReplicatedStorage.Shared
local Rules = require(Shared.Abilities.SasukeFireRules)
local Units = require(Shared.Abilities.WorldUnits)
local Atlas = require(script.Parent.EffectAtlas)

-- The first 16 tiles are the 4efb_gkk1_blt00 shell. The last 16 are its fire03 particles.
local sprites = Atlas.new(script, 16)
local Fire = {}
local plumeCount = 8

local function billboard(anchor: Part, name: string)
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Adornee = anchor
	gui.Size = UDim2.fromScale(1, 1)
	gui.LightInfluence = 0
	gui.MaxDistance = 370
	local sprite = sprites.create(gui)
	gui.Parent = anchor
	return {gui = gui, sprite = sprite}
end

function Fire.attach(parent: Folder, mouth: Vector3)
	local anchor = Instance.new("Part")
	anchor.Name = "StormKaton"
	anchor.Size = Vector3.one * .1
	anchor.Transparency = 1
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.CastShadow, anchor.Anchored = false, true
	anchor.Position = mouth
	anchor.Parent = parent
	local core = billboard(anchor, "Fireball")
	local plumes = {}
	for _ = 1, plumeCount do
		table.insert(plumes, billboard(anchor, "Breath"))
	end
	return {anchor = anchor, core = core, plumes = plumes}
end

type Effect = typeof(Fire.attach(nil :: any, Vector3.zero))
function Fire.update(effect: Effect, mouth: Vector3, origin: Vector3, direction: Vector3, age: number)
	effect.anchor.Position = mouth
	local launch = math.clamp(age / .16, 0, 1)
	local front = origin + direction * Units.toStuds(Rules.front(age))
	local center = mouth:Lerp(Vector3.new(front.X, mouth.Y, front.Z), launch)
	local size = (4 + Units.toStuds(Rules.radius(age)) * .86) * launch
	local core = effect.core
	core.gui.StudsOffsetWorldSpace = center - mouth
	core.gui.Size = UDim2.fromScale(size, size)
	sprites.show(core.sprite, math.floor(age * 8) % 16)

	-- Start the jet at the mouth, then spread its outer flames across the sustained hit area.
	local spread = math.clamp((age - .55) / .45, 0, 1)
	local side = direction:Cross(Vector3.yAxis)
	local length = (center - mouth).Magnitude + 15 * spread
	for i, plume in effect.plumes do
		local t = (age * 1.4 + (i - 1) / plumeCount) % 1
		local width = math.sin(t * math.pi * .78) * 17 * spread
		local offset = side * (width * math.sin(i * 2.399 + t * 1.6))
		plume.gui.StudsOffsetWorldSpace = direction * (length * t) + offset
		local diameter = (4 + t * 35) * launch
		plume.gui.Size = UDim2.fromScale(diameter, diameter)
		sprites.show(plume.sprite, 16 + math.floor(t * 16))
	end
end
return Fire
