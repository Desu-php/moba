--!strict
-- Equal-speed chase with the same allowance, windup and hit tests as live M1.
local Rules = require("../src/shared/Combat/BasicAttackRules")
local State = require("../src/shared/Combat/CombatState")
local profiles = require("../src/shared/Config/CombatConfig").Profiles
local reach = profiles.OrangeNinja.MaxTargetDistance
local range = Rules.assistReach(reach)
local function score(distance: number, hero: boolean, focused: boolean): number
	return Rules.touchScore(distance, range, hero, focused)
end
assert(score(range, true, false) < score(1, false, false), "creep cannot steal a chase")
assert(score(range, true, true) < score(1, true, false), "continue attacking the same reachable hero")
assert(score(3, true, false) < score(4, true, false), "nearest hero on new touch")
assert(score(3, false, false) < score(4, false, true), "nearest creep if no hero is in range")
assert(Rules.stepAllowance(2, 0, 8, 0, reach) == 0, "strafe cancels the step")
assert(Rules.stepAllowance(2, -1, 8, 0, reach) == 0, "retreat cancels the step")
assert(Rules.stepAllowance(2, nil, 8, 0, reach) == 2, "stationary assist")
assert(Rules.stepAllowance(2, 1, 4, 0, reach) == 1.5, "lagging target on client cannot cancel the server step")
assert(Rules.stepAllowance(2, 1, 2.5, 0, reach) == 0, "do not run through the opponent")
assert(Rules.stepAllowance(2, nil, 4, 0, reach) == 0, "stationary fighter stops in range")
assert(Rules.stepAllowance(1.75, nil, 8, 0, 10) == 1.75, "long weapon keeps server lead")
assert(Rules.stepAllowance(2, 1, -1, 0, reach) == 0, "target moved behind us")
assert(Rules.stepAllowance(2, 1, 7, 3, reach) == 0, "target jumped out of reach")
assert(Rules.stepAllowance(.3, 1, 8, 0, reach) == .3, "wall-trimmed step cannot regrow")
assert(not Rules.inAssistCone(0, range + .01, 0, reach), "do not commit early")

local cases = 0
for _, profile in profiles do
	if profile.MeleeStyle == "" then continue end
	for _, hz in {30, 60, 120} do
		for _, tempo in {1, 2} do
			local fighter = State.new()
			assert(State.Request(fighter, profile, 0, 1, tempo) == "Started")
			local attack = assert(fighter.active)
			local dt = 1/hz
			local limit = profile.MaxTargetDistance
			local victim = Rules.assistReach(limit)
			local attacker, spent = 0, 0
			local budget = Rules.approachStep(victim, 0, limit, false)
			local hit = false
			for frame = 1, math.ceil(attack.endsAt * hz) do
				local now = frame * dt
				attacker += dt * (275/16)
				victim += dt * (275/16)
				if now < attack.hitAt + profile.ContactWindow then
					local amount = Rules.stepAllowance(budget-spent, 1, victim-attacker, 0, limit)
					local step = math.min(amount, budget * dt / math.max(.06, attack.hitAt))
					spent += step
					attacker += step
				end
				if State.ContactSample(fighter, now, profile.ContactWindow) and Rules.inStrikeCone(0, victim-attacker, 0, limit) then
					assert(not hit, "single strike cannot deal damage twice")
					attack.hitClaimed = true
					hit = true
				end
			end
			assert(hit and spent <= budget + 1e-5, "bounded step reaches an equally fast enemy")
			cases += 1
		end
	end
end
print("PASS Touch melee chase", cases, "timing and profile combinations")
