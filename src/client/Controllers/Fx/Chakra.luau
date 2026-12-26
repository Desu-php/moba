--!strict
-- Chakra: a ring around a glowing eye, a swirl over a victim and a pulling vortex.
local Core = require(script.Parent.Core)

local Chakra = {}
Chakra.Required = 8 -- the ring or the first swirl beads keep the technique readable

local function ball(part: BasePart?, color: Color3, position: Vector3, size: number, transparency: number)
	if not part then return end
	(part :: Part).Shape = Enum.PartType.Ball
	part.Color, part.Material = color, Enum.Material.Neon
	part.Size, part.Position, part.Transparency = Vector3.one * math.max(.05, size), position, transparency
end

-- Two rings spreading from `where`, facing the direction it returns.
function Chakra.pulse(owner: Instance, where: () -> CFrame?, color: Color3, at: number)
	Core.play(owner, at, .55, function(age: number, scope: Core.Scope)
		local frame = where()
		if not frame or not Core.visible(frame.Position, 4) then return end
		for ring = 1, 2 do
			local t = math.clamp((age - (ring - 1) * .12) / .4, 0, 1)
			for i = 1, 12 do
				local angle = i / 12 * math.pi * 2 + age * 5 * (if ring == 1 then 1 else -1)
				local r = .25 + 2.2 * (1 - (1 - t) ^ 2)
				ball(scope:part("Ring" .. ring .. "_" .. i, ring > 1), color,
					frame:PointToWorldSpace(Vector3.new(math.cos(angle) * r, math.sin(angle) * r, -.1)), .26 * (1 - t), t)
			end
		end
	end)
end

-- Spiral arms of beads turning around `where`; with `inward` they are dragged into the middle.
function Chakra.swirl(owner: Instance, where: () -> Vector3?, color: Color3, radius: number, at: number, duration: number, inward: boolean)
	Core.play(owner, at, duration, function(age: number, scope: Core.Scope)
		local centre = where()
		if not centre or not Core.visible(centre, radius + 3) then return end
		local open = math.min(1, age / .2) * math.min(1, (duration - age) / .25)
		for arm = 1, 3 do
			for i = 1, 9 do
				local t = if inward then 1 - (age * .9 + i / 9) % 1 else i / 9
				local angle = arm * math.pi * 2 / 3 + t * 4 + age * (if inward then 6 else 4)
				local r = radius * (.15 + .85 * t) * open
				ball(scope:part("Arm" .. arm .. "_" .. i, i > 3), color:Lerp(Color3.new(1, 1, 1), 1 - t),
					centre + Vector3.new(math.cos(angle) * r, math.sin(angle * 2) * .3 * t, math.sin(angle) * r),
					(.2 + .4 * t) * open, .1 + .6 * (if inward then 1 - t else 0))
			end
		end
	end)
end

return Chakra
