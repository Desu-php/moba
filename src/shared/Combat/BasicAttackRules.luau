--!strict
-- Shared cadence for the authoritative attack and its local animation.
export type Profile = { read AttackCooldown: number, read AttackSpeedPerAgility: number, read MaxAttacksPerSecond: number }
local Rules = {}
type Strike = { key: string, interval: number, duration: number, windup: number, power: number }
local function strike(key: string, interval: number, duration: number, windup: number, power: number): Strike
	return {key = key, interval = interval, duration = duration, windup = windup, power = power}
end
-- Intervals are fractions of weapon cooldown. Durations and windups are seconds.
local series: {[string]: {Strike}} = {
	Shinobi = {strike("Punch1", .32, .42, .15, .72), strike("Punch2", .68, .50, .18, .82)},
	RockLee = {strike("Punch1", .24, .34, .12, .69), strike("Punch2", .25, .36, .13, .69), strike("SideKick", .65, .66, .28, 1.18)},
	MightGuy = {strike("Punch1", .34, .48, .17, .84), strike("Punch2", .36, .50, .18, .86), strike("PowerKick", .78, .82, .36, 1.55)},
}
function Rules.nextStep(style: string?, previous: number, readyAt: number, now: number): number
	local chain = if style then series[style] else nil
	if not chain or previous == 0 or now > readyAt + .42 then return 1 end
	return previous % #chain + 1
end
function Rules.strike(style: string?, step: number): Strike?
	local chain = if style then series[style] else nil
	return if chain then chain[step] else nil
end
function Rules.timing(profile: {read AttackCooldown: number, read AttackDuration: number, read HitDelay: number}, move: Strike?, speed: number): (number, number, number)
	if not move then return math.max(profile.AttackCooldown, profile.AttackDuration)/speed, profile.AttackDuration/speed, profile.HitDelay/speed end
	local duration = move.duration / math.min(speed, 2)
	return math.max(duration, profile.AttackCooldown * move.interval / speed), duration, duration * move.windup / move.duration
end
function Rules.summary(profile: {read MeleeStyle: string, read AttackCooldown: number, read AttackDuration: number, read HitDelay: number}, speed: number): (number, number, number)
	local chain = series[profile.MeleeStyle]
	if not chain then return speed / profile.AttackCooldown, 1, 1 end
	local duration, minimum, maximum = 0, math.huge, 0
	for _, move in chain do
		duration += Rules.timing(profile, move, speed)
		minimum = math.min(minimum, move.power)
		maximum = math.max(maximum, move.power)
	end
	return #chain / duration, minimum, maximum
end
-- Native weapon roll: Hpal/Nrob/Ewar inherit two dice; the map sets three sides.
function Rules.roll(count:number,sides:number,random:(number,number)->number):number
 local result=0
 for _=1,count do result+=random(1,sides) end
 return result
end
-- Body-sized attacks use camera-relative angles so a nearer creep cannot win
-- simply because its distance from the same aim ray is smaller.
Rules.AssistAngle = 55
Rules.MaxStep = 2.5
Rules.TrackingAngle = 20

function Rules.assistReach(reach: number): number
	return reach + (if reach <= 6 then 3 else 1.75)
end

function Rules.inAssistCone(side: number, forward: number, height: number, reach: number): boolean
	local angle = if reach <= 6 then Rules.AssistAngle else 30
	return forward > 0 and math.abs(side) <= forward * math.tan(math.rad(angle)) and math.abs(height) <= 2.5
		and side*side + forward*forward + height*height <= Rules.assistReach(reach)^2
end

function Rules.aimScore(side: number, forward: number, hero: boolean, preferred: boolean, reach: number): number
	if reach > 6 then
		return math.abs(side) - (if hero then .3 else 0) - (if preferred then .18 else 0)
	end
	local angle = math.deg(math.atan2(math.abs(side), forward))
	local distance = math.sqrt(side*side + forward*forward)
	local fringe = math.max(0, distance - reach) * 3
	local stickiness = if preferred then (if hero then 28 else 12) else 0
	return angle + fringe - (if hero then 14 else 0) - stickiness
end

function Rules.speed(profile: Profile, agility: number, tempo:number?): number
 if agility ~= agility or math.abs(agility) == math.huge then agility = 0 end
 return math.min(1 + math.max(0, agility) * profile.AttackSpeedPerAgility + (tempo or 0)*.01, profile.MaxAttacksPerSecond * profile.AttackCooldown)
end
return Rules
