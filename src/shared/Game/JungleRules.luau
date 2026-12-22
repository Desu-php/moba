--!strict
-- Engine-independent camp lifecycle; all time and distances supplied by application.
export type Camp = { mode: string, respawnAt: number, patience: number, updatedAt: number }
local Rules = {}
function Rules.valleyBoss(blue:number, red:number):boolean
	return blue >= 2 and red >= 2
end
function Rules.new(): Camp return { mode = "Idle", respawnAt = 0, patience = 1, updatedAt = 0 } end
function Rules.hostile(aNeutral: boolean, bNeutral: boolean, aActive: boolean, bActive: boolean): boolean
	return (aNeutral and not bNeutral and bActive) or (bNeutral and not aNeutral and aActive)
end
function Rules.die(camp: Camp, now: number, delay: number)
	if camp.mode == "Dead" then return end
	camp.mode = "Dead"; camp.respawnAt = now + delay
end
-- Only confirmed damage can wake a camp. Subsequent hits cannot refill
-- its patience, or a pair of ranged attackers could drag it indefinitely.
function Rules.provoke(camp: Camp, now: number): boolean
	if camp.mode == "Idle" then
		camp.mode, camp.updatedAt = "Chasing", now
	end
	return camp.mode == "Chasing"
end

-- Prefer recent aggressors still in the camp. A one-stud tolerance
-- prevents two attackers trading focus when standing shoulder to shoulder.
function Rules.priority(inside: boolean, recent: boolean, current: boolean, distance: number): (number, number)
	local group = (if inside then 0 else 2) + (if recent then 0 else 1)
	return group, distance - (if current then 1 else 0)
end

function Rules.step(camp: Camp, now: number, running: boolean, homeDistance: number, targetValid: boolean,
	targetHomeDistance: number, leash: number, seconds: number): string
	if not running then return "Stopped" end
	if camp.mode == "Dead" then return if now >= camp.respawnAt then "Spawn" else "Dead" end
	local delta = math.max(0, now - camp.updatedAt)
	camp.updatedAt = now
	if camp.mode == "Returning" then
		if homeDistance <= 3 then
			camp.mode, camp.patience = "Idle", 1
		end
	elseif camp.mode == "Chasing" then
		local excess = math.max(homeDistance, targetHomeDistance) - leash
		if not targetValid or excess > 0 then
			local rate = 1 + math.clamp(excess / leash, 0, 1)
			camp.patience = math.max(0, camp.patience - rate * delta / seconds)
			if camp.patience <= 1e-6 then
				camp.mode, camp.patience = "Returning", 0
			end
		else
			camp.patience = math.min(1, camp.patience + delta / seconds)
		end
	end
	return camp.mode
end

function Rules.heal(health: number, maximum: number, elapsed: number, rate: number): number
	return math.min(maximum, health + maximum * math.max(0, elapsed) * rate)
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
function Rules.reward(tier:number, waveGold:number, waveXP:number, slot:number, count:number, valley:boolean?): {Gold:number, XP:number}
	local function share(total:number):number
		local small=math.round(total*.24/count)
		return if slot==1 then total-small*(count-1) else small
	end
	-- These camps are short detours, accessible without a dedicated jungler.
	-- Round once per whole camp so juvenile kills never duplicate the budget.
	if valley then
		local fraction = if tier >= 4 then 1 elseif tier == 3 then .4 else .3
		return {Gold=share(math.round(waveGold*fraction)), XP=share(math.round(waveXP*fraction))}
	end
	local function amount(wave:number, light:number, medium:number, base:number):number
		local a,b=math.round(wave*light/base),math.round(wave*medium/base)
		return share(if tier==1 then a elseif tier==2 then b else wave*2-a-b)
	end
	if tier>=4 then return {Gold=waveGold*2,XP=waveXP*2} end
	return {Gold=amount(waveGold,35,55,85),XP=amount(waveXP,250,425,650)}
end
return Rules
