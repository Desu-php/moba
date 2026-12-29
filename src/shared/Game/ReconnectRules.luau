--!strict
-- Server snapshots hold only plain values. No models, connections, callbacks
-- or writable inventory tables are shared across Player instances.
local Profiles = require("./ProgressionRules")
local Pacing = require("./MatchPacingRules")
local Arena = require("./ArenaRules")
local Rules = {}

function Rules.profile(source: Profiles.Profile): Profiles.Profile
	local copy = table.clone(source)
	copy.Learned = table.clone(source.Learned)
	copy.Owned = table.clone(source.Owned)
	copy.ReadyAt = table.clone(source.ReadyAt)
	copy.RefundUntil = table.clone(source.RefundUntil)
	copy.Charges = {}
	for item, stack in source.Charges do copy.Charges[item] = table.clone(stack) end
	return copy
end

function Rules.respawnAt(deadline: number?, health: number?, now: number, startedAt: number, arena: boolean): number?
	if deadline then return deadline end
	if not health or health > 0 then return nil end
	-- A lethal hit can precede the deferred Humanoid.Died callback.
	local elapsed = math.max(0, now - startedAt)
	return now + (if arena then Arena.respawn(Arena.Duration - elapsed) else Pacing.respawn(elapsed))
end

-- Timed, self-contained statuses, without cast windups, summon ownership,
-- dimension flags, visual markers or mode toggles owned by another actor.
local timed = {
	"ArenaShield", "ArenaCombat", "ArenaBuffUntil", "ItemCombatUntil", "ForestCombatUntil", "ForestRevealUntil",
	"ItemSilenceUntil", "ItachiDisarmUntil", "ItachiBlindUntil", "NejiSilenceUntil", "WoundedUntil", "ReceiverUntil",
	"WebUntil", "EmberUntil", "GuySlowUntil", "BellSlowUntil", "MadaraPollenUntil", "MadaraRootsUntil",
	"MiniRasenshurikenSlowUntil", "KunaiSlowUntil", "PulseUntil", "BlinkSlowUntil", "ObitoWoodSlowUntil",
	"ChibakuSlowUntil", "GravitySlowUntil", "RinneganSlowUntil", "SnakePoisonUntil", "OilUntil",
	"BanshoRootUntil", "CastRootUntil", "KakashiRootUntil", "SasukeGenjutsuUntil", "DispelSlowUntil",
	"ShinraGuardUntil", "SoulShieldUntil", "GuyFlurryUntil", "MedicLockUntil",
	"SpiritUntil", "VitalityUntil", "ClayUntil", "BannerUntil", "MarchUntil", "SmokeUntil",
}
local gear = {
	"GeneralUntil", "AsuraUntil", "BlinkStrikeUntil", "ReturnKnotUntil", "RiverShellUntil", "ByakugoUntil",
	"BarrierUntil", "TempestUntil", "EclipseUntil", "MirrorUntil",
}
local details = {
	ArenaBuffUntil = {"ArenaBuff"}, GuySlowUntil = {"GuySlowFactor"}, OilUntil = {"OilMoveMultiplier"},
	SnakePoisonUntil = {"SnakePoisonMove", "SnakePoisonAttack", "SnakePoisonArmor"},
}
function Rules.effects(source: {[string]: any}, now: number, arena: boolean): {[string]: any}
	local values = {}
	local function collect(list: {string})
		for _, name in list do
			local finish = source[name]
			if typeof(finish) ~= "number" or finish <= now then continue end
			values[name] = finish
			for _, key in (details :: {[string]: {string}})[name] or {} do values[key] = source[key] end
		end
	end
	collect(timed)
	if not arena then collect(gear) end
	return values
end

function Rules.cooldowns(source: {[string]: any}, now: number): {[string]: number}
	local windows = {}
	for name, finish in source do
		if name:sub(1, 6) ~= "Ready_" or typeof(finish) ~= "number" or finish <= now then continue end
		local start = "CooldownStart_" .. name:sub(7)
		windows[name] = finish
		if typeof(source[start]) == "number" then windows[start] = source[start] end
	end
	return windows
end

return table.freeze(Rules)
