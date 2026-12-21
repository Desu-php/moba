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
-- Every lane rolls out a complete mirrored formation, including in overtime.
local formation = table.freeze({ "Melee", "Melee", "Melee", "Ranged" })
local capacity = 108
local function activeLimit(_elapsed: number): number return capacity end
local function waveAt(_elapsed: number): {string} return formation end
local windup = table.freeze({Melee = .38, Ranged = .58})
-- Both villages use the same profiles. A cast has its own reach and clock.
local guards = table.freeze({
	MinEnemies = 3, MagicResistance = 20,
	Melee = table.freeze({
		health = 2400, damage = 110, speed = 21, range = 5.8, windup = windup.Melee, delay = 1.2,
		radius = 15, cooldown = 8, areaDamage = 140, healFraction = .10, slowDuration = 0,
	}),
	Ranged = table.freeze({
		health = 1800, damage = 85, speed = 17, range = 23, windup = windup.Ranged, delay = 1.8,
		radius = 23, cooldown = 10, areaDamage = 100, healFraction = 0, slowDuration = 2,
	}),
})
return table.freeze({
	Types = types, damageAgainstMinion = damageAgainstMinion, WaveComposition = formation, waveAt = waveAt,
	FirstWaveDelay = 5, WaveInterval = 20, MaxActiveNPCs = capacity, activeLimit = activeLimit,
	UpdateInterval = 0.15, SpawnSpacing = 4.2, SpawnGrace = 0.3,
	BodyDiameter = 3.4, Separation = 4.2, AvoidanceRadius = 6,
	StructureDetectionRange = 24, -- Includes both edges of the lane formation.
	-- A targeted attack calls the nearby wave for one second. The same
	-- attack can signal both at windup and on contact.
	AggroDuration = 1, AggroRepeatGuard = .35, HeroAggroRange = 500/16, MaxPursuitDistance = 32,
	Windup = windup, Guards = guards,
	StuckTime = 3, ProgressDistance = 1,
	MaxRecoveryAttempts = 3, RecoveryOffset = 5, CorpseLifetime = 1,
	SpatialCellSize = 24, ProjectileDuration = 0.18,
	DebugPerformance = false, DiagnosticInterval = 10,
})
