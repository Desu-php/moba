--!strict
-- Lightning element: a jagged burst with ground arcs, sparks and round smoke.
local Core = require(script.Parent.Core)

local Lightning = {}
Lightning.Required = 13 -- the flash and the first three bolts keep the burst readable

local WHITE = Color3.fromRGB(244, 252, 255)
local PALE = Color3.fromRGB(150, 222, 255)
local DEEP = Color3.fromRGB(70, 140, 255)
local SMOKE = Color3.fromRGB(196, 208, 224)
local BOLTS, SEGMENTS, ARCS, PUFFS = 9, 4, 7, 9

local function noise(i: number, salt: number): number
	return math.abs(math.sin(i * 12.9898 + salt * 78.233) * 43758.5453) % 1
end

local function paint(part: BasePart, shape: Enum.PartType, color: Color3, material: Enum.Material, frame: CFrame, size: Vector3, transparency: number)
	(part :: Part).Shape = shape
	part.Color, part.Material, part.Size, part.CFrame, part.Transparency = color, material, size, frame, transparency
end
local function stroke(part: BasePart?, a: Vector3, b: Vector3, thick: number, color: Color3, transparency: number)
	if not part or (b - a).Magnitude < .02 then return end
	paint(part, Enum.PartType.Cylinder, color, Enum.Material.Neon,
		CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new((b - a).Magnitude, thick, thick), transparency)
end

-- `centre` is the caster's torso; `power` scales the reach (a discharge is stronger than a cast).
function Lightning.burst(owner: Instance, centre: Vector3, power: number, at: number)
	local duration = .5 + .1 * power
	Core.play(owner, at, duration, function(age: number, scope: Core.Scope)
		if not Core.visible(centre, 8 * power) then return end
		local k = age / duration
		local out = math.clamp((k - .55) / .45, 0, 1)
		local reach = power * 4.2 * (1 - (1 - math.min(1, age / .12)) ^ 3)
		local tick = math.floor(age * 22) -- the bolts jump to a new zigzag
		local flash = scope:part("Flash")
		if flash then
			local grow = math.min(1, age / .07)
			paint(flash, Enum.PartType.Ball, WHITE, Enum.Material.Neon, CFrame.new(centre),
				Vector3.one * (1 + 3 * power * grow * (1 - math.min(1, age / .22))), math.min(1, .15 + age / .2))
		end
		for i = 1, BOLTS do
			local angle = i * 2.39996 + tick * .7
			local tilt = -.35 + 1.1 * noise(i, 1)
			local heading = Vector3.new(math.cos(angle) * math.cos(tilt), math.sin(tilt), math.sin(angle) * math.cos(tilt))
			local previous = centre
			for s = 1, SEGMENTS do
				local jag = Vector3.new(noise(i + s, tick + 2) - .5, noise(i + s, tick + 3) - .5, noise(i + s, tick + 4) - .5)
				local point = centre + heading * (reach * s / SEGMENTS) + jag * (1.5 * power)
				stroke(scope:part("Bolt" .. i .. "_" .. s, i > 3), previous, point, (.34 - .06 * s) * (1 - out),
					if s == 1 then WHITE elseif s < SEGMENTS then PALE else DEEP, out)
				previous = point
			end
		end
		local floor = centre - Vector3.new(0, 2.75, 0)
		for i = 1, ARCS do
			local angle = i / ARCS * math.pi * 2 + noise(i, 5)
			local previous = floor
			for s = 1, 3 do
				local turn = angle + (noise(i + s, tick + 6) - .5) * 1.1
				local point = floor + Vector3.new(math.cos(turn), 0, math.sin(turn)) * (reach * 1.15 * s / 3)
				stroke(scope:part("Arc" .. i .. "_" .. s, true), previous, point, .18 * (1 - out), if s == 3 then DEEP else PALE, out)
				previous = point
			end
		end
		for i = 1, 14 do
			local part = scope:part("Spark" .. i, true)
			if part then
				local angle = i * 2.39996
				local far = power * (1.5 + 5 * k * (.6 + .4 * noise(i, 7)))
				local rise = 3.5 * k * noise(i, 8) - 4 * k * k
				paint(part, Enum.PartType.Ball, if i % 3 == 0 then WHITE else PALE, Enum.Material.Neon,
					CFrame.new(centre + Vector3.new(math.cos(angle) * far, rise, math.sin(angle) * far)),
					Vector3.one * (.34 * (1 - k)), out)
			end
		end
		for i = 1, PUFFS do
			local part = scope:part("Puff" .. i, true)
			if part then
				local angle = i / PUFFS * math.pi * 2
				local far = power * (.8 + 2.4 * math.sqrt(k))
				paint(part, Enum.PartType.Ball, SMOKE, Enum.Material.SmoothPlastic,
					CFrame.new(floor + Vector3.new(math.cos(angle) * far, .6 + 1.6 * k * noise(i, 9), math.sin(angle) * far)),
					Vector3.one * ((1 + 1.8 * k) * (.7 + .5 * noise(i, 10))), .25 + .75 * k)
			end
		end
	end)
end

-- A jagged line between two moving points, redrawn many times a second.
local function thread(scope: Core.Scope, name: string, a: Vector3, b: Vector3, seed: number, sway: number, thick: number,
	color: Color3, steps: number, decorative: boolean)
	local previous = a
	for s = 1, steps do
		local point = a:Lerp(b, s / steps)
		if s < steps then
			point += Vector3.new(noise(s, seed) - .5, noise(s, seed + 11) - .5, noise(s, seed + 23) - .5) * sway
		end
		stroke(scope:part(name .. "_" .. s, decorative), previous, point, thick, color, 0)
		previous = point
	end
end

-- A short bolt that flies from `from` to `to`: a thrown blade or a released beast.
function Lightning.streak(owner: Instance, from: Vector3, to: Vector3, at: number, travel: number)
	Core.play(owner, at, travel + .18, function(age: number, scope: Core.Scope)
		if not Core.visible(to, (to - from).Magnitude + 3) then return end
		local head = from:Lerp(to, math.min(1, age / travel))
		local tail = from:Lerp(to, math.clamp((age - .1) / travel, 0, 1))
		local tick = math.floor(age * 30)
		thread(scope, "Core", tail, head, tick, .7, .24, WHITE, 6, false)
		thread(scope, "Side", tail, head, tick + 5, 1.7, .12, PALE, 6, true)
		local tip = scope:part("Tip", true)
		if tip then
			paint(tip, Enum.PartType.Ball, WHITE, Enum.Material.Neon, CFrame.new(head), Vector3.one * .75, math.clamp((age - travel) / .18, 0, 1))
		end
	end)
end

-- Lightning held between two hands. `ends` returns both, or nil to hide it.
function Lightning.link(owner: Instance, ends: () -> (Vector3?, Vector3?), at: number, duration: number)
	Core.play(owner, at, duration, function(age: number, scope: Core.Scope)
		local a, b = ends()
		if not a or not b then return end
		if not Core.visible((a + b) / 2, (a - b).Magnitude / 2 + 4) then return end
		local tick = math.floor(age * 24)
		thread(scope, "Main", a, b, tick, 1.3, .3, WHITE, 12, false)
		thread(scope, "Wild", a, b, tick + 7, 3.2, .13, PALE, 12, true)
		thread(scope, "Deep", a, b, tick + 13, 2.2, .18, DEEP, 10, true)
		for i = 1, 8 do -- forks licking the ground under the cable
			local foot = a:Lerp(b, (i - .5) / 8)
			local hit = Vector3.new(foot.X + (noise(i, tick) - .5) * 3, math.min(a.Y, b.Y) - 3, foot.Z + (noise(i, tick + 2) - .5) * 3)
			if noise(i, tick + 4) > .45 then thread(scope, "Fork" .. i, foot, hit, tick + i, 1.2, .1, PALE, 3, true) end
		end
		for i, hand in { a, b } do
			local ball = scope:part("Grip" .. i, true)
			if ball then
				paint(ball, Enum.PartType.Ball, PALE, Enum.Material.Neon, CFrame.new(hand),
					Vector3.one * (.9 + .25 * math.sin(age * 38 + i)), .2)
			end
		end
	end)
end

-- Arcs crawling around a charged hand. `where` returns nil once the charge is gone.
function Lightning.hand(owner: Instance, where: () -> Vector3?, at: number, duration: number)
	Core.play(owner, at, duration, function(age: number, scope: Core.Scope)
		local centre = where()
		if not centre then return end
		if not Core.visible(centre, 5) then return end
		local tick = math.floor(age * 20)
		for i = 1, 6 do
			local angle = i * 2.39996 + tick * 1.3
			local far = 1.1 + 1.5 * noise(i, tick)
			local tip = centre + Vector3.new(math.cos(angle) * far, (noise(i, tick + 3) - .45) * 2.4, math.sin(angle) * far)
			thread(scope, "Arc" .. i, centre, tip, tick + i, .9, .14, if i % 3 == 0 then WHITE else PALE, 4, i > 3)
		end
		for i = 1, 4 do -- sparks drip to the ground
			local t = (age * 2.4 + i / 4) % 1
			local part = scope:part("Drip" .. i, true)
			if part then
				paint(part, Enum.PartType.Ball, PALE, Enum.Material.Neon,
					CFrame.new(centre + Vector3.new(math.cos(i * 1.9) * t * 1.4, -2.2 * t * t, math.sin(i * 1.9) * t * 1.4)),
					Vector3.one * (.28 * (1 - t)), t)
			end
		end
	end)
end

return Lightning
