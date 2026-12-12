--!strict
-- Visual selection follows the accepted swing even across long pauses.
local Hero = require("../src/shared/Combat/HeroPoses")
local Sword = require("../src/shared/Combat/SasukeAttackPoses")
local State = require("../src/shared/Combat/CombatState")
local Profiles = require("../src/shared/Config/CombatConfig").Profiles

local function difference(first: Hero.Pose, other: Hero.Pose): number
	local total = 0
	for key, angles in first do
		for index, v in angles do
			total += math.abs(v - (other[key][index] or 0))
		end
	end
	return total
end

local function sample(id: string, serial: number, phase: number, hit: number): Hero.Pose
	if id == "Sasuke" then return Sword.sample("Attack",phase,1+(serial-1)%4,hit) end
	local pose, kick = Hero.melee(id,serial,phase,hit)
	assert(pose)
	local index = (serial-1)%4+1
	assert(kick == ((id=="OrangeNinja" and index==4) or (id=="Kakashi" and index==3)))
	return pose
end

local frames = 0
for _, id in {"OrangeNinja", "Kakashi", "Nagato", "Sasuke"} do
	for _, speed in {1, 1.65, 2.5} do
		for _, pause in {0, 1} do
			local state = State.new()
			local contacts: {Hero.Pose} = {}
			for serial = 1, 8 do
				local now = state.nextAttackAt + pause
				assert(State.Request(state, Profiles[id], now, serial*3, speed) == "Started")
				local swing = assert(state.active)
				assert(swing.id == serial)
				if pause > 0 then assert(swing.step == 1) end
				local hit = (swing.hitAt - now) / (swing.endsAt - now)
				local impact = sample(id,serial,hit,hit)
				if serial <= 4 then
					for _, prior in contacts do assert(difference(prior,impact) > .2, id.." repeated strike") end
					table.insert(contacts,impact)
				else
					assert(difference(contacts[serial-4],impact) < .0001)
				end
				assert(difference(sample(id,serial,0,hit),sample(id,serial,1,hit)) < .0001)
				local previous = sample(id,serial,0,hit)
				for i=1,100 do
					local pose = sample(id,serial,i/100,hit)
					for joint, values in pose do
						for component, value in values do
							assert(value==value and math.abs(value)<math.pi, id.." invalid "..joint)
							assert(math.abs(value-(previous[joint][component] or 0)) < .45, id.." discontinuity "..joint)
						end
					end
					previous = pose
					frames += 1
				end
			end
		end
	end
end
assert(Hero.melee("Madara",1,.36,.36)==nil and Hero.melee("Obito",1,.36,.36)==nil)
print("PASS individual melee cycles, pauses, timing, recovery and "..frames.." pose samples")
