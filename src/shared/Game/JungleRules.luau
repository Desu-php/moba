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
