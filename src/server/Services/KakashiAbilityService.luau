--!strict
local Arena=require(game:GetService("ReplicatedStorage").Shared.Game.ArenaRules)
local Artifact=require(script.Parent.EquipmentEffects)
local GearPrice=require(game.ReplicatedStorage.Shared.Game.EquipmentRules)
local AttackRules = require(game.ReplicatedStorage.Shared.Combat.BasicAttackRules)
local forestCooldown=require(game:GetService("ReplicatedStorage").Shared.Config.JungleConfig).cooldown
local Shared = game.ReplicatedStorage.Shared
local Reach = require(Shared.Combat.AbilityReach)
local D = require(Shared.Abilities.KakashiDefinitions)
local ChidoriTiming = require(Shared.Abilities.ChidoriTiming)
local Kit = require(Shared.Abilities.SimpleAbilityKit)
local Units = require(Shared.Abilities.WorldUnits)
local Damage = require(script.Parent.DamageService)
local Fighters = require(script.Parent.FighterStateService)
local Teams = require(script.Parent.TeamService)
local Progress = require(script.Parent.HeroProgressionService)
local Resource = require(script.Parent.NarutoAbilityService)
local Stats = require(script.Parent.CharacterStatsService)
local Targets = require(script.Parent.AbilityTargetService)
local Run = game:GetService("RunService")
local Service = {Visual=Instance.new("BindableEvent")}
type Barrier = {source:Model, round:any, water:boolean, expires:number}
local barriers: {[BasePart]: Barrier} = {}
local generation = 0

local function combatant(model: Model): boolean
	local kind = model:GetAttribute("EntityKind")
	return kind=="Hero" or kind=="Summon" or kind=="Minion"
end

local function mitigated(target: Model, amount: number, kind: string?): number
	if not Damage.IsMagical(kind) or not combatant(target) then return amount end
	local factor = 1
	for part, barrier in barriers do
		if part.Parent and barrier.round==target:GetAttribute("RoundId") and barrier.expires>workspace:GetServerTimeNow() then
			if barrier.water and Teams.GetId(target)==Teams.GetId(barrier.source)
				and (target:GetPivot().Position-part.Position).Magnitude<=Units.toStuds(D.Spells.KakashiWaterWall.radius) then
				factor=math.min(factor,.6)
			elseif not barrier.water and target==barrier.source then
				factor=math.min(factor,.7)
			end
		end
	end
	return amount*factor
end

function Service.Ready(player: Player): {[string]:number}
	local result: {[string]:number} = {}
	local model=player.Character
	if model then
		for id in D.Spells do result[id]=(model:GetAttribute("Ready_"..id) or 0) :: number end
	end
	return result
end

local function wallFrame(root: BasePart, point: Vector3): CFrame
	local heading=(point-root.Position)*Vector3.new(1,0,1)
	if heading.Magnitude<.01 then heading=Vector3.zAxis end
	local center=point+Vector3.yAxis*3.5
	return CFrame.lookAt(center,center+heading)
end

local function raiseWall(source: Model, frame: CFrame, water: boolean, seconds: number)
	local part=Instance.new("Part")
	part.Name=if water then "KakashiWaterWall" else "KakashiEarthWall"
	part.Anchored=true
	part.CanTouch=false
	part.CanCollide=not water
	part.CanQuery=not water
	part.Size=Vector3.new(24,7,1.5)
	part.Material=if water then Enum.Material.Glass else Enum.Material.Slate
	part.Color=if water then Color3.fromRGB(60,180,221) else Color3.fromRGB(119,90,66)
	part.Transparency=1
	part.CFrame=frame
	barriers[part]={source=source,round=source:GetAttribute("RoundId"),water=water,expires=workspace:GetServerTimeNow()+seconds}
	part.Parent=workspace
	-- Collision is live for the original interval. Only the visible wall rises.
	local wall=Instance.new("Part");wall.Name="RisingWall";wall.Anchored=true;wall.CanTouch=false;wall.CanQuery=false;wall.CanCollide=false
	wall.Material=part.Material;wall.Color=part.Color;wall.Transparency=if water then .48 else 0
	wall.Size=Vector3.new(24,.08,1.5);wall.CFrame=frame*CFrame.new(0,-3.46,0);wall.Parent=part
	local tween=game:GetService("TweenService")
	tween:Create(wall,TweenInfo.new(.37,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{CFrame=frame,Size=part.Size}):Play()
	if not water then
		for i=-1,1 do
			local x=i*6.6
			-- Sculpted hound muzzles and ears on the outer face of the earth rampart.
			for _,feature in {{0,.4,2.2,1.8,.8},{0,-.03,1.18,.77,1.25},{-.78,1.14,.47,.88,.53},{.78,1.14,.47,.88,.53},{0,.10,.54,.32,1.52}} do
				local relief=Instance.new("Part");relief.Shape=Enum.PartType.Ball;relief.Name="EarthHoundRelief"
				relief.Material=Enum.Material.Slate;relief.Color=part.Color:Lerp(Color3.fromRGB(78,66,58),if feature[3]<.6 then .65 else .17)
				relief.Size=Vector3.new(feature[3],feature[4],feature[5]);relief.CanTouch=false;relief.CanQuery=false;relief.CanCollide=false;relief.Anchored=true
				local finish=frame*CFrame.new(x+feature[1],feature[2],-.87)
				relief.CFrame=finish-Vector3.yAxis*5;relief.Parent=part
				tween:Create(relief,TweenInfo.new(.37,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{CFrame=finish}):Play()
			end
		end
	end
	task.delay(seconds,function()
		barriers[part]=nil
		part:Destroy()
	end)
end

local function validEnemy(source:Model, target:Model): boolean
	return combatant(target) and not target:FindFirstChildOfClass("ForceField") and Damage.CanDamage(source,target)
end

local Field=require(script.Parent.KakashiField)
local Combat=require(script.Parent.CombatService)
local Players=game:GetService("Players")
local function clock():number return workspace:GetServerTimeNow() end
local tracked:{[Model]:boolean}={}
local cloneCastAt: {[Model]: number} = {}
local function revealClone(model: Model)
	cloneCastAt[model]=nil
	Field.hide(model,"clone",false)
end
local function charge(model:Model,on:boolean)
	if not on then model:SetAttribute("RaikiriReadyAt",nil) end
	model:SetAttribute("RaikiriUntil",if on then clock()+14.2 else nil)
	Stats.SetAttributeLayer(model,"Raikiri",if on then {strength=0,agility=0,speedMultiplier=1.1} else nil)
end
function Service.Capture(_p:Player,m:Model):any
	return {eye=m:GetAttribute("KakashiEyeActive"),advanced=m:GetAttribute("KakashiMangekyoActive"),
		raikiri=m:GetAttribute("RaikiriUntil"),ready=m:GetAttribute("RaikiriReadyAt")}
end
function Service.Resume(_p:Player,f:Fighters.Fighter,saved:any)
	local m=f.character
	tracked[m]=true
	m:SetAttribute("KakashiEyeActive",saved.eye)
	m:SetAttribute("KakashiMangekyoActive",saved.advanced)
	if saved.raikiri and saved.raikiri>clock() then
		charge(m,true)
		m:SetAttribute("RaikiriReadyAt",saved.ready)
		m:SetAttribute("RaikiriUntil",saved.raikiri)
	end
end
local function eyesOff(model:Model)
	model:SetAttribute("KakashiEyeActive",nil)
	model:SetAttribute("KakashiMangekyoActive",nil)
end
local function clear(model:Model)
	eyesOff(model)
	if model:GetAttribute("RaikiriUntil") or model:GetAttribute("RaikiriReadyAt") then charge(model,false) end
	model:SetAttribute("RaikiriImpactAt",nil)
	model:SetAttribute("KakashiGestureAt",nil)
	model:SetAttribute("KakashiGesture",nil)
	model:SetAttribute("KakashiBuried",nil)
	Field.hide(model,"dive",false)
	revealClone(model)
	tracked[model]=nil
end
local function visual(id:string,model:Model,origin:Vector3,point:Vector3,radius:number,duration:number,target:Model?,at:number?)
	Service.Visual:Fire({kind="KakashiCast",id=id,character=model,at=at or clock(),origin=origin,position=point,radius=radius,duration=duration,victim=target})
end
function Service.Start()
	Field.Visual.Event:Connect(function(id,source,target,point) visual(id,source,source:GetPivot().Position,point,0,.42,target) end)
	Damage.RegisterGlobalIncoming("KakashiWalls",mitigated)
	Run.Heartbeat:Connect(function(dt)
		for model in tracked do
			local p=Players:GetPlayerFromCharacter(model)
			local resource=if p then Resource.Get(p) else nil
			local hp=model:FindFirstChildOfClass("Humanoid")
			if not resource or not hp or hp.Health<=0 or model:GetAttribute("HeroId")~="Kakashi" then clear(model);continue end
			if model:GetAttribute("KakashiEyeActive") then
				local profile=if p then Progress.Get(p) else nil
				local advanced=profile~=nil and D.eyeAction(profile.Learned.KakashiEye or 0)=="KakashiMangekyo"
				if advanced~=(model:GetAttribute("KakashiMangekyoActive")==true) then
					model:SetAttribute("KakashiMangekyoActive",if advanced then true else nil)
					if advanced then
						local pos=model:GetPivot().Position
						visual("KakashiMangekyo",model,pos,pos,0,0,nil)
					end
				end
				local cost=(if model:GetAttribute("Arena") then 0 elseif advanced then 12 else 10)*dt
				resource.pool.mana=math.max(0,resource.pool.mana-cost)
				if resource.pool.mana<=0 and cost>0 then eyesOff(model);resource.nextPublish=0 end
			end
			local expires=model:GetAttribute("RaikiriUntil")
			if typeof(expires)=="number" and expires<=clock() then charge(model,false) end
		end
	end)
	Combat.SetHeroHandlers("Kakashi",function(fighter,enemy)
		local model=fighter.character
		local p=Players:GetPlayerFromCharacter(model)
		local profile=if p then Progress.Get(p) else nil
		if not p or not profile or not validEnemy(model,enemy) then return false end
		revealClone(model)
		local agility=Stats.Get(p).Agility
		if ((model:GetAttribute("RaikiriUntil") or 0) :: number)>clock() then
			charge(model,false)
			model:SetAttribute("RaikiriImpactAt",clock())
			Damage.NotifyAttackAttempt(model,enemy)
			Field.hit(model,enemy,120+agility+10*profile.Level,3,false,true)
			visual("KakashiStrike",model,fighter.root.Position,enemy:GetPivot().Position,0,.32,enemy)
			return true
		end
		if model:GetAttribute("KakashiEyeActive") then Field.eyeStrike(model,fighter.root,enemy,agility,profile.Learned.KakashiEye or 0) end
		return false
	end,function(fighter) return fighter.character:GetAttribute("KakashiBuried")~=true end)
end
function Service.Reset()
	generation+=1
	for model in tracked do clear(model) end
	Field.reset()
	for part in barriers do part:Destroy() end
	table.clear(barriers)
end
local function emerge(source:Model,rank:number)
	if not source:GetAttribute("KakashiBuried") then return end
	source:SetAttribute("KakashiBuried",nil)
	Fighters.RefreshWalkSpeed(source)
	Field.hide(source,"dive",false)
	local position=source:GetPivot().Position
	source:SetAttribute("KakashiGesture","KakashiEmerge");source:SetAttribute("KakashiGestureAt",clock())
	visual("KakashiEmerge",source,position,position,0,.5,nil)
	local victim=Field.near(source,position,6)[1]
	if victim then
		local f=Fighters.GetOrCreate(victim)
		if f then Field.root(victim,.5+.5*rank) end
	end
end
local Raiden = require(Shared.Abilities.KakashiRaiden)
local function raiden(source: Model, point: Vector3, agility: number, started: number, current: ()->boolean)
	local root = source.PrimaryPart
	if not root then return end
	local origin = root.Position
	local heading = (point-origin)*Vector3.new(1,0,1)
	local frame = CFrame.lookAt(origin,origin+heading.Unit)
	local wasAnchored = root.Anchored
	root.Anchored = true
	source:PivotTo(frame)
	local ray = RaycastParams.new()
	local ignore: {Instance} = {source}
	for model in Fighters.GetAll() do table.insert(ignore,model) end
	local summons=workspace:FindFirstChild("HeroSummons")
	if summons then table.insert(ignore,summons) end
	ray.FilterDescendantsInstances = ignore
	ray.RespectCanCollide = true
	local base = workspace:Raycast(origin,-Vector3.yAxis*10,ray)
	local height = if base then origin.Y-base.Position.Y else 3
	task.spawn(function()
		local pulses = 0
		while current() and ((source:GetAttribute("RaikiriUntil") or 0) :: number)>clock() do
			local elapsed = clock()-started
			local steps = Raiden.travel(elapsed)
			local goal = frame:PointToWorldSpace(Vector3.new((151/16-Raiden.separation(steps))*.5,0,-Raiden.forward(steps)))
			local stride = (goal-root.Position)*Vector3.new(1,0,1)
			if stride.Magnitude>.001 then
				if workspace:Blockcast(root.CFrame,root.Size*.68,stride,ray) then break end
				local ground = workspace:Raycast(Vector3.new(goal.X,root.Position.Y+3,goal.Z),-Vector3.yAxis*14,ray)
				if not ground then break end
				source:PivotTo(CFrame.new(goal.X,ground.Position.Y+height,goal.Z)*frame.Rotation)
			end
			while pulses<math.floor(steps+.00001) do
				local width = Raiden.separation(pulses)
				local centre = frame:PointToWorldSpace(Vector3.new((151/16-Raiden.separation(pulses))*.5,0,-Raiden.forward(pulses)))+frame.RightVector*width*.5
				centre = Vector3.new(centre.X,root.Position.Y,centre.Z)
				for _,enemy in Field.near(source,centre,width) do Field.hit(source,enemy,(300+agility)/15,0,false,false,true) end
				pulses+=1
			end
			if elapsed>=Raiden.duration then break end
			Run.Heartbeat:Wait()
		end
		if root.Parent then root.Anchored = wasAnchored end
		if source.Parent and source:GetAttribute("KakashiGestureAt")==started then
			source:SetAttribute("KakashiGestureAt",nil)
			local fighter=Fighters.GetOrCreate(source)
			if fighter and fighter.castLockUntil==started+Raiden.duration then Fighters.LockCast(fighter,clock()) end
			visual("RaidenEnded",source,origin,root.Position,0,0,nil,started)
		end
	end)
end
local function dogsHold(source: Model, victim: Model, rank: number, current: ()->boolean)
	local life = victim:GetAttribute("LifeId")
	task.delay(.30,function()
		if not current() then return end
		local point = source:GetPivot().Position
		local started = clock()
		local dustAt = started
		local caught: Model? = nil
		while current() and clock()-started<4 do
			local dt = Run.Heartbeat:Wait()
			if not current() then return end
			if victim:GetAttribute("LifeId")~=life or not validEnemy(source,victim) then break end
			local target = victim:GetPivot().Position
			local delta = (target-point)*Vector3.new(1,0,1)
			if delta.Magnitude>0 then point+=delta.Unit*math.min(delta.Magnitude,dt*15/16/.04) end
			point=Vector3.new(point.X,target.Y,point.Z)
			if clock()>=dustAt then
				visual("NinkenTrail",source,point,point,0,.18,nil)
				dustAt=clock()+.16
			end
			if ((target-point)*Vector3.new(1,0,1)).Magnitude<=50/16 then
				caught=victim
				local hold=1.5+.5*rank
				Field.hit(source,victim,20+50*rank,hold)
				Field.root(victim,hold)
				break
			end
		end
		if not current() then return end
		visual("NinkenSurface",source,point,point,0,.4,caught)
		for i=1,3 do
			local dog=Field.summon(source,"Ninken",i,caught,math.max(.1,4+2*rank-(clock()-started)),30,0,current,point)
			if dog and caught then dog:SetAttribute("KakashiBiteAt",clock()) end
		end
	end)
end
function Service.TryCast(player:Player,id:string,now:number,target:any):(boolean,string)
	local spell=D.Spells[id]
	local source=player.Character
	local profile=Progress.Get(player)
	local session=Resource.Get(player)
	if not spell or not source or source:GetAttribute("HeroId")~="Kakashi" or not profile or not session then return false,"Unavailable" end
	if id=="KakashiSharingan" then
		id=D.eyeAction(profile.Learned.KakashiEye or 0)
		spell=D.Spells[id]
	end
	local rank=profile.Learned[spell.line] or 0
	if rank<spell.minRank then return false,"Unlearned" end
	local eye=source:GetAttribute("KakashiEyeActive")==true
	local opening=Kit.eyeActivation("Kakashi",id,rank,eye)
	local advanced=source:GetAttribute("KakashiMangekyoActive")==true or (opening~=nil and opening.mode==2)
	local reason=D.gate(id,eye or opening~=nil,advanced,((source:GetAttribute("RaikiriUntil") or 0) :: number)>now,source:GetAttribute("KakashiBuried")==true,source:GetAttribute("ObitoRealm")~=nil)
	if reason then return false,reason end
	local fighter=Fighters.GetOrCreate(source)
	if not fighter or not Fighters.CanStartAbility(fighter) or (id~="KakashiEmerge" and (fighter.castLockUntil or 0)>now) then return false,"Busy" end
	local noCD=Run:IsStudio() and player:GetAttribute("DeveloperNoCooldown")==true
	if not noCD and ((source:GetAttribute("Ready_"..id) or 0) :: number)>now then return false,"Cooldown" end
	if opening and not noCD and ((source:GetAttribute("Ready_"..opening.key) or 0) :: number)>now then return false,"Cooldown" end
	local mana=D.cost(spell,rank,eye)+(if opening and not source:GetAttribute("Arena") then opening.mana else 0)
	mana=GearPrice.price(source,id,mana)
 if session.pool.mana<mana then return false,"Mana" end
	local origin=fighter.root.Position
	local range=Units.toStuds(if id=="KakashiNinken" then D.packRange(rank) else spell.range)
	local radius=Units.toStuds(spell.radius)
	local point=origin
	local victim:Model?=nil
	local params=RaycastParams.new();params.FilterDescendantsInstances={source};params.RespectCanCollide=true
	if spell.target=="Enemy" or spell.target=="Ally" then
		if typeof(target)~="Instance" or not (target :: Instance):IsA("Model") then return false,"Target" end
		local m=target :: Model
		local root=m:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then return false,"Target" end
		if spell.target=="Enemy" and not validEnemy(source,m) then return false,"Target" end
		if spell.target=="Ally" and (m:GetAttribute("EntityKind")~="Hero" or Teams.GetId(m)~=Teams.GetId(source) or not Damage.CanAct(m)) then return false,"Target" end
		point=root.Position
		if Reach.distance(m,point-origin)>range or not Targets.Visible(source,m,origin,point) then return false,"Range" end
		victim=m
	elseif id=="KakashiRaiden" then
		if typeof(target)~="Vector3" or not ((target-origin).Magnitude<=range) or ((target-origin)*Vector3.new(1,0,1)).Magnitude<.05 then return false,"Range" end
		point=target
	elseif id=="KakashiKamui" then
		if typeof(target)~="Vector3" or not ((target-origin).Magnitude<=range) then return false,"Range" end
		local head=source:FindFirstChild("Head")
		local from=if head and head:IsA("BasePart") then head.Position else origin
		local delta=target-from
		if delta.Magnitude>.1 and not Targets.Visible(source,source,from,target-delta.Unit*.1) then return false,"Blocked" end
		point=target
	elseif spell.target=="Point" then
		if typeof(target)~="Vector3" or not ((target-origin).Magnitude<=range) then return false,"Range" end
		local ground=workspace:Raycast(target+Vector3.yAxis*2,-Vector3.yAxis*6,params)
		if not ground or ground.Normal.Y<.55 then return false,"Ground" end
		local groundModel=ground.Instance:FindFirstAncestorOfClass("Model")
		if groundModel and groundModel:FindFirstChildOfClass("Humanoid") then return false,"Ground" end
		point=ground.Position
		if id=="KakashiEarthWall" then
			for _,p in workspace:GetPartBoundsInBox(wallFrame(fighter.root,point),Vector3.new(24,6.9,1.5)) do
				local m=p:FindFirstAncestorOfClass("Model")
				if m and combatant(m) then return false,"Blocked" end
			end
		end
	end
	local castGeneration=generation
	local life=source:GetAttribute("LifeId")
	local function current():boolean return generation==castGeneration and player.Character==source and source:GetAttribute("LifeId")==life and Damage.CanAct(source) end
	local stats=Stats.Get(player)
	tracked[source]=true
	session.pool.mana-=mana;session.nextPublish=0
	local cd=if id=="KakashiNinken" then 65-5*rank else spell.cd
	local ready=if noCD then now else now+forestCooldown(source,now,cd)
	source:SetAttribute("Ready_"..id,ready)
	local toggle=id=="KakashiSharingan" or id=="KakashiMangekyo"
	if toggle or opening then
		local eyeReady=if opening and not noCD then now+forestCooldown(source,now,opening.cd) elseif opening then now else ready
		source:SetAttribute("Ready_KakashiSharingan",eyeReady)
		source:SetAttribute("Ready_KakashiMangekyo",eyeReady)
		if eye then eyesOff(source) else
			source:SetAttribute("KakashiMangekyoActive",if id=="KakashiMangekyo" or advanced then true else nil)
			source:SetAttribute("KakashiEyeActive",true)
		end
	end
	if Artifact.cast(source,id,mana,now,victim) then return true,"Accepted" end
 if spell.line=="KakashiPack" then
		source:SetAttribute("Ready_KakashiNinken",ready)
		source:SetAttribute("Ready_KakashiPakkun",if noCD then now else now+Arena.cooldown(source,60))
	end
	if id=="KakashiRescue" or id=="KakashiShelter" then source:SetAttribute("Ready_KakashiRescue",ready);source:SetAttribute("Ready_KakashiShelter",ready) end
	local lockUntil=now+(if id=="KakashiRaikiri" then ChidoriTiming.Charge elseif id=="KakashiKamui" then 1.5 elseif id=="KakashiRaiden" then Raiden.duration else .25)
	Fighters.LockCast(fighter,lockUntil)
	if id=="KakashiKamui" then
		local errorRadius=Units.toStuds(math.max(0,400-stats.Agility-100*session.pool.mana/math.max(1,session.pool.maximum)))
		local angle=math.random()*2*math.pi
		point+=Vector3.new(math.cos(angle),0,math.sin(angle))*errorRadius*math.random()
	end
	if id=="KakashiRaikiri" then
  source:SetAttribute("KakashiGestureAt",nil)
  source:SetAttribute("RaikiriReadyAt",lockUntil)
 else
  source:SetAttribute("KakashiGesture",id)
  source:SetAttribute("KakashiFocus",point)
  source:SetAttribute("KakashiGestureAt",now)
 end
 if id~="KakashiEmerge" then visual(id,source,origin,point,radius,spell.duration,if id=="KakashiShelter" then source else victim,now) end
	if id=="KakashiRaikiri" then task.delay(.5,function() if current() then charge(source,true) end end)
	elseif id=="KakashiKunai" and victim then
		charge(source,false);Field.hit(source,victim,120+stats.Agility+10*profile.Level,0,false,true)
	elseif id=="KakashiWolf" and victim then
		charge(source,false)
		Field.wolf(source,victim,stats.Agility,function(n:number) session.pool.mana=math.max(0,session.pool.mana-n) end,current)
	elseif id=="KakashiRaiden" then
		raiden(source,point,stats.Agility,now,current)
	elseif id=="KakashiClone" then
		Field.summon(source,"Clone",1,nil,20,.3 * AttackRules.cloneAttack(10, stats),stats.Agility,current)
		-- A refresh scroll can start another clone before the first fade expires.
		cloneCastAt[source]=now
		Field.hide(source,"clone",true)
		task.delay(3,function()
			if cloneCastAt[source]==now then revealClone(source) end
		end)
	elseif id=="KakashiDive" then
		source:SetAttribute("KakashiDiveAt",now)
		source:SetAttribute("KakashiBuried",true);Fighters.RefreshWalkSpeed(source);Field.hide(source,"dive",true)
		task.delay(6,function() if current() and source:GetAttribute("KakashiDiveAt")==now then emerge(source,rank) end end)
	elseif id=="KakashiEmerge" then emerge(source,rank)
	elseif id=="KakashiGenjutsu" and victim then
		Field.illusion(victim,now)
	elseif id=="KakashiNinken" and victim then
		dogsHold(source,victim,rank,current)
	elseif id=="KakashiPakkun" then
		task.delay(.3,function() if current() then Field.summon(source,"Pakkun",1,nil,spell.duration,0,0,current) end end)
	elseif id=="KakashiKamui" then
		task.delay(1.5,function()
			if not current() then return end
			local damagePerTick=(765+.425*stats.Intelligence*profile.Level)/20
			for _=1,20 do
				if not current() then return end
				for _,enemy in Field.near(source,point,radius) do
					local frame=enemy:GetPivot()
					local delta=point-frame.Position
					local distance=delta.Magnitude
					if distance>.01 then enemy:PivotTo(frame+delta.Unit*math.min(distance,4/16)) end
					local amount=math.max(0,damagePerTick-distance*4)
					if amount>0 then Field.hit(source,enemy,amount,0,true) end
					if distance<20/16 and Damage.CanDamage(source,enemy) then Field.dimension(source,enemy) end
				end
				task.wait(.05)
			end
		end)
	elseif id=="KakashiShelter" or id=="KakashiRescue" then
		local dest=victim or source
		local destLife=dest:GetAttribute("LifeId")
		task.spawn(function()
			local endAt=clock()+2
			repeat
				Run.Heartbeat:Wait()
				if not current() or source:GetAttribute("ObitoRealm") or dest:GetAttribute("ObitoRealm") or not Damage.CanAct(dest) or dest:GetAttribute("LifeId")~=destLife or (dest==source and (fighter.root.Position-origin).Magnitude>1) then
					visual("KamuiCancel",source,origin,point,0,now,dest)
					if source:GetAttribute("KakashiGestureAt")==now then source:SetAttribute("KakashiGestureAt",nil) end
					return
				end
			until clock()>=endAt
			if Field.dimension(source,dest) then
				session.pool.mana=math.min(session.pool.maximum,session.pool.mana+150);session.nextPublish=0
			end
		end)
	elseif id=="KakashiEarthWall" or id=="KakashiWaterWall" then raiseWall(source,wallFrame(fighter.root,point),id=="KakashiWaterWall",spell.duration) end
	return true,"Cast"
end
return Service
