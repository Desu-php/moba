--!strict
-- Distances are measured on the walkable plane, health is a fraction.
local Rules = {}
local Valley = require("./ValleyPlan")

Rules.heroes = {
	{hero="Guy", name="Гай", spells={"GuyNunchaku","GuyGate","GuyOmote","GuySenpu"}},
	{hero="Neji", name="Неджи", spells={"NejiEye","Neji64","NejiPalm","NejiBurst"}},
	{hero="Zabuza", name="Забуза", spells={"ZabuzaMist","ZabuzaPrison","ZabuzaDragon","ZabuzaWave"}},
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

function Rules.retreat(health: number, returning: boolean, underTower: boolean?): boolean
	-- Allow time to leave the attack radius while missiles are still in flight.
	return health <= (if underTower then .43 else .23) or (returning and health < .82)
end

function Rules.priority(kind: string, distance: number, hp: number, focused: boolean, arena: boolean): number
	-- In lane avoid chasing a distant player through the whole enemy wave.
	local bonus = if kind == "Hero" then (if arena then 25 else 9) elseif kind == "Minion" then 3 else 0
	return bonus + (1 - hp) * (if kind == "Hero" then 15 else 8) + (if focused then 6 else 0) - distance
end

-- Estimate only from our visible swing stats, never the server's next roll.
function Rules.lastHit(health:number, damage:number, distance:number, isLaneMinion:boolean):boolean
	return isLaneMinion and health>0 and distance<=12 and health<=damage
end

function Rules.waitForWave(advance:number, lead:number?, firstWave:boolean):boolean
	-- Catch the next wave near the river if the previous one was wiped out.
	if not lead then return not firstWave or advance>=0 end
	return advance>lead+3
end

function Rules.towerSafe(distance: number, range: number, covered: boolean): boolean
	return covered or distance >= range + 4
end

return Rules
