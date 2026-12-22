--!strict
-- Check the actual compact Blender keys and the shared cast sampler at 120 Hz.
local Poses = require("../src/shared/Combat/HeroPoses")
local Casts = require("../src/shared/Combat/SasukeCastPoses")
local Data = require("../src/shared/Combat/KatonClips")
local Fire = require("../src/shared/Abilities/SasukeFireRules")
local Madara = require("../src/shared/Abilities/MadaraKaton")
local Itachi = require("../src/shared/Abilities/ItachiDefinitions")
local Sasuke = require("../src/shared/Abilities/SasukePresentation")

local lengths:{[string]:number} = {
	SasukeFireball=Fire.Duration, ItachiBlackFire=Itachi.castDuration("ItachiBlackFire"),
	ItachiJump=Itachi.castDuration("ItachiJump"), PhoenixFlowers=Fire.Duration,
	KirinPrepare=Fire.KirinPreparation, KirinBoost=Sasuke.Casts.KirinBoost,
	DragonFlames=Madara.VolleyTicks*Madara.Tick, GreatFireLine=Madara.ChannelTicks*Madara.Tick,
	GreatFireFront=Madara.ChannelTicks*Madara.Tick, AshConceal=1.05, CastRanbu=3, CastFireWard=.24,
}
local frames=0
for name, length in lengths do
	local keys=assert(Data.clips[name],name)
	assert(#keys%2==0 and keys[1]==0 and keys[#keys-1]==math.round(length*100),name)
	for i=1,#keys,2 do
		assert(i==1 or keys[i]>keys[i-2],name)
		assert(#Data.poses[keys[i+1]]==#Data.joints*3,name)
	end
	for tick=0,math.ceil(length*120) do
		local now=tick/120
		local base=Poses.sample("Run",now,0)
		local hip,knee=base.LeftHip,base.RightKnee
		local pose=Casts.sample(name,now/length,base)
		assert(pose.LeftHip==hip and pose.RightKnee==knee,name.." overwrote the common stride")
		for _,joint in Data.joints do
			for _,v in pose[joint] do assert(math.abs(v)<math.pi,name.." invalid rotation") end
		end
		frames+=1
	end
end
local aliases:{[string]:string}={ItachiFire="SasukeFireball",CastFire="SasukeFireball",ItachiPhoenix="PhoenixFlowers"}
for alias,common in aliases do
	for frame=0,120 do
		local a,b=Casts.sample(alias,frame/120,{}),Casts.sample(common,frame/120,{})
		for _,joint in Data.joints do
			for i,v in a[joint] do assert(v==b[joint][i],alias.." diverged at "..joint) end
		end
	end
end
local function lean(id:string,t:number):number
	return Casts.sample(id,t/lengths[id],{}).Waist[1]
end
local volleys:{[string]:number}={PhoenixFlowers=Fire.PhoenixCount,DragonFlames=Madara.VolleyTicks/5}
for name,count in volleys do
	local interval=if name=="PhoenixFlowers" then Fire.PhoenixInterval else Madara.Tick*5
	for i=1,count do
		assert(lean(name,i*interval)<lean(name,(i-.5)*interval),name.." missed shot "..i)
	end
end
for _,t in Fire.KirinShots do
	local sky=Casts.sample("KirinPrepare",t/Fire.KirinPreparation,{})
	assert(sky.Neck[1]+sky.Waist[1]>math.rad(50),"head not tilted up")
	assert(lean("KirinPrepare",t)>lean("KirinPrepare",t-.12),"missing sky recoil")
end
assert(Casts.resumeKirin(102,104.5,99)==100)
assert(not Casts.resumeKirin(102,0,99) and not Casts.resumeKirin(102,104.5,101))
assert(not Casts.resumeKirin(104.5,104.5,99))
assert(lean("ItachiBlackFire",3)<lean("SasukeFireball",3))
assert(lean("GreatFireFront",1)<lean("GreatFireLine",1))
assert(lean("ItachiJump",.23)<lean("ItachiJump",.16))
assert(lean("CastFireWard",.13)<math.rad(-35))
print("PASS shared Katon motion, release clocks and preserved stride across "..frames.." samples")
