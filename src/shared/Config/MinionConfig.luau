--!strict
export type Stats = { MaxHealth: number, Damage: number, AttackCooldown: number, AttackRange: number, DetectionRange: number, WalkSpeed: number }
local types: { [string]: Stats } = {
	Melee = { MaxHealth = 360, Damage = 8, AttackCooldown = 1.2, AttackRange = 5, DetectionRange = 16, WalkSpeed = 12 },
	Ranged = { MaxHealth = 330, Damage = 12, AttackCooldown = 1.8, AttackRange = 18, DetectionRange = 24, WalkSpeed = 12 },
}
-- Flat bonus against other lane units only. Growth and breach bonuses apply once.
local laneBonus = 4
local function damageAgainstMinion(kind: string, scaledDamage: number): number
	return scaledDamage + types[kind].Damage * laneBonus
end
-- First wave on each lane, followed by one reinforcement every six minutes.
local opening = table.freeze({ "Melee", "Melee", "Melee", "Ranged" })
local reinforcements = { "Melee", "Ranged", "Melee", "Melee" }
local sizeInterval = 6 * 60
local function reinforcementCount(elapsed: number): number
	return math.clamp(math.floor(elapsed / sizeInterval), 0, #reinforcements)
end
local openingCapacity = 108
local function activeLimit(elapsed: number): number
	return openingCapacity + reinforcementCount(elapsed) * (openingCapacity / #opening)
end
local function waveAt(elapsed: number): {string}
	local count = reinforcementCount(elapsed)
	local wave = table.clone(opening)
	for index = 1, count do table.insert(wave, reinforcements[index]) end
	return wave
end
return table.freeze({
	Types = types, damageAgainstMinion = damageAgainstMinion, WaveComposition = opening, waveAt = waveAt,
	FirstWaveDelay = 5, WaveInterval = 20, MaxActiveNPCs = activeLimit(sizeInterval * #reinforcements), activeLimit = activeLimit,
	UpdateInterval = 0.15, SpawnSpacing = 4.2, SpawnGrace = 0.3,
	BodyDiameter = 3.4, Separation = 4.2, AvoidanceRadius = 6,
	StructureDetectionRange = 24, -- Includes both edges of the lane formation.
	AggroDuration = 2.3, AggroCooldown = 3, HeroAggroRange = 500/16, MaxPursuitDistance = 32,
	WaypointRadius = 3, StuckTime = 3, ProgressDistance = 1,
	MaxRecoveryAttempts = 3, RecoveryOffset = 5, CorpseLifetime = 1,
	SpatialCellSize = 24, ProjectileDuration = 0.18,
	DebugPerformance = false, DiagnosticInterval = 10,
})
