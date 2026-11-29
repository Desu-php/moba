--!strict
-- A balance target, not an automatic victory timer. Only destroying the core wins.
return table.freeze({
	TargetMinSeconds = 20 * 60, TargetMaxSeconds = 30 * 60,
	Respawn = { Minimum = 6, Maximum = 35, SecondsPerMinute = 1 },
	Minions = {
		GrowthInterval = 180, HealthPerStep = 0.20, DamagePerStep = 0.15,
		MaxSteps = 10, BreachedLaneHealth = 1.5, BreachedLaneDamage = 1.5,
	},
	Siege = {
		{ At = 0, Multiplier = 1 },
		{ At = 15 * 60, Multiplier = 1.25 },
		{ At = 20 * 60, Multiplier = 1.5 },
		{ At = 25 * 60, Multiplier = 2 },
		{ At = 30 * 60, Multiplier = 3 },
	},
})
