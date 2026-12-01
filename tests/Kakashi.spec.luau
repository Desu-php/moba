--!strict
local D=require("../src/shared/Abilities/KakashiDefinitions")
local Heroes=require("../src/shared/Config/HeroConfig")
local Config=require("../src/shared/Config/AbilityConfig")
local Kit=require("../src/shared/Abilities/SimpleAbilityKit")
local Learn=require("../src/shared/Abilities/SkillLearning")
local Casts=require("../src/shared/Combat/KakashiCastPoses")
for _,id in {"KakashiKamui","KakashiRescue","KakashiShelter"} do
	assert(D.gate(id,true,true,false,false,true)~=nil and D.gate(id,true,true,false,false,false)==nil)
end
assert(D.gate("KakashiRaikiri",true,true,false,false,true)==nil)
for _,spell in D.Slots do
	if spell.id=="KakashiRaikiri" then continue end -- Shared Sasuke Chidori choreography.
	assert(Casts.duration[spell.id] and Casts.duration[spell.id]>0,spell.id)
	for _,phase in {0,.15,.45,.8,1} do
		local pose=Casts.sample(spell.id,phase,{},.2,.3)
		assert(pose.RightShoulder and pose.LeftShoulder and pose.Waist,spell.id)
		for _,angles in pose do for _,v in angles do assert(v==v and math.abs(v)<5) end end
	end
end
assert(Casts.duration.KakashiKamui==1.5 and Casts.duration.KakashiRescue==2 and Casts.duration.KakashiShelter==2)
local Raiden=require("../src/shared/Abilities/KakashiRaiden")
assert(Raiden.travel(.49)==0 and Raiden.travel(3)==49)
assert(Raiden.separation(0)==151/16 and Raiden.separation(49)>39 and Raiden.separation(49)<40)
assert(Raiden.forward(49)>84 and Raiden.forward(49)<85 and Casts.duration.KakashiRaiden==Raiden.duration)
assert(D.packRange(1)==500 and D.packRange(2)==600 and D.packRange(3)==700)
local seen:{[string]:boolean}={}
assert(#D.Groups==6 and #D.Ids==17 and #Kit.slots("Kakashi")==0)
assert(D.directAction(2,false,1)=="KakashiDive" and D.directAction(2,true,1)=="KakashiEmerge")
for _,i in {1,6} do assert(not D.directAction(i,false,1)) end
assert(D.directAction(3,false,1)=="KakashiNinken" and D.directAction(4,false,1)=="KakashiPakkun")
for rank=1,4 do
 local eye=if rank<3 then "KakashiSharingan" else "KakashiMangekyo"
 assert(D.directAction(5,false,rank)==eye and not D.gate(eye,false,false,false,false))
 assert(D.cost(D.Spells[eye],rank,false)==20 and D.cost(D.Spells[eye],rank,true)==0)
end
assert(Kit.learning("Kakashi","Two")=="KakashiEarthDive")
for i,g in D.Groups do
	local line=assert(Kit.learning("Kakashi",D.GroupKeys[i]))
	for _,id in g.ids do
		local s=D.Spells[id]
		assert(s.line==(if id=="KakashiEarthWall" then "KakashiEarthDive" else line) and not seen[id] and table.find(Heroes.Heroes.Kakashi.Abilities,id))
		assert(Kit.allowed("Kakashi",id) and not Kit.allowed("Sasuke",id) and Config.Abilities[id])
		seen[id]=true
	end
	local p:Learn.Profile={Level=1,SkillPoints=10,Learned={}}
	for _,lv in D.Levels[line] do
		p.Level=lv-1;assert(Learn.reason(p,line,"Kakashi")=="Level")
		p.Level=lv;assert(Learn.learn(p,line,"Kakashi"))
	end
	assert(Learn.reason(p,line,"Kakashi")=="MaxRank")
end
assert(Kit.learning("Kakashi","Five")=="KakashiEye" and Kit.learning("Kakashi","Six")=="KakashiEye")
assert(D.gate("KakashiKamui",true,false,false,false) and not D.gate("KakashiKamui",true,true,false,false))
assert(D.gate("KakashiWolf",true,true,false,false) and not D.gate("KakashiWolf",false,false,true,false))
assert(D.gate("KakashiGenjutsu",false,false,false,false) and D.gate("KakashiRaikiri",true,true,true,false))
assert(not D.gate("KakashiEmerge",false,false,false,true) and D.gate("KakashiGenjutsu",true,false,false,true))
assert(D.cost(D.Spells.KakashiSharingan,1,true)==0 and D.cost(D.Spells.KakashiSharingan,1,false)==20)
assert(D.cost(D.Spells.KakashiDive,5,false)==80 and D.cost(D.Spells.KakashiNinken,3,false)==90)
assert(D.Spells.KakashiWolf.target=="Enemy" and D.Spells.KakashiWolf.range==1800 and D.Spells.KakashiKamui.radius==240)
assert(D.Spells.KakashiRaikiri.target=="Self" and D.Spells.KakashiRescue.target=="Ally")
for _,id in {"CompleteSusanoo","KakashiPhase","KakashiShuriken","Sharingan","Rasengan"} do assert(not Kit.allowed("Kakashi",id)) end
print("PASS Kakashi four single-eye skill lines, seventeen commands, costs, prerequisites and learning")
