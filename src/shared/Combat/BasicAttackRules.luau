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
-- Half-angles in degrees. The outer edge of the hand strike fits inside
-- the original 6.5-stud wide box at full reach. TrackingAngle only breaks
-- ties between free-aim candidates near the pointer.
Rules.AssistAngle = 32
Rules.TrackingAngle = 8
local strikeSlope = math.tan(math.rad(Rules.AssistAngle))
local epsilon = 1e-5 -- CFrame transforms round to float32 at the sector boundary.

-- Target-locked attack, as in MOBA basic attacks. A swing starts when the
-- target is within weapon reach plus a small tolerance for the attacker's
-- delayed view. Once it has started, the impact only needs the same target
-- inside the leash. Running cannot escape a committed swing; a long dash,
-- a blink, death, invisibility or a wall can.
Rules.StartTolerance = 1.5
Rules.Leash = 4
Rules.MaxRise = 3

function Rules.inStrikeCone(side: number, forward: number, height: number, reach: number): boolean
	return forward > 0 and math.abs(side) <= forward * strikeSlope + epsilon and math.abs(height) <= 2.5
		and side*side + forward*forward + height*height <= reach*reach + epsilon
end

-- Offset from the attacker's root to the target's root. Facing is irrelevant:
-- the attacker turns to its lock. The body radius extends a giant's reach.
function Rules.withinReach(dx: number, dy: number, dz: number, reach: number, radius: number, extra: number): boolean
	if not (math.abs(dy) <= Rules.MaxRise) then return false end
	local limit = reach + math.max(0, radius) + extra
	return dx*dx + dz*dz <= limit*limit + epsilon
end

function Rules.startReach(reach: number): number
	return reach + Rules.StartTolerance
end

-- Presentation of another fighter's locked swing. That client aimed at where
-- it saw the target, which trails where this client shows it, so the swing
-- would land on air here. The body turns to the target as shown here and
-- steps across the gap beyond its reach by the impact, then returns. Root,
-- hurtbox and server checks never move. Weapons beyond LungeReach belong to
-- giant forms drawn by their own visuals.
Rules.LungeReach = 11
Rules.LungeLimit = Rules.StartTolerance + Rules.Leash
function Rules.swingView(now: number, at: number, hitAt: number, ends: number, gap: number): (number, number)
	if not (now >= at and now < ends and ends > at) then return 0, 0 end
	local turn = math.min(1, (now - at)/.06, (ends - now)/.08)
	local impact = if hitAt > at and hitAt < ends then hitAt else at + (ends - at)*.36
	local x = if now <= impact then (now - at)/(impact - at) else 1 - (now - impact)/(ends - impact)
	local step = x*x*(3 - 2*x)
	return math.max(0, turn), math.clamp(gap, 0, Rules.LungeLimit)*step
end

function Rules.aimScore(side: number, forward: number, hero: boolean, preferred: boolean, reach: number): number
	if reach > 6 then
		return math.abs(side) - (if hero then .3 else 0) - (if preferred then .18 else 0)
	end
	local angle = math.deg(math.atan2(math.abs(side), forward))
	local distance = math.sqrt(side*side + forward*forward)
	local fringe = math.max(0, distance - reach) * 3
	-- Break near ties around the pointer. Even a held hero cannot steal an
	-- aimed last hit from the centre merely by being somewhere in the sector.
	local bias = if angle <= Rules.TrackingAngle then (if hero then 2 else 0) + (if preferred then 1.5 else 0) else 0
	return angle + fringe - bias
end

function Rules.speed(profile: Profile, agility: number, tempo:number?): number
 if agility ~= agility or math.abs(agility) == math.huge then agility = 0 end
 return math.min(1 + math.max(0, agility) * profile.AttackSpeedPerAgility + (tempo or 0)*.01, profile.MaxAttacksPerSecond * profile.AttackCooldown)
end
return Rules
