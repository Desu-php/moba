--!strict
-- Earth element: rising walls and ground bursts.
local Core = require(script.Parent.Core)

local Earth = {}
local SLABS = 12
Earth.Required = SLABS + 1 -- the slabs and the footprint crack keep the area readable

local STONE = Color3.fromRGB(119, 90, 66)
local SOIL = Color3.fromRGB(84, 64, 49)
local DUST = Color3.fromRGB(186, 165, 138)
local CRACK = Color3.fromRGB(41, 30, 24)
local RISE_AT, RISE = .1, .28 -- the slabs follow the hands into the ground
local SINK = .35

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
-- Deterministic scatter, so every client draws the same wall.
local function noise(i: number, salt: number): number
	return math.abs(math.sin(i * 12.9898 + salt * 78.233) * 43758.5453) % 1
end

local function paint(part: BasePart, color: Color3, material: Enum.Material, size: Vector3, frame: CFrame, transparency: number?)
	part.Color = color
	part.Material = material
	part.Size = size
	part.CFrame = frame
	part.Transparency = transparency or 0
end

local function dust(scope: Core.Scope, name: string, at: CFrame, age: number, size: number)
	if age < 0 or age > .8 then
		local old = scope:part(name, true)
		if old then old.Transparency = 1 end
		return
	end
	local puff = scope:part(name, true)
	if not puff then return end
	local u = age / .8
	;(puff :: Part).Shape = Enum.PartType.Ball
	paint(puff, DUST, Enum.Material.SmoothPlastic, Vector3.one * size * (.6 + 1.6 * u),
		at + Vector3.yAxis * (.3 + 2.2 * u), .45 + .55 * u)
end

-- `frame` sits on the ground at the middle of the wall, facing across it.
function Earth.wall(owner: Instance, frame: CFrame, width: number, height: number, at: number, duration: number)
	local step = width / SLABS
	Core.play(owner, at, duration, function(age: number, scope: Core.Scope)
		if not Core.visible(frame.Position, width) then return end
		local up = smooth((age - RISE_AT) / RISE)
		local down = smooth((age - (duration - SINK)) / SINK)
		local lift = up * (1 - down)
		local crack = scope:part("Crack")
		if crack then
			paint(crack, CRACK, Enum.Material.Slate, Vector3.new(width * smooth(age / .18), .12, 2.6),
				frame * CFrame.new(0, .07, 0))
		end
		for i = 1, SLABS do
			local x = (i - (SLABS + 1) / 2) * step
			local tall = height * (.86 + .3 * noise(i, 1))
			local tilt = CFrame.Angles((noise(i, 2) - .5) * .12, (noise(i, 3) - .5) * .22, (noise(i, 4) - .5) * .14)
			local slab = scope:part("Slab" .. i)
			if slab then
				-- A small overshoot settles the stone instead of stopping it dead.
				local bounce = math.sin(math.clamp((age - RISE_AT - RISE) / .16, 0, 1) * math.pi) * .25
				paint(slab, STONE:Lerp(SOIL, noise(i, 5) * .7), Enum.Material.Slate, Vector3.new(step * 1.12, tall, 1.9),
					frame * CFrame.new(x, -tall / 2 + tall * lift + bounce, 0) * tilt)
			end
			local rock = scope:part("Rock" .. i, true)
			if rock then
				local side = if i % 2 == 0 then 1 else -1
				local size = .55 + .8 * noise(i, 6)
				paint(rock, SOIL, Enum.Material.Slate, Vector3.one * size,
					frame * CFrame.new(x, size * .3 * lift - size * (1 - lift), side * (1.3 + .7 * noise(i, 7)))
						* CFrame.Angles(noise(i, 8) * 3, noise(i, 9) * 3, 0))
			end
			local chip = scope:part("Chip" .. i, true)
			if chip then
				local side = if i % 2 == 0 then -1 else 1
				paint(chip, CRACK, Enum.Material.Slate, Vector3.new(.18, .08, 1.2 + 2 * noise(i, 10)) * smooth(age / .2),
					frame * CFrame.new(x, .08, side * 2) * CFrame.Angles(0, (noise(i, 11) - .5) * 1.4, 0))
			end
			if i % 2 == 1 then
				local ground = frame * CFrame.new(x, 0, 0)
				dust(scope, "Dust" .. i, ground, age - RISE_AT - noise(i, 12) * .12, 1.7)
				dust(scope, "Fall" .. i, ground, age - (duration - SINK) - noise(i, 13) * .1, 1.5)
			end
		end
	end)
end

-- A ring of clods and dust: diving, emerging and ground impacts.
function Earth.burst(owner: Instance, position: Vector3, radius: number, at: number)
	Core.play(owner, at, .8, function(age: number, scope: Core.Scope)
		if not Core.visible(position, radius + 3) then return end
		for i = 1, 10 do
			local angle = i * math.pi / 5
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local clod = scope:part("Clod" .. i, i > 4)
			if clod then
				local u = math.clamp(age / .5, 0, 1)
				local size = (.35 + .4 * noise(i, 14)) * (1 - u * .5)
				paint(clod, SOIL, Enum.Material.Slate, Vector3.one * size,
					CFrame.new(position + out * radius * smooth(u) + Vector3.yAxis * math.sin(u * math.pi) * (.8 + noise(i, 15)))
						* CFrame.Angles(u * 4, angle, u * 3), smooth((age - .5) / .3))
			end
			if i % 2 == 0 then dust(scope, "Puff" .. i, CFrame.new(position + out * radius * .6), age, 1.2) end
		end
	end)
end

return Earth
