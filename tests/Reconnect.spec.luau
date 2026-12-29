--!strict
local Recovery = require("../src/shared/Game/ReconnectRules")
local Progression = require("../src/shared/Game/ProgressionRules")
local Items = require("../src/shared/Config/ItemConfig")
local Profiles = Progression.configure(require("../src/shared/Config/ProgressionConfig"),Items.Items)
local Pacing = require("../src/shared/Game/MatchPacingRules")
local count = 0
local function check(ok: boolean, name: string)
	assert(ok, name)
	count += 1
end

local p = Profiles.new()
p.Level, p.CurrentXP, p.TotalKills, p.TotalDeaths, p.TotalMinionKills, p.Assists = 9, 31, 4, 3, 37, 8
p.Charges.Kunai = {53,78}
p.ReadyAt.Leaf = 114
p.Learned.Rasengan = 2
p.NextThrow = 98
Profiles.recordPurchase(p,"IronBlade",80)
local saved = Recovery.profile(p)
table.clear(p.Owned)
p.ReadyAt.Leaf = 0
p.Charges.Kunai[1] = 0
table.clear(p.RefundUntil)
p.Learned.Rasengan = 0
check(saved.Owned.IronBlade and saved.RefundUntil.IronBlade == 80 + Items.FullRefundSeconds, "purchase and original receipt")
check(saved.ReadyAt.Leaf == 114 and saved.Charges.Kunai[1] == 53 and saved.NextThrow == 98, "nested inventory isolation")
check(saved.Learned.Rasengan == 2 and saved.Level == 9 and saved.CurrentXP == 31, "rank, level and XP")
check(saved.TotalKills == 4 and saved.TotalDeaths == 3 and saved.Assists == 8 and saved.TotalMinionKills == 37, "score")
check(Recovery.respawnAt(107,0,103,0,false) == 107, "do not restart a death timer")
check(Recovery.respawnAt(107,0,130,0,true) == 107, "elapsed respawn is immediately due")
check(Recovery.respawnAt(nil,0,103,0,true) == 107 and Recovery.respawnAt(nil,0,559,0,true) == 561, "arena lethal damage before Died")
check(Recovery.respawnAt(nil,0,103,0,false) == 103 + Pacing.respawn(103), "valley lethal damage before Died")
check(Recovery.respawnAt(nil,1,103,0,false) == nil, "living hero")
local attrs = {
	Ready_A = 130, CooldownStart_A = 79, Ready_B = 100, CooldownStart_B = 22,
	ArenaBuff = 2, ArenaBuffUntil = 110, ArenaShield = 101, BarrierUntil = 111,
	WoundedUntil = 105, MedicLockUntil = 108, SpiritUntil = 112, VitalityUntil = 118, SnakePoisonUntil = 107, SnakePoisonArmor = 4,
	AbilityEndsAt = 144, LifeId = 41, InVillage = true, ObitoRealm = 25, CombatDisabled = true,
}
local window = Recovery.cooldowns(attrs,100)
check(window.Ready_A == 130 and window.CooldownStart_A == 79 and not window.Ready_B and not window.CooldownStart_B, "cooldown starts/deadlines")
check(next(Recovery.cooldowns(window,130)) == nil,"expired on return")
local effects = Recovery.effects(attrs,102,true)
check(Recovery.effects(attrs,102,false).MedicLockUntil == 108 and not Recovery.effects(attrs,108,false).MedicLockUntil, "sanctuary lockout keeps its deadline")
check(not effects.ArenaShield and effects.ArenaBuff == 2 and effects.ArenaBuffUntil == 110, "no new shield")
check(effects.WoundedUntil == 105 and effects.SnakePoisonArmor == 4, "timed debuffs")
check(not effects.BarrierUntil and Recovery.effects(attrs,102,false).BarrierUntil == 111, "artifact buffs drop")
check(not effects.CombatDisabled and not effects.LifeId and not effects.ObitoRealm and not effects.AbilityEndsAt, "exclude identity, casts and world references")
check(Recovery.effects(attrs,112,false).VitalityUntil == 118 and not Recovery.effects(attrs,112,false).SpiritUntil, "forest seals")
check(next(Recovery.effects(effects,119,true)) == nil, "no restarted effects")
print(string.format("PASS Reconnect (%d checks)",count))
