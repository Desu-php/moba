--!strict
local Pacing = require("../src/shared/Game/MatchPacingRules")
local Structures = require("../src/shared/Game/StructureRules")
local Match = require("../src/shared/Game/MatchState")
local Config = require("../src/shared/Config/ProgressionConfig")
local Minions = require("../src/shared/Config/MinionConfig")
local Progression = require("../src/shared/Game/ProgressionRules").configure(Config, {})
local Rewards = require("../src/shared/Game/RewardRules")
local count = 0
local function check(name: string, ok: boolean) assert(ok, name); count += 1 end
check("lobby time does not age a match", Pacing.elapsed("WaitingForPlayers", 0, 10000) == 0)
check("preparation does not age a match", Pacing.elapsed("Preparing", 0, 10000) == 0)
check("clock uses match start", Pacing.elapsed("InProgress", 10000, 11200) == 1200)
check("future start is clamped", Pacing.elapsed("InProgress", 10000, 9000) == 0)
check("finished clock freezes", Pacing.elapsed("Finished", 10000, 20000, 11500) == 1500)
check("early deaths are short", Pacing.respawn(0) == 6 and Pacing.respawn(59.99) == 6)
check("midgame fight opens a push window", Pacing.respawn(1200) == 26)
check("late deaths capped", Pacing.respawn(1800) == 35 and Pacing.respawn(3600) == 35)
check("no negative respawn", Pacing.respawn(-1000) == 6)
for _, boundary in { {900, 1, 1.25}, {1200, 1.25, 1.5}, {1500, 1.5, 2}, {1800, 2, 3} } do
	check("siege stage boundary", Pacing.structureDamage(boundary[1] - .01) == boundary[2] and Pacing.structureDamage(boundary[1]) == boundary[3])
end
check("overtime siege is bounded", Pacing.structureDamage(7200) == 3)
for _, stage in {{0,325,85}, {359.99,325,85}, {360,400,105}, {720,500,130}, {1080,575,150}, {1440,650,170}, {7200,650,170}} do
	local xp, gold = 0, 0
	local rewards = Config.laneRewards(stage[1])
	local melee, ranged = 0, 0
	for _, kind in Minions.waveAt(stage[1]) do
		xp += rewards[kind].XP; gold += rewards[kind].Gold
		if kind == "Melee" then melee += 1 elseif kind == "Ranged" then ranged += 1 end
	end
	check("wave composition at " .. stage[1], melee == 3 and ranged == 1 and #Minions.waveAt(stage[1]) == 4)
	check("wave budget at " .. stage[1], xp == stage[2] and gold == stage[3])
end
check("active cap stays fixed", Minions.activeLimit(0) == 108 and Minions.activeLimit(7200) == 108)
local function siegeTotal(elapsed: number): number
	local used: {[string]: {number}} = {Melee={}, Ranged={}}
	local total = 0
	for tick = 0, 59 do
		for _, kind in Minions.waveAt(elapsed) do
			local base = Minions.Types[kind]
			if Pacing.claimTowerAttack(used[kind], if kind == "Melee" then 3 else 1, tick / 10, base.AttackCooldown) then
				total += base.Damage
			end
		end
	end
	return total
end
check("opening and late waves have equal siege damage", siegeTotal(0) == 168 and siegeTotal(0) == siegeTotal(7200))
local slots = {}
check("fresh tower slot", Pacing.claimTowerAttack(slots, 1, 0, 1.8))
check("replacement waits out previous shot", not Pacing.claimTowerAttack(slots, 1, 1.79, 1.8))
check("replacement can attack when available", Pacing.claimTowerAttack(slots, 1, 1.8, 1.8))
check("opening damage", Pacing.minionDamageMultiplier(179.99, false) == 1)
check("damage growth begins after three minutes", Pacing.minionDamageMultiplier(180, false) == 1.15)
check("late wave damage", Pacing.minionDamageMultiplier(1800, false) == 2.5)
check("breached lane damage bonus", Pacing.minionDamageMultiplier(1800, true) == 3.75)
check("no unbounded damage growth", Pacing.minionDamageMultiplier(7200, true) == 3.75)
for _, elapsed in {0, 180, 1440, 7200} do
	for _, kind in Minions.waveAt(elapsed) do
		local unit = Minions.Types[kind]
		check("lane health for " .. kind, unit.MaxHealth == (if kind == "Melee" then 360 else 330))
		local scaled = unit.Damage * Pacing.minionDamageMultiplier(elapsed, false)
		check("flat lane bonus for " .. kind, Minions.damageAgainstMinion(kind, scaled) == scaled + (if kind == "Melee" then 32 else 48))
	end
end
-- Equal front lines trading one-on-one. Leave time for last hits and retargeting
-- before reinforcements arrive, even if every cooldown costs an extra AI update.
for kind, unit in Minions.Types do
	local hit = Minions.damageAgainstMinion(kind, unit.Damage)
	local intervals = math.ceil(unit.MaxHealth / hit) - 1
	check(kind .. " duel allows last hits", intervals * unit.AttackCooldown >= Minions.WaveInterval * .4)
	check(kind .. " duel ends before reinforcements", intervals * (unit.AttackCooldown + Minions.UpdateInterval) < Minions.WaveInterval)
end
for _, lanes in { {3, 3, 3}, {2, 2, 2}, {1, 1, 1} } do
	check("scattered damage does not expose core", not Structures.canReceive("Base", Structures.baseBlockers(lanes)))
end
for _, lanes in { {0, 3, 3}, {3, 0, 3}, {3, 3, 0}, {0, 0, 0} } do
	check("any cleared lane exposes core", Structures.canReceive("Base", Structures.baseBlockers(lanes)))
end
check("empty registry does not expose core", not Structures.canReceive("Base", Structures.baseBlockers({})))
check("inner tower still requires its own front tower", not Structures.canReceive("Tower", 0, 1))
local state = Match.new({"Blue", "Red"})
Match.advance(state, 100, 10, 10, 5, Minions.FirstWaveDelay)
Match.advance(state, 105, 10, 10, 5, Minions.FirstWaveDelay)
check("late clock cannot award victory", not Match.advance(state, 4000, 10, 10, 5, 5) and state.phase == "InProgress")
check("core destruction still wins", Match.eliminate(state, "Red", 4000) and state.winner == "Blue")
check("finished match cannot spawn waves", not Match.waveDue(state, 5000, Minions.WaveInterval))

-- Progression projection through the real reward allocator and level thresholds.
-- These are lane-exposure scenarios, NOT simulated 5v5 match durations.
local players: {Rewards.PlayerSample} = {
	{userId = 1, teamId = "Blue", active = true, alive = true, inRange = true},
	{userId = 2, teamId = "Blue", active = true, alive = true, inRange = true},
}
local totalXP = 0
for level = 1, Config.MaxLevel - 1 do totalXP += Progression.required(level) end
check("level curve preserved", totalXP == 23200)
for _, exposure in {60, 70, 80, 100} do
	local hero, support = Progression.new(), Progression.new()
	local endAt = 0
	for wave = 1, 200 do
		-- Evenly distribute missed waves, instead of one long absence.
		local received = math.floor(wave * exposure / 100) > math.floor((wave - 1) * exposure / 100)
		if received then
			local elapsed = Minions.FirstWaveDelay + (wave - 1) * Minions.WaveInterval
			for _, kind in Minions.waveAt(elapsed) do
				local reward = Config.laneRewards(elapsed)[kind]
				local plan = Rewards.plan({kind="Minion", teamId="Red", killer={teamId="Blue"}, assists={}}, players, reward, Config.HeroReward, Config.AssistReward, true)
				Progression.addXP(hero, plan[1].XP); Progression.addXP(support, plan[2].XP)
			end
		end
		endAt = Minions.FirstWaveDelay + 35 + (wave - 1) * Minions.WaveInterval
		if hero.Level == Config.MaxLevel then break end
	end
	check("support reaches same level without last hits", support.Level == hero.Level)
	check("active lane reaches cap before thirty minutes", hero.Level == Config.MaxLevel and endAt <= 30 * 60)
	if exposure >= 80 then check("high exposure reaches cap around minutes 18 to 23", endAt>=18*60 and endAt<=23*60) end
	if exposure == 60 then check("moderate exposure reaches cap after rewards start growing", endAt > 12 * 60) end
	print(string.format("PROJECTION %d%% lane XP: level 30 at %02d:%02d (35s travel, no kills/jungle)", exposure, math.floor(endAt / 60), endAt % 60))
end
print("ALL PASS: " .. count .. " match pacing checks")
