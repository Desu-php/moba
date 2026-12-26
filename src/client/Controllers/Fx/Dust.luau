--!strict
-- Ground and smoke: round puffs, pebbles and a ring of cracks. No blocks.
local Core = require(script.Parent.Core)

local Dust = {}
Dust.Required = 3 -- the first puffs keep the burst readable

local SMOKE = Color3.fromRGB(226, 222, 212)
local SHADE = Color3.fromRGB(190, 182, 168)
local SOIL = Color3.fromRGB(128, 98, 70)
local DARK = Color3.fromRGB(78, 58, 44)

local function noise(i: number, salt: number): number
	return math.abs(math.sin(i * 12.9898 + salt * 78.233) * 43758.5453) % 1
end
local function paint(part: BasePart, shape: Enum.PartType, color: Color3, frame: CFrame, size: Vector3, transparency: number)
	(part :: Part).Shape = shape
	part.Color, part.Material, part.Size, part.CFrame, part.Transparency = color, Enum.Material.SmoothPlastic, size, frame, transparency
end

-- `ground` is the point on the floor; `earth` adds flying pebbles and cracks.
function Dust.puff(owner: Instance, ground: Vector3, radius: number, at: number, earth: boolean)
	Core.play(owner, at, .75, function(age: number, scope: Core.Scope)
		if not Core.visible(ground, radius + 3) then return end
		local k = age / .75
		local spread = 1 - (1 - k) ^ 3
		for i = 1, 11 do
			local part = scope:part("Puff" .. i, i > 3)
			if part then
				local angle = i * 2.39996
				local far = radius * (.25 + .85 * spread) * (.6 + .4 * noise(i, 1))
				local size = (.9 + 1.5 * spread) * (.65 + .6 * noise(i, 2)) * (1 - .35 * k * k)
				paint(part, Enum.PartType.Ball, if i % 3 == 0 then SHADE else SMOKE,
					CFrame.new(ground + Vector3.new(math.cos(angle) * far, .4 + 1.8 * spread * noise(i, 3), math.sin(angle) * far)),
					Vector3.one * size, math.clamp(.05 + (k - .35) / .65, .05, 1))
			end
		end
		if not earth then return end
		for i = 1, 10 do
			local angle = i * math.pi / 5 + noise(i, 4)
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local pebble = scope:part("Pebble" .. i, true)
			if pebble then
				local u = math.min(1, age / .5)
				paint(pebble, Enum.PartType.Ball, if i % 2 == 0 then SOIL else DARK,
					CFrame.new(ground + out * radius * 1.2 * u + Vector3.new(0, math.sin(u * math.pi) * (1 + 2 * noise(i, 5)), 0)),
					Vector3.new(.35 + .45 * noise(i, 6), .3 + .35 * noise(i, 7), .35 + .4 * noise(i, 8)),
					math.clamp((age - .5) / .25, 0, 1))
			end
			local crack = scope:part("Crack" .. i, true)
			if crack then
				local long = radius * (.5 + .7 * noise(i, 9)) * math.min(1, age / .1)
				paint(crack, Enum.PartType.Cylinder, DARK,
					CFrame.lookAt(ground + out * long / 2 + Vector3.new(0, .05, 0), ground + out * long + Vector3.new(0, .05, 0))
						* CFrame.Angles(0, math.pi / 2, 0),
					Vector3.new(math.max(.05, long), .14, .14), math.clamp((age - .4) / .35, 0, 1))
			end
		end
	end)
end

return Dust
