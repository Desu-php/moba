--!strict
-- Water element: a jet from the mouth lands ahead and climbs into a wall.
local Core = require(script.Parent.Core)
local WallMesh = require(script.Parent.WallMesh)

local Water = {}
Water.Required = 3 -- the sheet, its rear layer and the foot line keep the blocked area readable

local DEEP = Color3.fromRGB(12, 92, 178)
local MID = Color3.fromRGB(28, 148, 222)
local LIGHT = Color3.fromRGB(92, 208, 240)
local FOAM = Color3.fromRGB(236, 251, 255)
local SPIT, SPIT_END = .2, .78 -- the jet follows the exhale of the pose
local FLIGHT = .16
local RISE_AT, RISE = .36, .3
local SINK = .45
local JET = 12

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
-- Overshoots once before settling, the cartoon "pop".
local function pop(t: number): number
	t = math.clamp(t, 0, 1) - 1
	return 1 + 2.6 * t * t * t + 1.6 * t * t
end
local function noise(i: number, salt: number): number
	return math.abs(math.sin(i * 12.9898 + salt * 78.233) * 43758.5453) % 1
end

local function paint(part: BasePart, color: Color3, frame: CFrame, size: Vector3, transparency: number)
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.CFrame = frame
	part.Transparency = transparency
end
local function ball(part: BasePart?, color: Color3, size: number, frame: CFrame, transparency: number)
	if not part then return end
	(part :: Part).Shape = Enum.PartType.Ball
	paint(part, color, frame, Vector3.one * math.max(.05, size), transparency)
end
-- A cylinder lying along the wall, or standing when turned upright.
local function roll(part: BasePart?, color: Color3, frame: CFrame, length: number, width: number, transparency: number)
	if not part then return end
	(part :: Part).Shape = Enum.PartType.Cylinder
	paint(part, color, frame, Vector3.new(length, width, width), transparency)
end

-- `frame` sits on the ground at the middle of the wall, facing across it.
-- `mouth` returns where the jet leaves the caster; without it only the wall is drawn.
function Water.wall(owner: Instance, frame: CFrame, width: number, height: number, at: number, duration: number, mouth: (() -> Vector3?)?)
	Core.play(owner, at, duration, function(age: number, scope: Core.Scope)
		if not Core.visible(frame.Position, width) then return end
		local out = smooth((age - (duration - SINK)) / SINK)

		local from = if mouth then mouth() else nil
		if from and age > SPIT and age < SPIT_END + FLIGHT then
			local head = math.min(1, (age - SPIT) / FLIGHT)
			local tail = math.max(0, (age - SPIT_END) / FLIGHT)
			local land = frame.Position
			local bend = from:Lerp(land, .55) + Vector3.new(0, 2.2, 0)
			local function point(t: number): Vector3
				return from:Lerp(bend, t):Lerp(bend:Lerp(land, t), t)
			end
			local previous = point(tail)
			for i = 1, JET do
				local t = tail + (head - tail) * i / JET
				local position = point(t)
				local thick = (.5 + 1.9 * t * t) * (1 + .14 * math.sin(age * 40 - i * 1.3))
				local along = position - previous
				if along.Magnitude > .02 then
					roll(scope:part("Jet" .. i, true), MID,
						CFrame.lookAt((previous + position) / 2, position) * CFrame.Angles(0, math.pi / 2, 0),
						along.Magnitude, thick, .05)
					ball(scope:part("Joint" .. i, true), MID, thick, CFrame.new(position), .05)
					ball(scope:part("Spray" .. i, true), FOAM, thick * .38,
						CFrame.new(position + Vector3.new(math.sin(age * 31 + i), math.cos(age * 27 + i * 2), 0) * thick * .55), .1)
				end
				previous = position
			end
		end

		local lift = pop((age - RISE_AT) / RISE) * (1 - out)
		-- The water spreads sideways from where the jet lands, then climbs.
		local spread = smooth((age - (SPIT + FLIGHT)) / .3)
		if age < SPIT + FLIGHT then return end
		local span = width * math.max(.08, spread)
		local swell = math.sin(age * 6)
		local tall = height * math.max(.06, lift) * (1 + .05 * swell)
		local fade = .06 + .94 * out * out
		roll(scope:part("Foot"), DEEP, frame * CFrame.new(0, .05, 0), span, .5, .15 + .85 * out)
		local template = WallMesh.template()
		if template then
			local sheet = scope:part("Sheet", false, template)
			if sheet then
				WallMesh.pose(sheet, frame * CFrame.new(.45 * math.sin(age * 3.4), 0, -.15 * swell), span, tall, 3.2 + out * 2)
				sheet.Transparency = fade
			end
			-- A taller, mirrored layer behind moves the other way so the water never stands still.
			local rear = scope:part("Rear", false, template)
			if rear then
				WallMesh.pose(rear, frame * CFrame.new(-.7 * math.sin(age * 2.7), 0, .9) * CFrame.Angles(0, math.pi, 0),
					span * .96, tall * (1.12 - .05 * swell), 2.2)
				rear.Transparency = .22 + .78 * out
			end
		else
			for k, level in { .18, .5, .8 } do
				roll(scope:part(if k == 1 then "Sheet" elseif k == 2 then "Rear" else "Top"), if k == 3 then LIGHT else MID,
					frame * CFrame.new(0, tall * level, 0), span * (1 - .04 * k), math.max(.1, tall * .4), .1 + .9 * out)
			end
		end

		for i = 1, 20 do
			local u = (i - .5) / 20
			local x = (u - .5) * span
			local top = tall * WallMesh.crest(u)
			local rise = math.min(1, math.max(0, lift))
			-- Foam heads riding the splashing top.
			ball(scope:part("Cap" .. i, true), FOAM, (.55 + .7 * noise(i, 1) + .2 * math.sin(age * 8 + i * 2)) * rise,
				frame * CFrame.new(x, top * .96, -.1 + .2 * math.sin(age * 5 + i)), out)
			-- Spray thrown up and over in short arcs.
			local t = (age * (1.3 + .5 * noise(i, 2)) + noise(i, 3)) % 1
			local side = if i % 2 == 0 then 1 else -1
			ball(scope:part("Drop" .. i, true), if i % 3 == 0 then LIGHT else FOAM, (.55 - .4 * t) * rise,
				frame * CFrame.new(x + (noise(i, 4) - .5) * 1.5, top + 3.2 * t - 5 * t * t, side * 1.8 * t),
				math.max(out, t * t * t))
			-- Froth rushing along the foot.
			local run = (u + age * .35 * side) % 1
			local pulse = (age * 1.8 + noise(i, 5)) % 1
			ball(scope:part("Froth" .. i, true), FOAM, (.6 + .9 * pulse) * smooth(spread * 2),
				frame * CFrame.new((run - .5) * span, .2, side * (1.4 + .8 * pulse)), math.max(out, pulse * pulse))
		end
	end)
end

return Water
