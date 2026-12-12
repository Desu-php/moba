--!strict
-- Positions relative to MapConfig.Origin; decorative plinths sit outside lane centerlines.
local priority: { [string]: number } = { Minion = 1, Hero = 2, Summon = 3 }
return {
	Health = 600, Range = 28, AttackInterval = 1.2, Windup = 0.3,
	UpdateInterval = 0.1, AggroDuration = 3, TeamGold = 50,
	TargetPriority = priority,
	-- Threats to an allied hero override normal lane priority. Lower wins.
	DefensePriority = { Hero = 1, Summon = 2, Minion = 3 } :: { [string]: number },
	HeroRamp = { PerHit = 0.4, MaxStacks = 3, Timeout = 3 },
	AllowSummons = true, -- Source clones are damageable illusions; DamageService excludes legacy cosmetics.
	-- Lane creeps have 500 HP. 90/135/180 kill in 6/4/3 shots without hero ramp.
	-- Ordered from the river/front line toward the defending team's base.
	Tiers = {
		{ Name = "Внешняя", Mark = "I", HealthMultiplier = 1, HeroDamage = 110, MinionDamage = 90, NeutralDamage = 18, IntervalMultiplier = 1, Height = 0 },
		{ Name = "Внутренняя", Mark = "II", HealthMultiplier = 1.75, HeroDamage = 145, MinionDamage = 135, NeutralDamage = 27, IntervalMultiplier = 1.1/1.2, Height = 2 },
		{ Name = "Базовая", Mark = "III", HealthMultiplier = 2.75, HeroDamage = 180, MinionDamage = 180, NeutralDamage = 36, IntervalMultiplier = 1/1.2, Height = 4 },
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
