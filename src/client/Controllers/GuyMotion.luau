--!strict
-- Times are seconds on the server cast clock. Root translations are visual only.
local Motion = {}
local barrage=(if game then require(game.ReplicatedStorage.Shared.Abilities.GuyDefinitions) else require("../../shared/Abilities/GuyDefinitions")).Barrage
type Pose = {[string]: {number}}
local sin, pi = math.sin, math.pi
local function r(x:number,y:number?,z:number?):{number}
	return {math.rad(x), math.rad(y or 0), math.rad(z or 0)}
end
local function ease(t:number,a:number,b:number):number
	local f = math.clamp((t-a)/(b-a),0,1)
	return f*f*(3-2*f)
end
local function pulse(t:number,a:number,b:number,c:number):number
	return ease(t,a,b)-ease(t,b,c)
end

-- Both participants sample one arc. The server sends the actual contact time after the dash.
type Pair = {caster:Model,target:Model,id:string,start:number,finish:number,floor:number,axes:{Vector3},orbit:number?}
local pairsByModel:{[Model]:Pair} = {}
function Motion.link(caster:Model,target:Model,id:string,start:number,finish:number,floor:number,heading:Vector3?)
	local axes:{Vector3}={}
	if id=="GuyUra" then
		local delta=(heading or (target:GetPivot().Position-caster:GetPivot().Position))*Vector3.new(1,0,1)
		axes[1]=if delta.Magnitude>.01 then delta.Unit else Vector3.new(0,0,-1)
		-- One deterministic angle per blink on every observing client, within WC3's +/-45 degrees.
		local rng=Random.new(math.floor(start*1000)%2147483647)
		for i=2,3 do
			axes[i]=CFrame.Angles(0,pi+rng:NextNumber(-pi/4,pi/4),0):VectorToWorldSpace(axes[i-1])
		end
	end
	local pair:Pair = {caster=caster,target=target,id=id,start=start,finish=finish,floor=floor,axes=axes}
	pairsByModel[caster], pairsByModel[target] = pair,pair
	task.delay(math.max(0,finish-workspace:GetServerTimeNow())+.1,function()
		for _,actor in {caster,target} do
			if pairsByModel[actor]==pair then pairsByModel[actor]=nil end
		end
	end)
end
local function active(model:Model,now:number):Pair?
	local pair=pairsByModel[model]
	if not pair or now<pair.start or now>=pair.finish or pairsByModel[pair.caster]~=pair
		or pairsByModel[pair.target]~=pair then return nil end
	local m,v=pair.caster,pair.target
	if not m.Parent or not v.Parent or m:GetAttribute("GuyCast")~=pair.id
		or m:GetAttribute("CombatState")=="Stunned" or m:GetAttribute("SoulHeld")
		or (v:GetPivot().Position-m:GetPivot().Position).Magnitude>10 then return nil end
	return pair
end
-- Trig_Ura_Renge_Move ticks every .03s and resets the animation after 25 ticks.
-- Map this clock onto the existing server lock, including the finishing descent.
local Ura = {duration=2.2, cycle=.75, shout=1.65}
Motion.ura=Ura
local punchTimes={0,.156,.303,.444,.594,.737,.873,.999}
local flipTimes={0,.222,.395,.531,.645}
function Ura.keys(t:number):(number,number,number)
	if t>=1.7 then
		local time=math.min(.2,t-1.7)*1.5+math.max(0,t-1.9)
		for i=2,#flipTimes do
			if time<=flipTimes[i] then
				return i+1,i+2,(time-flipTimes[i-1])/(flipTimes[i]-flipTimes[i-1])
			end
		end
		return 7,7,0
	end
	local time=t%Ura.cycle*1.2
	for i=2,#punchTimes do
		if time<=punchTimes[i] then
			return 1+i%2,2-i%2,(time-punchTimes[i-1])/(punchTimes[i]-punchTimes[i-1])
		end
	end
	return 2,2,0
end
-- Chest flashes follow the MDX contacts instead of firing an unrelated particle loop.
local contacts:{number}={}
for cycle=0,2 do
	for _,key in punchTimes do
		local t=cycle*Ura.cycle+key/1.2
		if key/1.2<Ura.cycle and t>=.12 and t<Ura.shout then table.insert(contacts,t) end
	end
end
Ura.contacts=table.freeze(contacts)

function Ura.height(t:number,attacker:boolean):number
	-- WC3 drops the victim by 35 per tick, then Guy by 30 starting .05s later.
	local fall=if attacker then 1.7 else 1.65
	local speed=if attacker then 30 else 35
	local descent=math.clamp((t-fall)/(.03*280/speed),0,1)
	local lift=7.2*ease(t,0,.19)*(1-descent*descent)
	if attacker then lift+=1.16*pulse(t,1.7,1.87,2.11) end
	return lift
end

function Ura.stage(t:number):(number,number,number)
	local phase=math.min(2,math.floor(t/Ura.cycle))
	local tick=t-phase*Ura.cycle
	-- Five ticks of anticipation after each blink. Then push by 20 per tick.
	local push=math.clamp((tick-.12)/.6,0,1)
	local gap=2.55+(if phase==0 then 0 else 1.35*(1-ease(tick,.06,.15)))
	gap-=.58*pulse(t,1.88,2.105,2.21)
	return phase,push,gap
end

local function path(pair:Pair,t:number):(Vector3,Vector3,number)
	local phase,push,gap=Ura.stage(t)
	local dir=pair.axes[phase+1]
	local drift=dir*push
	for i=1,phase do drift+=pair.axes[i] end
	local offset=drift*4.3*(1-ease(t,1.55,2.07))
	return offset,dir,gap
end

local cache:{[string]:{CFrame}}={}
local function frames():{[string]:{CFrame}}
	if not cache.Root then
		local source:{[string]:{{number}}}=require(script.Parent.GuyUraClip) :: any
		for name,keys in source do
			local list:{CFrame}={}
			for _,q in keys do table.insert(list,CFrame.new(0,0,0,q[1],q[2],q[3],q[4])) end
			cache[name]=list
		end
	end
	return cache
end
local function uraPose(p:Pose,pair:Pair,t:number)
	local offset,dir,gap=path(pair,t)
	local root=pair.caster:GetPivot()
	local delta=pair.target:GetPivot().Position-root.Position
	local shift=Vector3.new(delta.X,0,delta.Z)+offset-dir*gap
	local envelope=ease(t,0,.12)*(1-ease(t,2.10,2.2))
	local displacement=root:VectorToObjectSpace(shift)*envelope
	local turn=root.Rotation:ToObjectSpace(CFrame.lookAt(Vector3.zero,dir))
	local a,b,mix=Ura.keys(t)
	for joint,keys in frames() do
		local rotation=keys[a]:Lerp(keys[b],mix)
		if t>1.61 and t<1.7 then rotation=rotation:Lerp(keys[3],ease(t,1.61,1.7)) end
		if joint=="Root" then rotation=CFrame.identity:Lerp(turn,envelope)*rotation end
		local x,y,z=rotation:ToEulerAnglesXYZ()
		p[joint]={x,y,z}
	end
	p.Root[4]=Ura.height(t,true)+.32*pulse(t,1.98,2.11,2.16)-.55*ease(t,2.12,2.2)
	p.Root[5]=displacement.X
	p.Root[6]=displacement.Z
end

function Ura.center(model:Model,now:number):(Vector3?,number)
	local pair=active(model,now)
	if not pair or pair.id~="GuyUra" then return nil,0 end
	local t=Ura.duration*(now-pair.start)/(pair.finish-pair.start)
	local offset=path(pair,t)
	local height=Ura.height(t,false)
	local pos=pair.target:GetPivot().Position
	return Vector3.new(pos.X,pair.floor+height,pos.Z)+offset,t
end
function Ura.camera(model:Model,now:number,yaw:number):(Vector3?,number,number)
	local pair=active(model,now)
	if not pair or pair.id~="GuyUra" then return nil,0,0 end
	if not pair.orbit then
		-- Choose the less obstructed side once. Keep manual mouse yaw independent of this offset.
		local best=-math.huge
		for _,angle in {0,math.rad(52),math.rad(-52)} do
			local look=CFrame.Angles(0,yaw+angle,0).LookVector
			local score=-.1*math.abs(angle)
			for _,axis in pair.axes do score+=1-math.abs(look:Dot(axis)) end
			if score>best then best=score;pair.orbit=angle end
		end
	end
	local t=Ura.duration*(now-pair.start)/(pair.finish-pair.start)
	local offset=path(pair,t)
	local weight=ease(t,0,.23)*(1-ease(t,1.84,2.2))
	local base=pair.target:GetPivot().Position
	-- Follow the pair, never the rapidly changing heading of the attacker.
	return Vector3.new(base.X,pair.floor+Ura.height(t,false)*.84+1,base.Z)+offset*.67,weight,(pair.orbit or 0)*ease(t,0,.44)*(1-ease(t,1.82,2.2))
end


function Motion.arc(id:string,u:number):number
	if id=="GuyAsa" then return 3.7*(ease(u,0,.16)-ease(u,.83,1)) end
	if id=="GuyUra" then return Ura.height(u*Ura.duration,true) end
	local top=6.1
	return top*(ease(u,0,.32)-ease(u,.73,1))
end
function Motion.victim(model:Model,now:number):CFrame?
	local pair=active(model,now)
	if not pair or pair.target~=model then return nil end
	local u=(now-pair.start)/(pair.finish-pair.start)
	if pair.id=="GuyUra" then
		local t=u*Ura.duration
		local offset,dir=path(pair,t)
		local root=model:GetPivot()
		local rise=math.max(0,Ura.height(t,false)-math.max(0,root.Position.Y-pair.floor))
		local _,_,mix=Ura.keys(t)
		local hit=math.abs(2*mix-1)*(1-ease(t,1.61,1.7))
		local recoil=dir*(.22*hit)
		local yaw=root:VectorToObjectSpace(dir)
		local lean=.17+.24*hit+.92*ease(t,1.66,1.93)
		local weight=ease(t,0,.16)*(1-ease(t,2.02,2.2))
		local delta=root:VectorToObjectSpace(offset+recoil*weight+Vector3.yAxis*rise)
		return CFrame.new(delta)*CFrame.Angles(yaw.Z*lean*weight,0,-yaw.X*lean*weight)
	end
	local lift=Motion.arc(pair.id,u)
	-- Subtract the real launch impulse. Never move the root part, camera or hurtbox.
	local dy=math.max(0,lift-math.max(0,model:GetPivot().Position.Y-pair.floor))
	local roll=if pair.id=="GuyOmote" then 3.12*ease(u,.36,.79)+3.16*ease(u,.89,1) else 0
	local recoil=if pair.id=="GuyOmote" then 0 else .19*sin(pi*u*(if pair.id=="GuyAsa" then barrage.hits else 10))
	return CFrame.new(0,dy,0)*CFrame.Angles(.32*ease(u,0,.22)+roll,0,recoil)
end

local function guard(p:Pose,now:number)
	p.Waist=r(-8+2*sin(now*3),-24); p.Neck=r(6,24)
	p.RightShoulder=r(45,-9,22); p.RightElbow=r(69)
	p.LeftShoulder=r(60,8,-16); p.LeftElbow=r(38)
	p.LeftHip=r(19,5,-9); p.LeftKnee=r(-22); p.RightHip=r(-6,-12,9)
end
local function fists(p:Pose,phase:number)
	p.Waist=r(-18,32*phase,-6*phase); p.Neck=r(14,-26*phase)
	for _,s in {-1,1} do
		local side=if s==1 then "Right" else "Left"
		local reach=(1+s*phase)*.5
		p[side.."Shoulder"]=r(-19+129*reach,s*9,s*(27-39*reach))
		p[side.."Elbow"]=r(119-114*reach)
		p[side.."Wrist"]=r(-8,0,-s*18)
	end
end
local function stance(p:Pose,bend:number)
	p.RightHip=r(7+31*bend,-16,17); p.RightKnee=r(-17-56*bend)
	p.LeftHip=r(22+50*bend,10,-15); p.LeftKnee=r(-31-58*bend)
	p.RightAnkle=r(12+20*bend); p.LeftAnkle=r(9+9*bend)
end
local function omote(p:Pose,u:number)
	local launch=pulse(u,0,.11,.32)
	local fall=ease(u,.7,.92)
	local hold=ease(u,.18,.39)
	p.Root={math.rad(-166*ease(u,.42,.78)-194*ease(u,.83,1)),math.rad(360*ease(u,.48,.97)),
		0,Motion.arc("GuyOmote",u),0,-hold*(1-ease(u,.85,1))*1.65}
	fists(p,0)
	p.RightHip=r(52+94*launch-41*fall,0,8); p.RightKnee=r(-66+62*launch)
	p.LeftHip=r(32+37*hold,0,-12); p.LeftKnee=r(-85+49*fall)
	p.Waist=r(-17-15*hold); p.Neck=r(18)
	for _,s in {-1,1} do
		local limb=if s==1 then "Right" else "Left"
		p[limb.."Shoulder"]=r(27+hold*51,s*13,s*(50-68*hold))
		p[limb.."Elbow"]=r(36+hold*41)
	end
end

function Motion.pose(model:Model,now:number,p:Pose,key:string):boolean
	local start=(model:GetAttribute("GuyCastAt") or 0) :: number
	local finish=(model:GetAttribute("GuyBusyUntil") or 0) :: number
	if now<start or now>=finish or model:GetAttribute("CombatState")=="Stunned" or model:GetAttribute("SoulHeld") then
		if key=="Idle" then guard(p,now) end
		return false
	end
	local id=model:GetAttribute("GuyCast")
	if typeof(id)~="string" then return false end
	local t=now-start
	local pair=active(model,now)
	table.clear(p)
	guard(p,now)
	if id=="GuySenpu" then
		-- Chamber, turn with a tucked leg, extend at .42, then absorb the landing.
		local turn=ease(t,.035,.49)
		local kick=pulse(t,.21,.39,.61)
		local land=pulse(t,.42,.59,.92)
		p.Root={0,math.rad(360*turn),math.rad(-29*kick),-.58*land}
		p.Waist=r(-16-24*land,32-59*turn,-13*kick); p.Neck=r(12,19)
		p.RightShoulder=r(-32-24*kick,0,69); p.LeftShoulder=r(41,0,-73)
		p.RightElbow=r(32); p.LeftElbow=r(47)
		p.RightHip=r(55+57*kick,9,21); p.RightKnee=r(-101+98*kick); p.RightAnkle=r(-23)
		p.LeftHip=r(14+52*land); p.LeftKnee=r(-82+57*ease(t,.25,.44)-49*land)
	elseif id=="GuyJump" then
		local drive=pulse(t,0,.1,.31)
		p.Root=r(-27*drive,18*drive,-9*drive); p.Waist=r(-20); p.Neck=r(32)
		p.RightHip=r(101*drive); p.RightKnee=r(-108*drive)
		p.LeftHip=r(-48*drive); p.LeftKnee=r(-25)
		p.LeftShoulder=r(114*drive,0,-12); p.RightShoulder=r(-65*drive,0,24)
	elseif id=="GuyGate" or id=="GuySix" then
		local gate=(model:GetAttribute("GuyGate") or 6) :: number
		local brace=ease(t,0,.17)
		local release=ease(t,.18,.275)
		local surge=pulse(t,.19,.29,.53)
		local load=brace-release
		stance(p,load)
		p.Root={0,0,0,-.68*load+.1*surge}
		p.Waist=r(-11-34*load+28*surge,if gate==8 then -20*load else 0)
		p.Neck=r(12+17*load-41*surge)
		for _,s in {-1,1} do
			local limb=if s==1 then "Right" else "Left"
			local heart=if gate==8 and s==1 then 1 else 0
			p[limb.."Shoulder"]=r(51+load*(21-30*heart)-88*release,s*22,s*(19-47*load+26*release+25*surge))
			p[limb.."Elbow"]=r(63+47*load-39*release)
		end
	elseif id=="GuyNingame" then
		local drop=ease(t,.22,.44)-ease(t,.53,.68)
		local raise=pulse(t,0,.21,.41)
		p.Root={0,0,0,-1.04*drop}
		p.Waist=r(-9-57*drop,-32*raise+17*drop); p.Neck=r(24*drop)
		p.RightHip=r(92*drop,0,26); p.RightKnee=r(-88*drop)
		p.LeftHip=r(-38*drop); p.LeftKnee=r(-108*drop)
		p.RightShoulder=r(54+101*raise-2*drop,0,12); p.RightElbow=r(83-79*drop)
		p.RightWrist=r(-65*drop); p.LeftShoulder=r(55-115*drop,0,-47)
	elseif id=="GuyOmote" or id=="GuyUra" then
		if pair and pair.caster==model then
			local u=(now-pair.start)/(pair.finish-pair.start)
			if id=="GuyUra" then uraPose(p,pair,u*Ura.duration) else omote(p,u) end
		else
			local land=1-ease(finish-now,.19,.39)
			stance(p,.52+land*.35)
			p.Root={0,0,0,-.4-.32*land}
			p.Waist=r(-44,24); p.Neck=r(30); p.RightShoulder=r(-36,0,26)
		end
	elseif id=="GuyAsa" then
		local air=Motion.arc(id,math.min(1,t/1.65))
		local gap=if pair then (pair.target:GetPivot().Position-model:GetPivot().Position).Magnitude else 3
		local advance=math.clamp(gap-3,.1,2.8)
		local thrust=math.cos(math.pi*t/barrage.interval)
		fists(p,thrust*(1-ease(t,1.5,1.69)))
		p.Root={0,0,0,air,0,-advance*air/3.7}
		p.LeftHip=r(65,0,-13); p.LeftKnee=r(-101)
		p.RightHip=r(-17,0,12); p.RightKnee=r(-42)
	elseif id=="GuyTiger" then
		local spread=pulse(t,0,.26,.43)
		local fire=ease(t,.32,.44)-ease(t,.72,1.14)
		local recoil=pulse(t,.43,.52,.81)
		stance(p,.65)
		p.Root={0,0,0,-.45,0,.54*recoil}
		p.Waist=r(-8+21*spread-29*fire+19*recoil); p.Neck=r(8+16*fire)
		for _,s in {-1,1} do
			local limb=if s==1 then "Right" else "Left"
			p[limb.."Shoulder"]=r(51+25*spread+71*fire,s*13,s*(23+66*spread-50*fire))
			p[limb.."Elbow"]=r(79-47*spread-71*fire)
			p[limb.."Wrist"]=r(-48*fire,0,-38*s*fire)
		end
	elseif id=="GuyNight" then
		local coil=ease(t,0,.54)-ease(t,1.92,2.06)
		local sprint=pulse(t,1.88,2.06,2.34)
		local kick=pulse(t,2.16,2.38,2.6)
		p.Root={0,math.rad(22*coil-29*kick),math.rad(-24*kick),-1.08*coil+.62*kick}
		p.Waist=r(-15-48*coil-37*sprint+38*kick,16); p.Neck=r(19+26*coil-29*kick)
		p.RightHip=r(34+70*coil+52*sprint+53*kick); p.RightKnee=r(-53-56*coil-58*sprint+50*kick)
		p.RightAnkle=r(-23*kick); p.LeftHip=r(10-52*coil-61*kick); p.LeftKnee=r(-33-55*coil)
		p.RightShoulder=r(27+28*coil-79*sprint-58*kick,0,29)
		p.RightElbow=r(56-51*coil); p.LeftShoulder=r(55-112*coil-112*kick,0,-33)
	elseif id=="GuySekizo" then
		local step=(model:GetAttribute("GuyComboStep") or 1) :: number
		local side=if step%2==0 then -1 else 1
		local drive=pulse(t,.105,.215,.57)
		local load=pulse(t,0,.1,.21)
		stance(p,.45+load*.46)
		fists(p,side*(drive-.82*load))
		p.Root={0,0,0,-.34-.32*load,0,-drive*(if step==5 then 1.13 else .65)}
		if step==5 then p.Waist=r(-12-27*drive,41*drive) end
	elseif id=="GuyNunchaku" then
		local turn=ease(t,0,.34)
		p.Waist=r(-12,28*sin(2*pi*turn))
		p.RightShoulder=r(32+59*sin(pi*turn),0,55)
		p.RightElbow=r(87-56*sin(pi*turn)); p.RightWrist=r(360*turn,0,23)
	end
	return true
end
return Motion
