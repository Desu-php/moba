--!strict
-- Positions relative to MapConfig.Origin; decorative plinths sit outside lane centerlines.
return {
	Health = 600, Range = 28, AttackInterval = 1.2, Windup = .3, Flight = .2,
	-- The valley has 38 studs to either bank. Leave time to wind up
	-- against runners without bringing the wave into combat any earlier.
	SingleLaneRange = 46,
	GuardDetectionRange = 32,
	UpdateInterval = .1, TeamGold = 50, UnsupportedDamage = .25,
	-- A tie within the acquisition tick goes to the front line. Once
	-- acquired, the first valid enemy keeps the tower's attention.
	TargetPriority = { Minion = 1, Summon = 3, Hero = 4 } :: { [string]: number },
	-- Wild Rift 7.0 anti-dive curve. Keep our own tier stats and lane cadence.
	HeroRamp = { Multipliers = {1, 1.5, 2.15, 3}, Timeout = 3, Interval = 1 },
	-- Both lane roles (360/330 HP) fall in 6/4/3 shots without hero ramp.
	-- Ordered from the river/front line toward the defending team's base.
	Tiers = {
		{ Name = "Внешняя", Mark = "I", HealthMultiplier = 1, HeroDamage = 110, MinionDamage = 60, IntervalMultiplier = 1, Height = 0 },
		{ Name = "Внутренняя", Mark = "II", HealthMultiplier = 1.75, HeroDamage = 145, MinionDamage = 90, IntervalMultiplier = 1.1/1.2, Height = 2 },
		{ Name = "Базовая", Mark = "III", HealthMultiplier = 2.75, HeroDamage = 180, MinionDamage = 120, IntervalMultiplier = 1/1.2, Height = 4 },
	},
	Positions = {
		Blue = {
			Top = { { -102, 4, -214 }, { -218, 4, -230 }, { -343, 4, -56 } },
			Mid = { { -124, 4, 47 }, { -229, 4, 29 }, { -300, 4, 7 } },
			Bottom = { { -102, 4, 214 }, { -218, 4, 230 }, { -333, 4, 53 } },
		},
		Red = {
			Top = { { 102, 4, -214 }, { 218, 4, -230 }, { 333, 4, -53 } },
			Mid = { { 124, 4, -47 }, { 229, 4, -29 }, { 300, 4, -7 } },
			Bottom = { { 102, 4, 214 }, { 218, 4, 230 }, { 343, 4, 56 } },
		},
	},
	Visual = { ProjectileDuration = 0.16, RuinFlashLifetime = 0.65, MaxEffects = 24, ViewDistance = 220 },
}
