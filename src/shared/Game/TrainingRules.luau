--!strict
-- Distances are measured on the walkable plane, health is a fraction.
local Rules = {}
local Valley = require("./ValleyPlan")

Rules.heroes = {
	{hero="Guy", name="Гай", spell="GuySenpu", range=22},
	{hero="Neji", name="Неджи", spell="NejiPalm", range=17},
	{hero="Zabuza", name="Забуза", spell="ZabuzaDragon", range=56},
}

-- The player ids used by Studio are -1, -2, ... Synthetic seats have their own range.
function Rules.id(index: number): number
	return -1000000-index
end

function Rules.lane(dir: number, x: number, springX: number, springZ: number, returning: boolean): (number, number)
	-- The fountain sits behind the base, on one side of the courtyard.
	if returning and x*dir <= -Valley.FortressX then return springX,springZ end
	local nextX = x + (if returning then -dir else dir)*16
	return nextX, if nextX*dir < -Valley.CourtyardX then springZ else Valley.centerZ(nextX)
end

function Rules.retreat(health: number, returning: boolean): boolean
	return health <= .23 or (returning and health < .82)
end

function Rules.priority(kind: string, distance: number, hp: number, focused: boolean, arena: boolean): number
	-- In lane avoid chasing a distant player through the whole enemy wave.
	local bonus = if kind == "Hero" then (if arena then 25 else 9) elseif kind == "Minion" then 3 else 0
	return bonus + (1 - hp) * (if kind == "Hero" then 15 else 8) + (if focused then 6 else 0) - distance
end

function Rules.towerSafe(distance: number, range: number, covered: boolean): boolean
	return covered or distance >= range + 4
end

return Rules
