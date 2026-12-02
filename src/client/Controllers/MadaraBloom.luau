--!strict
local Run=game:GetService("RunService")
local Debris=game:GetService("Debris")
local Geometry=require(script.Parent.MadaraBloomGeometry)
local Grove=require(script.Parent.MadaraBloomTrees)
local Rules=require(game.ReplicatedStorage.Shared.Abilities.MadaraDefinitions)
local Bloom={}
local tau=math.pi*2
local up=Vector3.yAxis
type Cloud={outlet:ParticleEmitter,drift:ParticleEmitter,burnUntil:number}
local live:{[Model]:{[Vector3]:Cloud}}={}
local function ease(t:number):number
	t=math.clamp(t,0,1)
	return t*t*(3-2*t)
end
local function pollen(socket:BasePart):ParticleEmitter
	local p=Instance.new("ParticleEmitter")
	p.Name="Pollen";p.Enabled=false
	p.Texture="rbxasset://textures/particles/smoke_main.dds"
	p.Color=ColorSequence.new(Color3.fromRGB(220,209,116),Color3.fromRGB(151,171,82))
	p.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.2,.75),NumberSequenceKeypoint.new(.65,.84),NumberSequenceKeypoint.new(1,1)})
	p.Size=NumberSequence.new(2.5,12);p.Lifetime=NumberRange.new(3,4.5)
	p.Rate=5;p.Speed=NumberRange.new(3.5,6);p.EmissionDirection=Enum.NormalId.Bottom
	p.SpreadAngle=Vector2.new(67,67);p.Acceleration=Vector3.new(1.1,-.8,0)
	p.Rotation=NumberRange.new(-180,180);p.RotSpeed=NumberRange.new(-12,12);p.Parent=socket
	return p
end
function Bloom.ignite(character:Model,position:Vector3,duration:number)
	local sites=live[character]
	local cloud=if sites then sites[position] else nil
	if not cloud then return end
	cloud.burnUntil=workspace:GetServerTimeNow()+duration
	for _,emitter in {cloud.outlet,cloud.drift} do emitter.Enabled=false;emitter:Clear() end
end
function Bloom.play(m:any)
	Geometry.preload()
	local now=workspace:GetServerTimeNow()
	local remaining=m.duration-(now-m.at)
	if remaining<=0 then return end
	local flower=m.id=="Flower"
	local b:Vector3=m.position
	local a:Vector3=m.origin
	local folder=Instance.new("Folder")
	folder.Name=if flower then "MadaraFlower" else "MadaraTree"
	folder.Parent=workspace;Debris:AddItem(folder,remaining)
	local random=Random.new(math.floor(b.X*53+b.Z*97))
	local growTrees=Grove.plant(folder,a,b,m.character,random:Clone())
	local foot=CFrame.new(b-up*.45)*CFrame.Angles(0,random:NextNumber(0,tau),0)
	local scale=random:NextNumber(.85,1.28)
	local axis=foot*CFrame.Angles(0,0,random:NextNumber(-.32,.32))
	local trunk=Geometry.draw(folder,"Stalk")
	local fork=Geometry.draw(folder,"Twig")
	local forkFrame=axis*CFrame.new(1.8*scale,5.5*scale,0)*CFrame.Angles(.53,1.2,-.48)
	local delta=b-a
	local runner=Geometry.draw(folder,"Runner")
	local runFrame=if delta.Magnitude>.1 then CFrame.lookAt(a-up*.5,b-up*.5)*CFrame.Angles(0,math.pi,0) else foot
	local bloomFrame=axis*CFrame.new(0,17*scale,0)*CFrame.Angles(math.rad(random:NextNumber(51,82)),0,0)
	local petals:{ {draw:(CFrame,Vector3)->(),angle:number,layer:number} }={}
	for layer,count in (if flower then {5,7,5} else {4}) do
		for i=1,count do
			local tint=if layer==1 then Color3.fromRGB(91,105,53) elseif layer==2 then Color3.fromRGB(196,83+i%3*7,110) else Color3.fromRGB(243,139+i%3*7,149)
			table.insert(petals,{draw=Geometry.draw(folder,"Petal",tint),angle=i*tau/count+layer*.43,layer=layer})
		end
	end
	local center=Instance.new("Part")
	center.Name="Receptacle";center.Shape=Enum.PartType.Ball
	center.Anchored=true;center.CanCollide=false;center.CanQuery=false;center.CanTouch=false;center.CastShadow=false
	center.Color=if flower then Color3.fromRGB(224,176,71) else Color3.fromRGB(89,103,51)
	center.Parent=folder
	local cloud:Cloud?=nil
	if flower then
		local ground=center:Clone()
		ground.Name="PollenBank";ground.Transparency=1;ground.Size=Vector3.new(17,.1,17)
		ground.CFrame=foot*CFrame.new(0,2.8,0);ground.Parent=folder
		local drift=pollen(ground)
		drift.EmissionDirection=Enum.NormalId.Top;drift.Speed=NumberRange.new(.5,1.4)
		drift.Acceleration=Vector3.new(.8,0,.2);drift.Size=NumberSequence.new(5,14)
		drift.Rate=7;drift.Lifetime=NumberRange.new(3,4)
		cloud={outlet=pollen(center),drift=drift,burnUntil=0}
		local sites=live[m.character] or {};live[m.character]=sites;sites[b]=cloud
	end
	local mature=false
	local humanoid=m.character:FindFirstChildOfClass("Humanoid")
	local died=if humanoid then humanoid.Died:Connect(function() folder:Destroy() end) else nil
	local function render()
		local age=workspace:GetServerTimeNow()-m.at
		local left=m.duration-age
		if not m.character.Parent or m.character:GetAttribute("LifeId")~=m.life or left<=0 then folder:Destroy();return end
		local opened=ease((age-(Rules.BloomDelay-.8))/.8)
		if cloud then
			local enabled=opened>=1 and left>.8 and cloud.burnUntil<workspace:GetServerTimeNow()
			if cloud.outlet.Enabled~=enabled then
				cloud.outlet.Enabled=enabled;cloud.drift.Enabled=enabled
				if enabled then cloud.outlet:Emit(8);cloud.drift:Emit(6) end
			end
		end
		if mature and left>.65 then return end
		local fade=math.max(.012,ease(left/.65))
		growTrees(age,fade)
		local reach=math.max(.012,ease(age/.68))*fade
		runner(runFrame,Vector3.new(scale,scale*reach,math.max(.05,delta.Magnitude)/20*reach))
		local growth=math.max(.012,ease((age-.2)/1.05))*fade
		trunk(axis,Vector3.new(scale*growth,scale*growth,scale*growth))
		local forkGrowth=math.max(.012,ease((age-.55)/1.03))*fade
		fork(forkFrame+(axis.UpVector*(growth-1)*5.5*scale),Vector3.one*scale*forkGrowth*.7)
		local bud=math.max(.012,ease((age-.85)/.75))*fade
		local head=bloomFrame+axis.UpVector*((growth-1)*17*scale)
		for _,p in petals do
			local angle=if p.layer==1 then .45+(if flower then opened*.94 else .66) elseif p.layer==2 then .12+opened*1.34 else -.08+opened*1.02
			local size=scale*bud*(if p.layer==1 then .81 elseif p.layer==2 then 1.27 else .98)
			p.draw(head*CFrame.Angles(0,p.angle,0)*CFrame.new(0,0,.27*size)*CFrame.Angles(angle,0,0),Vector3.one*size)
		end
		center.Size=Vector3.new(2.1,1.5,2.1)*scale*bud
		center.CFrame=head*CFrame.new(0,.75*scale*bud,0)
		mature=age>=Rules.BloomDelay
	end
	local conn=Run.PreRender:Connect(render)
	folder.Destroying:Once(function()
		conn:Disconnect()
		if died then died:Disconnect() end
		local sites=live[m.character]
		if sites and sites[b]==cloud then sites[b]=nil;if not next(sites) then live[m.character]=nil end end
	end)
	render()
end
return Bloom
