--!strict
local Config = require("../Config/MatchPacingConfig")
local Rules = {}
function Rules.elapsed(phase: string, startedAt: number, now: number, finishedAt: number?): number
	if phase ~= "InProgress" and phase ~= "Finished" then return 0 end
	local ending = if phase == "Finished" then (finishedAt or startedAt) else now
	return math.max(0, ending - startedAt)
end
function Rules.respawn(elapsed: number): number
	local c = Config.Respawn
	return math.clamp(c.Minimum + math.floor(math.max(0, elapsed) / 60) * c.SecondsPerMinute, c.Minimum, c.Maximum)
end
function Rules.structureDamage(elapsed: number): number
	local multiplier = 1
	for _, stage in Config.Siege do
		if elapsed < stage.At then break end
		multiplier = stage.Multiplier
	end
	return multiplier
end
function Rules.minionMultipliers(elapsed: number, breached: boolean): (number, number)
	local c = Config.Minions
	local steps = math.clamp(math.floor(math.max(0, elapsed) / c.GrowthInterval), 0, c.MaxSteps)
	return (1 + steps * c.HealthPerStep) * (if breached then c.BreachedLaneHealth else 1),
		(1 + steps * c.DamagePerStep) * (if breached then c.BreachedLaneDamage else 1)
end
-- Each tower can take at most one opening wave's worth of simultaneous attacks.
-- A fresh attacker can use a slot as soon as the previous attack's cooldown ends.
function Rules.claimTowerAttack(slots: {number}, limit: number, now: number, cooldown: number): boolean
	for index, readyAt in slots do
		if readyAt <= now then
			slots[index] = now + cooldown
			return true
		end
	end
	if #slots >= limit then return false end
	table.insert(slots, now + cooldown)
	return true
end
return Rules
