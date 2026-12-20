--!strict
-- Aggression toward a champion is a temporary override. Last-hitting a
-- creep must not by itself pull the entire opposing wave onto a hero.
local Config = require("../Config/MinionConfig")
local Rules = {}

function Rules.canDefend(now: number, untilAt: number, same: boolean): boolean
	if now >= untilAt then return true end
	return same and now >= untilAt - Config.AggroDuration + Config.AggroRepeatGuard
end

-- Higher priority first, then distance, then stable grid insertion order.
-- Compare fresh targets only. Walking across a fight doesn't break a duel.
function Rules.rank(kind: unknown, attacking: unknown): number?
	if kind == "Minion" then
		if attacking == "Hero" then return 1 end
		if attacking == "Minion" then return 2 end
		return 3
	end
	if kind == "Summon" or kind == "Clone" then return 4 end
	if kind == "Hero" then return 5 end
	return nil
end

function Rules.better(rank: number, distance: number, serial: number,
	bestRank: number, bestDistance: number, bestSerial: number): boolean
	if rank ~= bestRank then return rank < bestRank end
	if distance ~= bestDistance then return distance < bestDistance end
	return serial < bestSerial
end

-- The delay measures one whole attack cycle. Charging is inside that
-- cycle, even on the first hit and when attack speed changes.
function Rules.windup(kind: string, delay: number): number
	local ranged = kind == "Ranged"
	local base = if ranged then Config.Windup.Ranged else Config.Windup.Melee
	return base * math.min(1, delay / Config.Types[kind].AttackCooldown)
end

return table.freeze(Rules)
