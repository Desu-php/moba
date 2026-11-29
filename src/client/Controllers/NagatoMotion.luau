--!strict
local CreatureView=require(script.Parent.NagatoCreatureView)
local Definitions=require(game.ReplicatedStorage.Shared.Abilities.NagatoDefinitions)
local Motion={}
local function smooth(a:number,b:number,t:number):number
	local u=math.clamp((t-a)/(b-a),0,1)
	return u*u*(3-2*u)
end
function Motion.summon(now:number,start:number,base:{[string]:{number}})
	local age=math.max(0,now-start)
	local blend=0
	local function joint(name:string,x:number,y:number,z:number)
		local old=base[name] or {0,0,0}
		base[name]={old[1]+(x-old[1])*blend,old[2]+(y-old[2])*blend,old[3]+(z-old[3])*blend}
	end
	local plant=smooth(.26,Definitions.SummonContact-.14,age)
	local rise=1-smooth(Definitions.SummonContact+.12,Definitions.SummonRecovery,age)
	blend=smooth(0,.15,age)*rise
	-- Join hands in front of the chest, drop to the left knee and open the right palm.
	local function arm(name:string,seal:Vector3,contact:Vector3)
		local angles=seal:Lerp(contact,plant)
		joint(name,angles.X,angles.Y,angles.Z)
	end
	local hipTilt=.54*plant
	joint("Waist",-.08-1.21*plant-hipTilt,-.14*plant,-.06*plant)
	joint("Neck",-.12+.72*plant,0,.06*plant)
	arm("RightShoulder",Vector3.new(.64,.63,-.70),Vector3.new(1.58,1.01,-.56))
	arm("LeftShoulder",Vector3.new(.64,-.63,.70),Vector3.new(.44,-.55,.30))
	arm("RightElbow",Vector3.new(1.45,.53,0),Vector3.new(.71,-.03,0))
	arm("LeftElbow",Vector3.new(1.45,-.53,0),Vector3.new(1.60,-.35,0))
	arm("RightWrist",Vector3.new(.98,0,0),Vector3.new(.47,-.20,.94))
	arm("LeftWrist",Vector3.new(.98,0,0),Vector3.new(-.18,.14,0))
	joint("RightHip",2.17*plant-hipTilt,0,.55*plant)
	joint("RightKnee",-2.03*plant,0,0)
	joint("RightAnkle",-.06*plant,0,0)
	joint("LeftHip",.87*plant-hipTilt,0,-.14*plant)
	joint("LeftKnee",-2.36*plant,0,0)
	joint("LeftAnkle",-1.06*plant,0,0)
	base.Root={hipTilt*rise,0,0,-1.28*(plant*rise)^1.35}
end
function Motion.pose(model:Model,now:number,base:{[string]:{number}})
	local id=model:GetAttribute("NagatoGesture")
	local untilAt=(model:GetAttribute("NagatoGestureUntil") or 0) :: number
	if typeof(id)~="string" or now>=untilAt then return end
	local start=(model:GetAttribute("NagatoGestureAt") or untilAt-.65) :: number
	local age=math.max(0,now-start)
	local blend=math.min(1,age*15,(untilAt-now)*6)
	local release=math.clamp((age-.15)/.23,0,1)
	release=release*release*(3-2*release)
	local function joint(name:string,x:number,y:number,z:number)
		local old=base[name] or {0,0,0}
		base[name]={old[1]+(x-old[1])*blend,old[2]+(y-old[2])*blend,old[3]+(z-old[3])*blend}
	end
	if id=="RainTiger" then
		joint("LeftShoulder",1.04,.17,-.29);joint("RightShoulder",1.04,-.17,.29)
		joint("LeftElbow",1.35,.58,.17);joint("RightElbow",1.35,-.58,-.17);joint("Neck",-.16,0,0)
	elseif id=="GreatShinra" then
		joint("LeftShoulder",.32,.1,-1.44);joint("RightShoulder",.32,-.1,1.44);joint("Neck",-.25,0,0)
	elseif id=="ShinraTensei" or id=="BanshoTenin" then
		local pull=if id=="BanshoTenin" then release else 1-release
		joint("RightShoulder",1.60-.38*pull,-.09,.12);joint("RightElbow",.07+.96*pull,0,0);joint("Waist",.07,-.16,0)
	elseif id=="StrongShinra" then
		joint("LeftShoulder",.65,.1,-1.35);joint("RightShoulder",.65,-.1,1.35);joint("Neck",-.16,0,0)
	elseif id=="NagatoChibaku" or id=="KingOfHell" or id=="RinneRebirth" then
		joint("LeftShoulder",1.1,.15,-.38);joint("RightShoulder",1.1,-.15,.38)
		joint("LeftElbow",1.25,.6,.25);joint("RightElbow",1.25,-.6,-.25);joint("Neck",.23,0,0)
	elseif id=="ShuraCannon" then
		joint("RightShoulder",1.59-.33*math.sin(release*math.pi),-.11,.09);joint("RightElbow",.03,0,0);joint("LeftShoulder",.77,.29,-.43);joint("Waist",.08,-.30,0)
	elseif id=="KyuinShield" or id=="KyuinDrain" then
		joint("RightShoulder",1.37,-.15,.34);joint("LeftShoulder",1.33,.15,-.34);joint("Waist",.12,0,0)
	elseif Definitions.isCreatureSummon(id) then
		return
	elseif id=="ReceiverThrow" then
		joint("RightShoulder",1.61,-.34,.36);joint("Waist",.08,-.40,0)
	else
		joint("RightShoulder",1.55,-.12,.2);joint("RightElbow",.16,0,0);joint("Waist",.06,-.22,0)
	end
end
Motion.start=CreatureView.start
return Motion
