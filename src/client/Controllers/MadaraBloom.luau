--!strict
local Run = game:GetService("RunService")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local CameraRules = require(Shared.Combat.CombatCameraRules)
local Visibility = require(Shared.Combat.EnemyVisibility)
local Rules = require(Shared.Abilities.MadaraDefinitions)
local Geometry = require(script.Parent.MadaraBloomGeometry)
local Grove = require(script.Parent.MadaraBloomTrees)
local Bloom = {}
local tau = math.pi*2
local up = Vector3.yAxis
local function ease(t:number):number
	t=math.clamp(t,0,1)
	return t*t*(3-2*t)
end
local function pollen(socket:BasePart):ParticleEmitter
	local p=Instance.new("ParticleEmitter")
	p.Name="Pollen";p.Enabled=false
	p.Texture="rbxasset://textures/particles/smoke_main.dds"
	p.Color=ColorSequence.new(Color3.fromRGB(220,209,116),Color3.fromRGB(151,171,82))
	p.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.2,.83),NumberSequenceKeypoint.new(.65,.9),NumberSequenceKeypoint.new(1,1)})
	p.Size=NumberSequence.new(1.8,8);p.Lifetime=NumberRange.new(3,4.5)
	p.Rate=3;p.Speed=NumberRange.new(1.8,3.5);p.EmissionDirection=Enum.NormalId.Bottom
	p.SpreadAngle=Vector2.new(67,67);p.Acceleration=Vector3.new(1.1,-.8,0)
	p.Rotation=NumberRange.new(-180,180);p.RotSpeed=NumberRange.new(-12,12);p.Parent=socket
	return p
end

local function plant(m: any)
	Geometry.preload()
	local flower = m.id == "Flower"
	local b: Vector3 = m.position
	local a: Vector3 = m.origin
	local folder = Instance.new("Folder")
	folder.Name = if flower then "MadaraFlower" elseif m.id == "Tree" then "MadaraTree" else "MadaraBurningTree"
	folder.Parent = workspace
	-- An observer who missed the plant still needs the ground warning.
	if m.id == "BurningTree" then
		local update, release = Grove.appearance(folder, b)
		return {
			grow=function(_: number, _: number) end,
			scan=function(_: boolean, lit: boolean, visible: boolean, age: number, _: number)
				update(false, lit, visible, b+up*2, age)
			end,
			destroy=function() release(); folder:Destroy() end,
		}
	end
	local random = Random.new(math.floor(b.X*53+b.Z*97))
	local foot = CFrame.new(b-up*.18)*CFrame.Angles(0,random:NextNumber(0,tau),0)
	local scale = random:NextNumber(.34,.455)
	local axis = foot*CFrame.Angles(0,0,random:NextNumber(-.32,.32))
	local trunk = Geometry.draw(folder,"Stalk")
	local fork = Geometry.draw(folder,"Twig")
	local crown = Grove.crown(folder, scale, flower)
	local forkFrame = axis*CFrame.new(1.8*scale,5.5*scale,0)*CFrame.Angles(.53,1.2,-.48)
	local delta = b-a
	local runner = if delta.Magnitude>.1 then Geometry.draw(folder,"Runner") else nil
	local runFrame = if runner then CFrame.lookAt(a-up*.18,b-up*.18)*CFrame.Angles(0,math.pi,0) else foot
	local bloomFrame = axis*CFrame.new(0,17*scale,0)*CFrame.Angles(math.rad(random:NextNumber(51,82)),0,0)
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
	local outlet: ParticleEmitter? = nil
	local drift: ParticleEmitter? = nil
	if flower then
		local ground=center:Clone()
		ground.Name="PollenBank";ground.Transparency=1;ground.Size=Vector3.new(14,.1,14)
		ground.CFrame=foot*CFrame.new(0,1.1,0);ground.Parent=folder
		drift=pollen(ground)
		drift.EmissionDirection=Enum.NormalId.Top;drift.Speed=NumberRange.new(.5,1.4)
		drift.Acceleration=Vector3.new(.8,0,.2);drift.Size=NumberSequence.new(4,10)
		drift.Rate=4;drift.Lifetime=NumberRange.new(3,4)
		outlet=pollen(center)
	end
	local update, release = Grove.appearance(folder, b)
	local mature = false
	local canopy = b
	local function grow(age: number, left: number)
		if mature and left>.65 then return end
		local opened=ease((age-(Rules.BloomDelay-.8))/.8)
		local fade=math.max(.012,ease(left/.65))
		if runner then
			local reach=math.max(.012,ease(age/.68))*fade
			runner(runFrame,Vector3.new(scale*fade,.29*reach,delta.Magnitude/20*reach))
		end
		local growth=math.max(.012,ease((age-.2)/1.05))*fade
		trunk(axis,Vector3.one*scale*growth)
		local forkGrowth=math.max(.012,ease((age-.55)/1.03))*fade
		local branch=forkFrame+(axis.UpVector*(growth-1)*5.5*scale)
		fork(branch,Vector3.one*scale*forkGrowth*.7)
		local bud=math.max(.012,ease((age-.85)/.75))*fade
		canopy = crown(branch,scale*forkGrowth*.7,bud)
		local head=bloomFrame+axis.UpVector*((growth-1)*17*scale)
		for _,p in petals do
			local angle=if p.layer==1 then .45+(if flower then opened*.94 else .66) elseif p.layer==2 then .12+opened*1.34 else -.08+opened*1.02
			local size=scale*bud*(if p.layer==1 then 1 elseif p.layer==2 then 1.58 else 1.24)
			p.draw(head*CFrame.Angles(0,p.angle,0)*CFrame.new(0,0,.27*size)*CFrame.Angles(angle,0,0),Vector3.one*size)
		end
		center.Size=Vector3.new(2.5,1.8,2.5)*scale*bud
		center.CFrame=head*CFrame.new(0,.75*scale*bud,0)
		mature=age>=Rules.BloomDelay
	end
	local function scan(covered: boolean, lit: boolean, visible: boolean, age: number, left: number)
		local enabled = visible and not lit and age>=Rules.BloomDelay and left>.8
		if outlet and drift and outlet.Enabled~=enabled then
			outlet.Enabled=enabled;drift.Enabled=enabled
			if enabled then outlet:Emit(4);drift:Emit(3)
			else outlet:Clear();drift:Clear() end
		end
		update(covered,lit,visible,center.Position:Lerp(canopy,if flower then .3 else .72),age)
	end
	return {grow=grow, scan=scan, destroy=function() release(); folder:Destroy() end}
end

-- One camera check for the whole grove, independent of Classic jungle scenery.
-- Never cut a hole over a concealed opponent.
local heroes: {Vector3} = {}
local function gatherHeroes()
	table.clear(heroes)
	local viewer = Players.LocalPlayer
	local team = viewer:GetAttribute("TeamId") :: string?
	for _,player in Players:GetPlayers() do
		local model = player.Character
		local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
		if model and root and root:IsA("BasePart") and Visibility.presentation(viewer.Character,team,model)<1 then
			table.insert(heroes,root.Position)
		end
	end
end
local function coversHero(point: Vector3, eye: Vector3): boolean
	local center = point+up*5
	for _,hero in heroes do
		local ray = eye-hero
		local t = math.clamp((center-hero):Dot(ray)/math.max(1,ray:Dot(ray)),0,1)
		local offset = center-(hero+ray*t)
		if offset:Dot(offset)<6.5^2 then return true end
	end
	return false
end

type Site = {message: any, expires: number, burnUntil: number, visible: boolean, art: typeof(plant(nil :: any))?}
local sites: {Site} = {}
local connection: RBXScriptConnection? = nil
local nextScan, nextFrame = 0, 0
local function render()
	local now = workspace:GetServerTimeNow()
	if now < nextFrame then return end
	nextFrame = now + 1/40
	local scan = now >= nextScan
	local camera = workspace.CurrentCamera
	local view = if scan then CameraRules.view(camera) else nil
	if scan then
		nextScan = now + .065
		gatherHeroes()
		Grove.begin()
	end
	for i=#sites,1,-1 do
		local site = sites[i]
		local m = site.message
		local left = site.expires-now
		local art = site.art
		local hp = m.character:FindFirstChildOfClass("Humanoid")
		if left<=0 or not m.character.Parent or m.character:GetAttribute("LifeId")~=m.life or (hp and hp.Health<=0) then
			if art then art.destroy() end
			table.remove(sites,i)
			continue
		end
		if scan then
			site.visible = CameraRules.crosses(view,m.origin,m.position,18)
			if site.visible and not art then
				art = plant(m)
				site.art = art
			end
		end
		if not art then continue end
		local age = now-m.at
		if site.visible then art.grow(age,left) end
		if scan then
			local covered = site.visible and camera~=nil and coversHero(m.position,camera.CFrame.Position)
			art.scan(covered,site.burnUntil>now,site.visible,age,left)
		end
	end
	if scan then Grove.finish() end
	if #sites==0 and connection then
		connection:Disconnect()
		connection = nil
		Grove.begin()
		Grove.finish()
	end
end

function Bloom.play(m: any)
	local expires = m.at+m.duration
	if expires<=workspace:GetServerTimeNow() then return end
	local lit = m.id=="BurningTree"
	nextScan = 0
	if lit then
		for _,site in sites do
			local prior = site.message
			if prior.character==m.character and prior.life==m.life and prior.position==m.position then
				site.burnUntil = math.min(site.expires,expires)
				return
			end
		end
	end
	table.insert(sites,{message=m,expires=expires,burnUntil=if lit then expires else 0,visible=false,art=nil})
	if not connection then connection = Run.PreRender:Connect(render) end
end
return Bloom
