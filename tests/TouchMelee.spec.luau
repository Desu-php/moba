--!strict
-- Locked melee between moving fighters, with the same reach rules, swing
-- timings and server rewind bounds as live M1. Positions are 2D (x, z).
local Rules = require("../src/shared/Combat/BasicAttackRules")
local State = require("../src/shared/Combat/CombatState")
local Combat = require("../src/shared/Config/CombatConfig")
local profiles = Combat.Profiles
local speed = 275/16
local maxAge = .35 -- MeleeHistory.MaxAge

type Path = (number) -> (number, number)
local function line(x: number, z: number, vx: number, vz: number): Path
	return function(t: number) return x + vx*t, z + vz*t end
end

-- The server accepts the present position or one within `rewind`.
local function reachable(attacker: Path, target: Path, now: number, rewind: number, reach: number, extra: number): boolean
	local ax, az = attacker(now)
	local t = now
	while t >= now - rewind - 1e-9 do
		local tx, tz = target(t)
		if Rules.withinReach(tx-ax, 0, tz-az, reach, 0, extra) then return true end
		t -= 1/60
	end
	return false
end

-- The client swings when its delayed view shows the target in start reach.
-- `plant` stops the attacker for the rest of the duel once it swings.
-- Returns whether the swing was accepted and whether it landed.
local function duel(profile: any, attacker: Path, target: Path, ping: number, hz: number, plant: boolean): (boolean, boolean)
	-- `ping` is the round trip, as Player:GetNetworkPing reports it. The client
	-- sees others one way plus the interpolation buffer late; its request takes
	-- the other way, so the server rewinds the whole round trip plus the buffer.
	local view = ping/2 + Combat.ViewDelay
	local rewind = math.min(ping + Combat.ViewDelay, maxAge)
	local reach = profile.MaxTargetDistance
	for frame = 0, hz*3 do
		local t = frame/hz
		local ax, az = attacker(t)
		local tx, tz = target(t - view)
		if Rules.withinReach(tx-ax, 0, tz-az, reach, 0, Rules.StartTolerance) then
			-- The request arrives one way later. The attacker's replicated
			-- position on the server is the one its client sent.
			local arrive = t + ping/2
			local server: Path = function(s: number) return attacker(if plant then math.min(s - ping/2, t) else s - ping/2) end
			if not reachable(server, target, arrive, rewind, reach, Rules.StartTolerance) then return false, false end
			local fighter = State.new()
			assert(State.Request(fighter, profile, arrive, 1, 1) == "Started")
			local attack = assert(fighter.active)
			local claimed = State.ClaimHit(fighter, attack.hitAt)
			assert(claimed and not State.ClaimHit(fighter, attack.hitAt), "a locked swing resolves once")
			return true, reachable(server, target, attack.hitAt, rewind, reach, Rules.Leash)
		end
	end
	return false, false
end

local cases = 0
for id, profile in profiles do
	if profile.MeleeStyle == "" or profile.MaxTargets ~= 1 then continue end
	local reach = profile.MaxTargetDistance
	local _, _, windup = Rules.timing(profile, Rules.strike(profile.MeleeStyle, 1), 1)
	for _, ping in {0, .05, .1, .2} do
		for _, hz in {30, 60} do
			-- A chaser lands on a slightly slower runner while both keep running.
			local started, landed = duel(profile, line(0, 0, speed, 0), line(reach + 2, 0, speed*.8, 0), ping, hz, false)
			assert(started and landed, id.." chaser lands on a runner "..ping)
			-- Equal speeds: the gap seen on the attacker's screen is what counts.
			started, landed = duel(profile, line(0, 0, speed, 0), line(reach + 1, 0, speed, 0), ping, hz, false)
			assert(started and landed, id.." lands on an equal-speed runner it can see in reach "..ping)
			-- Fighters running past each other in opposite directions.
			started, landed = duel(profile, line(0, -10, 0, speed), line(reach - 1, 10, 0, -speed), ping, hz, false)
			assert(started and landed, id.." crossing fighters land "..ping)
			-- The attacker stops on the swing while the victim keeps walking away.
			if windup <= .4 then
				started, landed = duel(profile, line(0, 0, speed, 0), line(reach + 14, 0, speed*.5, 0), ping, hz, true)
				assert(started and landed, id.." a planted attacker lands on a walking target "..ping)
			end
			cases += 1
		end
	end
	-- A target never within reach on any recent frame cannot be started on.
	local far = reach + Rules.StartTolerance + speed*maxAge + 1
	assert(not reachable(line(0, 0, 0, 0), line(far, 0, 0, 0), 1, maxAge, reach, Rules.StartTolerance), id.." forged reach")
	-- The swing starts at t = 1 with the target at reach. A blink beyond the
	-- leash during the windup dodges it.
	local fighter = State.new()
	assert(State.Request(fighter, profile, 1, 1, 1) == "Started")
	local attack = assert(fighter.active)
	local blink: Path = function(t: number) return (if t >= 1.01 then reach + Rules.Leash + 20 else reach), 0 end
	assert(not reachable(line(0, 0, 0, 0), blink, attack.hitAt, 0, reach, Rules.Leash), id.." a blink beyond the leash dodges")
	assert(reachable(line(0, 0, 0, 0), line(reach - speed, 0, speed, 0), attack.hitAt, 0, reach, Rules.Leash) == (speed*(attack.hitAt-1) <= Rules.Leash + 1e-6),
		id.." running away dodges only when the windup outlasts the leash")
end
print("PASS Locked melee between moving fighters", cases, "profile, ping and frame-rate combinations")
