--!strict
-- Wind and chakra: rounded rods, crescent blades and a swirling burst. No slabs.
local Core = require(script.Parent.Core)

local Wind = {}
Wind.Required = 13 -- the flash, both shells and the first ring keep a burst readable

local CORE = Color3.fromRGB(240, 253, 255)
local LIGHT = Color3.fromRGB(176, 232, 255)
local MID = Color3.fromRGB(80, 190, 250)
local DEEP = Color3.fromRGB(32, 112, 205)

-- A round stick from `a` to `b`.
function Wind.rod(part: BasePart, a: Vector3, b: Vector3, thick: number)
	local delta = b - a
	local long = math.max(.05, delta.Magnitude)
	local direction = if delta.Magnitude > .001 then delta.Unit else Vector3.xAxis
	local up = if math.abs(direction.Y) > .98 then Vector3.zAxis else Vector3.yAxis
	;(part :: Part).Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(long * 1.08, thick, thick)
	part.CFrame = CFrame.lookAt((a + b) / 2, (a + b) / 2 + direction, up) * CFrame.Angles(0, math.pi / 2, 0)
end

-- A curved blade in the XZ plane of `frame`: thick in the middle, thin at both tips.
function Wind.crescent(parts: {BasePart}, frame: CFrame, radius: number, from: number, span: number, thick: number)
	local count = #parts
	for i, part in parts do
		local a = from + span * (i - 1) / count
		local b = from + span * i / count
		Wind.rod(part, frame:PointToWorldSpace(Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)),
			frame:PointToWorldSpace(Vector3.new(math.cos(b) * radius, 0, math.sin(b) * radius)),
			thick * (.25 + .75 * math.sin(math.pi * (i - .5) / count)))
	end
end

local function paint(part: BasePart, color: Color3, material: Enum.Material, transparency: number)
	part.Color, part.Material, part.Transparency = color, material, math.clamp(transparency, 0, 1)
end

local function ball(part: BasePart?, color: Color3, material: Enum.Material, position: Vector3, size: number, transparency: number)
	if not part then return end
	(part :: Part).Shape = Enum.PartType.Ball
	paint(part, color, material, transparency)
	part.Size, part.Position = Vector3.one * math.max(.05, size), position
end

-- Flash, two chakra shells, wind rings on tilted planes, streaks and puffs.
-- `where` and `reach` are read every frame, so the caller may move or resize the burst.
-- `blades` adds the needle dome of a Rasenshuriken.
function Wind.burst(owner: Instance, where: () -> Vector3, reach: () -> number, at: number, duration: number, blades: boolean)
	Core.play(owner, at, duration, function(age: number, scope: Core.Scope)
		local centre, radius = where(), reach()
		if not Core.visible(centre, radius + 2) then return end
		local t = math.clamp(age / duration, 0, 1)
		local out = 1 - (1 - t) ^ 3
		ball(scope:part("Flash"), CORE, Enum.Material.Neon, centre, radius * (.5 + .9 * out), .1 + t * 2)
		ball(scope:part("Shell"), MID, Enum.Material.Neon, centre, radius * (.6 + 1.3 * out), .62 + t * .4)
		ball(scope:part("Rim"), DEEP, Enum.Material.Neon, centre, radius * (.8 + 1.55 * out), .8 + t * .2)
		for ring = 1, if blades then 5 else 4 do
			local frame = CFrame.new(centre) * CFrame.Angles(ring * 1.15 - 1.2, ring * 2.4 + t * 3 * (if ring % 2 == 0 then -1 else 1), ring * .55)
			local r = radius * (.35 + .75 * out) * (.85 + .08 * ring)
			for side = 1, 2 do
				local parts: {BasePart} = {}
				for i = 1, 5 do
					local part = scope:part("Arc" .. ring .. "_" .. side .. "_" .. i, ring > 1)
					if part then
						paint(part, if side == 1 then CORE else LIGHT, Enum.Material.Neon, t * t)
						table.insert(parts, part)
					end
				end
				if #parts > 0 then
					Wind.crescent(parts, frame, r, side * math.pi + t * 5, math.pi * .72, radius * .11 * (1 - t * .7))
				end
			end
		end
		for i = 1, if blades then 30 else 12 do
			local part = scope:part("Streak" .. i, true)
			if part then
				local y = 1 - 2 * ((i - .5) / (if blades then 30 else 12))
				local flat = math.sqrt(math.max(0, 1 - y * y))
				local angle = i * 2.39996 + (if blades then t * 4 else 0)
				local direction = Vector3.new(math.cos(angle) * flat, y, math.sin(angle) * flat)
				paint(part, if i % 3 == 0 then CORE else LIGHT, Enum.Material.Neon, t)
				Wind.rod(part, centre + direction * radius * (.3 + .7 * out),
					centre + direction * radius * (.55 + .95 * out), radius * (if blades then .045 else .07) * (1 - t))
			end
		end
		for i = 1, 8 do
			local angle = i * math.pi / 4 + .3
			ball(scope:part("Puff" .. i, true), Color3.fromRGB(230, 244, 250), Enum.Material.SmoothPlastic,
				centre + Vector3.new(math.cos(angle) * radius * out, -radius * .25 + out * radius * .3 * (i % 3), math.sin(angle) * radius * out),
				radius * (.18 + .22 * out) * (1 - t * .5), .25 + t)
		end
	end)
end

return Wind
