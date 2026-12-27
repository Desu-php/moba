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
type Pair = {caster:Model,target:Model,id:string,start:number,finish:number,floor:number,axes:{Vector3}}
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
function Ura.camera(model:Model,now:number):(Vector3?,number)
	local pair=active(model,now)
	if not pair or pair.id~="GuyUra" then return nil,0 end
	local t=Ura.duration*(now-pair.start)/(pair.finish-pair.start)
	local offset=path(pair,t)
	local weight=ease(t,0,.23)*(1-ease(t,1.84,2.2))
	local base=pair.target:GetPivot().Position
	-- Follow the pair, never the rapidly changing heading of the attacker.
	return Vector3.new(base.X,pair.floor+Ura.height(t,false)*.84+1,base.Z)+offset*.67,weight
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

-- The linked throws need live target offsets. All other actions use the
-- same normalized clock as CastMotion. Root offset is local to the rig.
function Motion.action(model:Model,now:number,p:Pose):(string?,number,number,number)
	local start=(model:GetAttribute("GuyCastAt") or 0) :: number
	local finish=(model:GetAttribute("GuyBusyUntil") or 0) :: number
	local id=model:GetAttribute("GuyCast")
	if typeof(id)~="string" or now<start or now>=finish
		or model:GetAttribute("CombatState")=="Stunned" or model:GetAttribute("SoulHeld") then
		return nil,0,0,0
	end
	local t=now-start
	local phase=t/(finish-start)
	if id=="GuyGate" or id=="GuySix" then
		return if model:GetAttribute("GuyGate")==8 then "GuyHeart" else "GuyGate",phase,0,0
	elseif id=="GuyOmote" or id=="GuyUra" then
		local pair=active(model,now)
		if pair and pair.caster==model and pair.id==id then
			table.clear(p)
			local u=(now-pair.start)/(pair.finish-pair.start)
			if id=="GuyUra" then uraPose(p,pair,u*Ura.duration) else omote(p,u) end
			return "Paired",u,0,0
		end
		-- Approach until the replicated launch, then absorb the landing.
		return "LotusStep",math.min(.56,t/.38)+.44*(1-ease(finish-now,0,.18)),0,0
	elseif id=="GuyAsa" then
		local pair=active(model,now)
		local air=Motion.arc(id,math.min(1,t/1.65))
		local gap=if pair then (pair.target:GetPivot().Position-model:GetPivot().Position).Magnitude else 3
		return id,phase,air,-math.clamp(gap-3,.1,2.8)*air/3.7
	elseif id=="GuyTiger" then
		return id,phase,0,.54*pulse(t,.43,.52,.81)
	elseif id=="GuySekizo" then
		local step=(model:GetAttribute("GuyComboStep") or 1) :: number
		local key=if step==5 then "GuyFinish" elseif step%2==0 then "GuyLeft" else id
		local drive=pulse(t,.105,.22,.57)
		return key,phase,0,-drive*(if step==5 then 1.13 else .65)
	end
	return id,phase,0,0
end
return Motion
