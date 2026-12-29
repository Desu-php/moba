--!strict
-- Only the combat model grants reach. The cursor may hit a limb, but that
-- limb's pose, the camera angle and the client never set the cast distance.
local Reach = {}

function Reach.radius(target: Model?): number
	local radius = if target then target:GetAttribute("CombatBodyRadius") else nil
	return if typeof(radius) == "number" and radius > 0 and radius < math.huge then radius else 0
end

-- The footprint only shortens the horizontal gap. Keep the full height
-- difference and the exact original check for normal units and ground casts.
function Reach.distance(target: Model?, delta: Vector3): number
	local radius = Reach.radius(target)
	if radius == 0 then return delta.Magnitude end
	local gap = math.max(math.sqrt(delta.X*delta.X + delta.Z*delta.Z) - radius, 0)
	return math.sqrt(gap*gap + delta.Y*delta.Y)
end

function Reach.standoff(target: Model?, horizontalGap: number, gap: number): number
	local radius = Reach.radius(target)
	return if radius > 0 then math.min(horizontalGap, radius + gap) else gap
end

return table.freeze(Reach)
