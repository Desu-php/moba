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

-- A ground-level volume of the same fire atlas, sized from the server's hit zone.
function Fire.attachZone(parent: Folder, position: Vector3)
	local anchor=Instance.new("Part")
	anchor.Anchored=true
	anchor.CanCollide,anchor.CanTouch,anchor.CanQuery=false,false,false
	anchor.Transparency=1
	anchor.Size=Vector3.one*.1
	anchor.Position=position
	anchor.Parent=parent
	return {anchor=anchor,plume=billboard(anchor,"Flames")}
end

function Fire.updateZone(zone: typeof(Fire.attachZone(nil :: any,Vector3.zero)), center: Vector3, radius: number, age: number, index: number)
	zone.anchor.Position=center
	local plume=zone.plume
	plume.gui.StudsOffsetWorldSpace=Vector3.yAxis*(radius*.18)
	plume.gui.Size=UDim2.fromScale(2*radius,radius*(1+.06*math.sin(age*12+index)))
	sprites.show(plume.sprite,16+(math.floor(age*15)+index*3)%16)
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
	local glow = Instance.new("PointLight")
	glow.Name = "BreathGlow"
	glow.Color = Color3.fromRGB(255, 142, 48)
	glow.Brightness = 0
	glow.Range = 12
	glow.Parent = anchor
	local core = billboard(anchor, "Fireball")
	local plumes = {}
	for _ = 1, plumeCount do
		table.insert(plumes, billboard(anchor, "Breath"))
	end
	return {anchor = anchor, core = core, plumes = plumes, glow = glow}
end

type Effect = typeof(Fire.attach(nil :: any, Vector3.zero))
function Fire.update(effect: Effect, mouth: Vector3, origin: Vector3, direction: Vector3, age: number)
	effect.anchor.Position = mouth
	local rise = math.clamp(age / .18, 0, 1)
	local launch = rise * rise * (3 - 2 * rise)
	local pulse = math.sin(age * 17)
	effect.glow.Brightness = launch * (1.1 + pulse * .16)
	local front = origin + direction * Units.toStuds(Rules.front(age))
	local center = mouth:Lerp(Vector3.new(front.X, mouth.Y, front.Z), launch)
	local size = (4 + Units.toStuds(Rules.radius(age)) * .86) * launch * (1 + .025 * pulse)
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
		offset += Vector3.yAxis * (t * t * (1.5 + math.sin(i + age * 8)))
		plume.gui.StudsOffsetWorldSpace = direction * (length * t) + offset
		local diameter = (5 + t * 34) * launch
		plume.gui.Size = UDim2.fromScale(diameter, diameter)
		sprites.show(plume.sprite, 16 + math.min(15, 5 + math.floor(t * 11)))
	end
end
return Fire
