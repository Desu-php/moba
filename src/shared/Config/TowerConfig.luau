--!strict
-- Positions relative to MapConfig.Origin; decorative plinths sit outside lane centerlines.
return {
	Health = 600, Range = 28, SingleLaneRange = 46, GuardDetectionRange = 32,
	UpdateInterval = .1, TeamGold = 50, UnsupportedDamage = .25,
	-- Scale distances, not the time to cross the attack radius.
	AttackInterval = .9, Windup = .6, ProtectionRatio = 500/700, SpeedRatio = 750/700,
	DeaggroCooldown = 2.5, MaxFlight = 4, DamageSpread = 2,
	Targets = { Minion = true, Summon = true, Hero = true } :: { [string]: boolean },
	Tiers = {
		{ Name = "Внешняя", Mark = "I", HealthMultiplier = 1, Damage = 90, Height = 0 },
		{ Name = "Внутренняя", Mark = "II", HealthMultiplier = 1.75, Damage = 172, Height = 2 },
		{ Name = "Базовая", Mark = "III", HealthMultiplier = 2.75, Damage = 172, Height = 4 },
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
	Visual = { FountainDuration = 0.16, RuinFlashLifetime = 0.65, MaxEffects = 24, ViewDistance = 220 },
}
