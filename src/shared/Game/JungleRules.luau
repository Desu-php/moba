--!strict
-- Engine-independent camp lifecycle; all time and distances supplied by application.
export type Camp = { mode: string, respawnAt: number }
local Rules = {}
function Rules.new(): Camp return { mode = "Idle", respawnAt = 0 } end
function Rules.hostile(aNeutral: boolean, bNeutral: boolean, aActive: boolean, bActive: boolean): boolean
	return (aNeutral and not bNeutral and bActive) or (bNeutral and not aNeutral and aActive)
end
function Rules.die(camp: Camp, now: number, delay: number)
	if camp.mode == "Dead" then return end
	camp.mode = "Dead"; camp.respawnAt = now + delay
end
function Rules.step(camp: Camp, now: number, running: boolean, homeDistance: number, targetValid: boolean, targetHomeDistance: number, leash: number): string
	if not running then return "Stopped" end
	if camp.mode == "Dead" then return if now >= camp.respawnAt then "Spawn" else "Dead" end
	if camp.mode == "Returning" then
		if homeDistance <= 3 then camp.mode = "Idle" end
	elseif homeDistance > leash or (targetValid and targetHomeDistance > leash) then camp.mode = "Returning"
	elseif targetValid then camp.mode = "Chasing"
	elseif homeDistance > 3 then camp.mode = "Returning"
	else camp.mode = "Idle" end
	return camp.mode
end
-- Small packs punish trading hits with the whole group. The single seal
-- guardians already have a larger health pool and hit harder individually.
local healthPercent = {180, 150, 150}
local damagePercent = {250, 200, 190}
-- Even the smallest pack member should survive the opening unarmed hit.
local juvenileHealth = .32
function Rules.attackPower(tier: number, base: number): number
	return if tier >= 4 then base else base * damagePercent[tier] / 100
end

function Rules.memberStats(tier: number, hp: number, damage: number, slot: number, elapsed: number): (number, number)
	if tier >= 4 then return hp, damage end
	local step = math.clamp(math.floor(elapsed / 180), 0, 8)
	local health = hp * healthPercent[tier] / 100 * (if slot > 1 then juvenileHealth else 1) * (1 + .32 * step)
	local power = Rules.attackPower(tier, damage) * (if slot > 1 then .43 else 1) * (1 + .16 * step)
	return math.round(health), math.round(power)
end

-- A complete pack pays one recovery budget. Spirit replaces the normal chakra rate.
function Rules.recovery(tier: number, count: number, spirit: boolean): (number, number)
	local health = if tier >= 4 then .055 else .03
	local chakra = if spirit then .12 elseif tier >= 4 then .065 else .04
	return health / count, chakra / count
end

-- Four lane waves per 80-second rotation. Rounding stays in the seal camps.
function Rules.reward(tier:number, waveGold:number, waveXP:number, slot:number, count:number): {Gold:number, XP:number}
	local function share(total:number):number
		local small=math.round(total*.24/count)
		return if slot==1 then total-small*(count-1) else small
	end
	local function amount(wave:number, light:number, medium:number, base:number):number
		local a,b=math.round(wave*light/base),math.round(wave*medium/base)
		return share(if tier==1 then a elseif tier==2 then b else wave*2-a-b)
	end
	if tier>=4 then return {Gold=waveGold*2,XP=waveXP*2} end
	return {Gold=amount(waveGold,35,55,85),XP=amount(waveXP,250,425,650)}
end
return Rules
