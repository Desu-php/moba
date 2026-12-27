--!strict
-- Run with Luau CLI. The same selectors and poses drive the client.
local Casts = require("../src/shared/Combat/MadaraCastPoses")
local Poses = require("../src/shared/Combat/HeroPoses")
local Spells = require("../src/shared/Abilities/MadaraDefinitions")

local at = 100
local seen = 0
for _, id in Spells.Ids do
	local spell = Spells.Spells[id]
	local busy = if spell.line == "MadaraFire" and id ~= "AshConceal" then at+spell.duration else 0
	local key, started, duration = Casts.resolve(id, at+.1, at, busy, 0, at+1, at-.05, true)
	if id == "KyuinCancel" or Spells.Spells[id].line == "MadaraFan" then
		assert(key == nil, id.." should not leave a held pose without its guard")
	else
		assert(key and started == at and duration > 0, id)
		local pose = Casts.apply(key, .5, Poses.sample(key, at, .5))
		for joint, angle in pose do
			for _, v in angle do assert(math.abs(v)<math.pi, id.." invalid "..joint) end
		end
	end
	assert(Casts.resolve(id, at+.2, at, busy, 0, at+1, at+.15, true) == nil, id.." masked a newer attack")
	assert(Casts.resolve(id, at+10, at, busy, 0, at+1, at-.05, false) == nil, id.." did not expire")
	seen += 1
end

-- A cast accepted mid-swing owns the upper body. Match the common seals and
-- fire/summoning gestures and preserve the run's legs in all of them.
local function check(id: string, expected: string, channel: number)
	local key, _, duration = Casts.resolve(id, at+channel-.01, at, at+channel, 0, 0, at-.01, true)
	assert(key and key==expected and math.abs(duration-channel)<1e-6, id)
	local moving = Poses.sample("Run", .12, 0)
	local pose = Casts.apply(key, .5, Poses.sample(key,.12,.5))
	Poses.useStride(pose, .12)
	assert(pose.RightHip[1]==moving.RightHip[1] and pose.LeftKnee[1]==moving.LeftKnee[1])
	if Spells.Spells[id].line=="MadaraFire" then
		assert(pose.RightShoulder[1]>0 and pose.LeftShoulder[1]>0)
	end
end
check("WoodClones","WoodClones",2)
check("FlowerForest","FlowerForest",7)
for _, id in {"GreatFireLine","GreatFireFront","DragonFlames"} do
	check(id,id,Spells.Spells[id].duration)
	assert(Casts.resolve(id,at+.2,at,0,0,0,0,false)==nil,"cancelled channel left a fire pose")
end
assert(Casts.resolve("AshConceal",at+.8,at,0,0,0,0,false)=="AshConceal")
assert(Casts.resolve("AshConceal",at+1.1,at,0,0,0,0,false)==nil,"ash cloud held caster")
check("PerfectSusanoo","PerfectSusanoo",3)
check("TengaiShinsei","TengaiShinsei",3.4)
assert(Casts.resolve(nil,at+.2,at,at+4,0,0,0,false)==nil, "Cancelled Katon continued")
assert(Casts.resolve("MadaraEye",at+.25,at,0,at+3,0,at-.1,true)=="MadaraEye")
assert(Casts.resolve("MadaraEye",at+2,at,0,at+3,0,at+.1,false)=="GunbaiGuard")
assert(Casts.resolve("KyuinDrain",at+.25,at,0,0,at+1,0,false)=="NagatoGesture")
for _, id in {"GunbaiGuard","UchihaReturn"} do
	assert(Casts.resolve(id,at+.01,at,0,at+3,0,at,true)=="GunbaiGuard")
	assert(Casts.resolve(id,at+3,at,0,at+3,0,0,false)==nil)
end
print("PASS Madara cast priority, shared channels, cancellation and guard for "..seen.." abilities")
