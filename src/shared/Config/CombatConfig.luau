--!strict

-- Plain Luau data: the same timing profile can be tested without Roblox.
local KuramaAvatar = require("./KuramaAvatarConfig")
local Attributes = require("./AttributeConfig")
local SasukeStats = require("./SasukeStatsConfig")
local NarutoStats = require("./NarutoStatsConfig")
local profileValues = {
	MeleeStyle = "",
	AttackCooldown = 0.5,
	InputBufferWindow = 0.12,
	AttackSpeedPerAgility = Attributes.AttackSpeedPerAgility,
	MaxAttacksPerSecond = Attributes.MaximumAttackSpeedMultiplier / .5,
	Damage = 8,
	DamageDice = 0,
	DamageSides = 0,
	CloneDamage = 5, -- Preserve the existing clone balance independently of hero M1.
	HitDelay = 0.16,
	ContactWindow = 0,
	AttackDuration = 0.42,
	MaxStunDuration = 0.8,
	HitboxSize = table.freeze({ X = 5, Y = 5, Z = 5 }),
	HitboxOffset = table.freeze({ X = 0, Y = 0, Z = -2.5 }),
	MaxTargetDistance = 6,
	MinimumForwardDot = 0.5,
	MaxTargets = 1,
	KnockbackVelocity = 35,
	KnockbackUpVelocity = 8,
	MaxKnockbackSpeed = 45,
	KnockbackWallProbeTime = 0.12,
	KnockbackWallPadding = 0.3,
	KnockbackProbeSize = table.freeze({ X = 1.5, Y = 2, Z = 1.5 }),
	AnimationSet = "Default",
	AnimationKey = "Punch1",
}
local defaultProfile = table.freeze(table.clone(profileValues))

export type AttackProfile = typeof(defaultProfile)
local profiles: { [string]: AttackProfile } = { Default = defaultProfile }
local ninja = table.clone(profileValues)
ninja.MeleeStyle = "Shinobi"
ninja.ContactWindow = 0.18
ninja.HitboxSize = table.freeze({ X = 6.5, Y = 5, Z = 5 })
ninja.AnimationSet = "OrangeNinja"
ninja.Damage=10; ninja.AttackCooldown=2
ninja.DamageDice=2; ninja.DamageSides=3
ninja.AttackSpeedPerAgility=NarutoStats.AttackSpeedPerAgility
ninja.MaxAttacksPerSecond=NarutoStats.MaximumAttackSpeedMultiplier/ninja.AttackCooldown
profiles.OrangeNinja = table.freeze(table.clone(ninja))
local kcm=table.clone(ninja);kcm.AttackCooldown=1.8
kcm.MaxAttacksPerSecond=NarutoStats.MaximumAttackSpeedMultiplier/kcm.AttackCooldown
profiles.NarutoKcm=table.freeze(kcm)
local sasuke=table.clone(profileValues)
sasuke.MeleeStyle = "Shinobi"
sasuke.ContactWindow = ninja.ContactWindow
sasuke.HitboxSize = ninja.HitboxSize
sasuke.AnimationSet="Sasuke";sasuke.Damage=10;sasuke.AttackCooldown=2
sasuke.HitDelay=.24;sasuke.AttackDuration=.68
sasuke.AttackSpeedPerAgility=SasukeStats.AttackSpeedPerAgility
sasuke.MaxAttacksPerSecond=SasukeStats.MaximumAttackSpeedMultiplier/sasuke.AttackCooldown
profiles.Sasuke=table.freeze(sasuke)
local nagato=table.clone(ninja)
nagato.AnimationSet="Default";nagato.DamageDice=1;nagato.DamageSides=3
nagato.HitDelay=.25
profiles.Nagato=table.freeze(nagato)
local itachi=table.clone(ninja)
itachi.AnimationSet="Default";itachi.HitDelay=.22;itachi.Damage=10;itachi.DamageDice=2;itachi.DamageSides=3
-- Same attack chain, attack speed, dice and single target as the unarmoured hero.
local spirit=table.clone(itachi)
profiles.Itachi=table.freeze(itachi)
spirit.MaxTargetDistance=13
spirit.HitboxSize=table.freeze({X=10,Y=9,Z=spirit.MaxTargetDistance})
spirit.HitboxOffset=table.freeze({X=0,Y=0,Z=-spirit.MaxTargetDistance/2})
profiles.ItachiSusanoo=table.freeze(spirit)
local zabuza=table.clone(ninja)
zabuza.AnimationSet="Default";zabuza.HitDelay=.32;zabuza.AttackDuration=.75
zabuza.MaxTargetDistance=170/16
zabuza.HitboxSize=table.freeze({X=8,Y=6,Z=170/16})
zabuza.HitboxOffset=table.freeze({X=0,Y=0,Z=-170/32})
profiles.Zabuza=table.freeze(zabuza)
local neji=table.clone(ninja)
neji.AnimationSet="Default";neji.HitDelay=.2;neji.Damage=10;neji.DamageDice=1;neji.DamageSides=3
profiles.Neji=table.freeze(neji)
local guy=table.clone(ninja)
guy.AnimationSet="Default";guy.HitDelay=.23
profiles.Guy=table.freeze(guy)
local madara=table.clone(ninja)
madara.AnimationSet="Default"
madara.HitDelay=.32
local madaraAvatar=table.clone(madara)
profiles.Madara=table.freeze(madara)
madaraAvatar.ContactWindow = .10
madaraAvatar.HitboxSize={X=10,Y=9,Z=12};madaraAvatar.HitboxOffset={X=0,Y=1,Z=-6}
madaraAvatar.MaxTargetDistance=13
profiles.MadaraSusanoo=table.freeze(madaraAvatar)
local obito=table.clone(ninja)
obito.AnimationSet="Default";obito.HitDelay=.5
profiles.Obito=table.freeze(obito)
local kakashi=table.clone(ninja)
kakashi.AnimationSet="Default";kakashi.DamageDice=1
profiles.Kakashi=table.freeze(kakashi)
for _, style in {"RockLee", "MightGuy"} do
	local profile = table.clone(ninja)
	profile.MeleeStyle = style
	profile.AnimationSet = "Default"
	profiles[style] = table.freeze(profile)
end
local susanoo=table.clone(profileValues);susanoo.AnimationSet="Sasuke";susanoo.Damage=10;susanoo.AttackCooldown=3;susanoo.HitDelay=.6;susanoo.AttackDuration=1.1
susanoo.AttackSpeedPerAgility=SasukeStats.AttackSpeedPerAgility
susanoo.MaxAttacksPerSecond=SasukeStats.MaximumAttackSpeedMultiplier/susanoo.AttackCooldown
susanoo.HitboxSize={X=12,Y=14,Z=16};susanoo.HitboxOffset={X=0,Y=0,Z=-8};susanoo.MaxTargetDistance=18
local perfectMadara=table.clone(susanoo)
perfectMadara.MeleeStyle="Susanoo"
perfectMadara.ContactWindow=.12
profiles.MadaraPerfectSusanoo=table.freeze(perfectMadara)
profiles.SasukeSusanoo=table.freeze(susanoo)
local kurama = table.clone(ninja)
-- Ewar attack cooldown/range from the map; windup, box and animation are the third-person adaptation.
-- Keep damage in the existing stat ledger (+90 for the form), rather than applying the bonus twice.
kurama.AttackCooldown = 2
kurama.MaxAttacksPerSecond=NarutoStats.MaximumAttackSpeedMultiplier/kurama.AttackCooldown
kurama.MeleeStyle = ""
kurama.ContactWindow = 0
kurama.HitDelay = 0.8
kurama.AttackDuration = 1.7
kurama.HitboxSize = table.freeze({ X = 18, Y = 9, Z = 16 })
kurama.HitboxOffset = table.freeze({ X = 0, Y = 0, Z = -8 })
kurama.MaxTargetDistance = KuramaAvatar.AttackReach
kurama.MinimumForwardDot = 0.25
kurama.MaxTargets = math.huge -- Every distinct enemy actually touched by the paw sweep.
kurama.AnimationSet = "Kurama"
kurama.AnimationKey = "ClawSwipe"
profiles.Kurama = table.freeze(kurama)

return table.freeze({
	DefaultProfile = "Default",
	Profiles = table.freeze(profiles),
	RemoteLimit = table.freeze({ Burst = 8, RequestsPerSecond = 20, RejectReplyInterval = 0.25 }),
	MaxRequestId = 2147483647,
	PredictionTimeout = 1.5,
	-- Replication interpolation added to network latency when a server
	-- check replays what an attacker saw. Bounded by MeleeHistory.MaxAge.
	ViewDelay = 0.12,
	CharacterReadyTimeout = 15,
	PositionEpsilon = 0.001,
	AnimationFadeTime = 0.06,
	AnimationCorrectionThreshold = 0.08,
})
