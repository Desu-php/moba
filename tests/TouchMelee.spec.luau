--!strict
-- Approach, plant through follow-through, then chase. Positions are 2D (x, z).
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

-- A stationary attacker doesn't need a second overlap to land on the same
-- runner. The real server suite also checks walls, identity and teleportation.
local function contact(ax: number, az: number, target: Path, attack: State.Attack, reach: number): boolean
	local tx, tz = target(attack.hitAt)
	if Rules.withinReach(tx-ax,0,tz-az,reach,0,Rules.Leash) then return true end
	local x, z = target(attack.startedAt)
	return math.sqrt((tx-x)^2 + (tz-z)^2) <= Rules.runAllowance(speed, attack.hitAt-attack.startedAt)
end

local function duel(profile: any, attacker: Path, target: Path, ping: number, hz: number): (boolean, boolean)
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
			local planted = line(ax, az, 0, 0)
			if not reachable(planted, target, arrive, rewind, reach, Rules.StartTolerance) then return false, false end
			local fighter = State.new()
			assert(State.Request(fighter, profile, arrive, 1, 1) == "Started")
			local attack = assert(fighter.active)
			local claimed = State.ClaimHit(fighter, attack.hitAt)
			assert(claimed and not State.ClaimHit(fighter, attack.hitAt), "a locked swing resolves once")
			assert(not State.Update(fighter, attack.hitAt) and fighter.mode == "Attacking", "damage must not release feet")
			assert(not State.Update(fighter, attack.endsAt-1e-5) and fighter.active == attack, "still recovering")
			assert(State.Update(fighter, attack.endsAt) and fighter.active == nil, "swing should finish before cooldown")
			return true, contact(ax, az, target, attack, reach)
		end
	end
	return false, false
end

local cases = 0
for id, profile in profiles do
	if profile.MaxTargets ~= 1 then continue end
	local reach = profile.MaxTargetDistance
	for _, ping in {0, .05, .1, .2} do
		for _, hz in {30, 60} do
			local started, landed = duel(profile, line(0, 0, speed, 0), line(reach + 2, 0, speed*.8, 0), ping, hz)
			assert(started and landed, id.." chaser lands on a runner "..ping)
			-- Equal speeds: the gap seen on the attacker's screen is what counts.
			started, landed = duel(profile, line(0, 0, speed, 0), line(reach + 1, 0, speed, 0), ping, hz)
			assert(started and landed, id.." lands on an equal-speed runner it can see in reach "..ping)
			started, landed = duel(profile, line(0, -10, 0, speed), line(reach - 1, 10, 0, -speed), ping, hz)
			assert(started and landed, id.." crossing fighters land "..ping)
			started, landed = duel(profile, line(0, 0, speed, 0), line(reach + 14, 0, speed*.5, 0), ping, hz)
			assert(started and landed, id.." a planted attacker lands on a walking target "..ping)
			cases += 1
		end
	end
	-- A target never within reach on any recent frame cannot be started on.
	local far = reach + Rules.StartTolerance + speed*maxAge + 1
	assert(not reachable(line(0, 0, 0, 0), line(far, 0, 0, 0), 1, maxAge, reach, Rules.StartTolerance), id.." forged reach")
	-- Start on the outer boundary. Ordinary running can exceed the base leash
	-- during a long windup. A large blink should still escape the attack.
	local fighter = State.new()
	assert(State.Request(fighter, profile, 1, 1, 1) == "Started")
	local attack = assert(fighter.active)
	local blink: Path = function(t: number) return (if t >= 1.01 then reach + Rules.Leash + 20 else reach), 0 end
	assert(not contact(0, 0, blink, attack, reach), id.." a blink beyond the leash dodges")
	local runner = line(Rules.startReach(reach) - speed, 0, speed, 0)
	assert(contact(0, 0, runner, attack, reach), id.." a runner escapes the animation but takes damage")
	local nextReady = fighter.nextAttackAt
	local chase: Path = function(t: number) return math.max(0, t - attack.endsAt) * speed, 0 end
	assert(not reachable(chase, runner, nextReady, Combat.ViewDelay, reach, Rules.StartTolerance),
		id.." equal speeds after a full stop do not entitle the chaser to a second attack")
end
print("PASS Planted melee vs runners", cases, "profile, ping and frame-rate combinations")
