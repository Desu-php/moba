--!strict
local Artifact=require(script.Parent.EquipmentEffects)
local GearPrice=require(game.ReplicatedStorage.Shared.Game.EquipmentRules)
local Balance = require(game:GetService("ReplicatedStorage").Shared.Config.BalanceConfig)
local forestCooldown=require(game:GetService("ReplicatedStorage").Shared.Config.JungleConfig).cooldown
local Shared = game.ReplicatedStorage.Shared
local Reach = require(Shared.Combat.AbilityReach)
local Definitions = require(Shared.Abilities.NagatoDefinitions)
local Units = require(Shared.Abilities.WorldUnits)
local Damage = require(script.Parent.DamageService)
local Fighters = require(script.Parent.FighterStateService)
local Progress = require(script.Parent.HeroProgressionService)
local Resource = require(script.Parent.NarutoAbilityService)
local Fire = require(script.Parent.SasukeFireService)
local Stats = require(script.Parent.CharacterStatsService)
local Teams = require(script.Parent.TeamService)
local Structures = require(script.Parent.StructureService)
local Run = game:GetService("RunService")
local Scenery=require(script.Parent.MapScenery)
local ValleyGround = require(script.Parent.ValleyGround)
local Paths=require(script.Parent.NagatoPaths)
local Service = {Visual=Instance.new("BindableEvent")}
local epoch = 0

local function body(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function combatant(model: Model): boolean
	local kind = model:GetAttribute("EntityKind")
	return kind=="Hero" or kind=="Minion" or kind=="Summon"
end

local function enemy(source: Model, model: Model): boolean
	return combatant(model) and not model:FindFirstChildOfClass("ForceField") and Damage.CanDamage(source, model)
end

local function pullTarget(source:Model,target:Model):boolean
	return enemy(source,target) or (target~=source and combatant(target) and Teams.GetId(source)==Teams.GetId(target)
		and not target:FindFirstChildOfClass("ForceField") and not target:GetAttribute("NagatoHidden") and Damage.CanAct(target))
end

local function nearby(center: Vector3, radius: number, visit: (Model, Humanoid, BasePart)->())
	local seen: {[Model]:boolean} = {}
	for _, part in workspace:GetPartBoundsInRadius(center,radius) do
		local model = part:FindFirstAncestorOfClass("Model")
		if not model or seen[model] then continue end
		seen[model] = true
		local root = body(model)
		local hp = model:FindFirstChildOfClass("Humanoid")
		if root and hp and hp.Health>0 and combatant(model) and (root.Position-center).Magnitude<=radius then
			visit(model,hp,root)
		end
	end
end

-- Stuns zero horizontal velocity. Sweep each gravity step against the arena instead.
local function displace(source: Model, model: Model, offset: Vector3)
	local root = body(model)
	if not root or model:GetAttribute("SoulHeld") or offset.Magnitude<.01 then return end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = {source,model}
	params.RespectCanCollide = true
	local hit = workspace:Blockcast(root.CFrame,root.Size*.85,offset,params)
	if hit then offset = offset.Unit*math.max(0,hit.Distance-.1) end
	model:PivotTo(model:GetPivot()+offset)
end

local function visual(id: string, source: Model, position: Vector3, radius: number, duration: number, victim: Model?)
	Service.Visual:Fire({kind="Nagato",id=id,character=source,position=position,radius=radius,duration=duration,victim=victim})
end

function Service.Ready(player: Player): {[string]:number}
	local times = {}
	local model = player.Character
	if model then
		for id in Definitions.Spells do times[id] = (model:GetAttribute("Ready_"..Definitions.cooldownKey(id)) or 0) :: number end
		if model:GetAttribute("RoundId")==player:GetAttribute("NarakaRound") then times.RinneRebirth=(player:GetAttribute("NarakaRebirthReady") or 0) :: number end
	end
	return times
end

function Service.Reset() epoch += 1;Paths.reset();Scenery.RestoreTrees() end
function Service.Start() Paths.start(function(message) Service.Visual:Fire(message) end) end

function Service.TryCast(player: Player, id: string, now: number, target: any, eyeFee: number?): (boolean,string)
	local spell = Definitions.Spells[id]
	local source = player.Character
	local profile = Progress.Get(player)
	local pool = Resource.Get(player)
	local sharedObito=source~=nil and source:GetAttribute("HeroId")=="Obito" and (id=="RinneStatue" or id=="ReceiverStance")
	local sharedMadara=source~=nil and source:GetAttribute("HeroId")=="Madara" and (id=="RinneStatue" or id=="KyuinShield" or id=="KyuinDrain" or id=="KyuinCancel" or id=="ReceiverStance" or id=="ReceiverThrow")
	if not spell or not source or not profile or not pool or (source:GetAttribute("HeroId")~="Nagato" and not sharedObito and not sharedMadara) then return false,"Unavailable" end
	local fighter = Fighters.GetOrCreate(source)
	if not fighter or not Fighters.CanStartAbility(fighter) or ((fighter.castLockUntil or 0)>now and id~="KyuinCancel") then return false,"Busy" end
	local rank = profile.Learned[if sharedMadara then "MadaraEye" elseif sharedObito then "ObitoEye" else spell.line] or 0
	if rank<(spell.minRank or 1) then return false,"Unlearned" end
	local cooldownKey=Definitions.cooldownKey(id)
	local noCooldown = Run:IsStudio() and player:GetAttribute("DeveloperNoCooldown")==true
	local ready=(source:GetAttribute("Ready_"..cooldownKey) or 0) :: number
	if id=="RinneRebirth" and player:GetAttribute("NarakaRound")==source:GetAttribute("RoundId") then ready=(player:GetAttribute("NarakaRebirthReady") or 0) :: number end
	if not noCooldown and ready>now then return false,"Cooldown" end
	-- The owning hero service supplies the eye fee, never the remote payload.
	local cost = Definitions.cost(spell,rank) + (eyeFee or 0)
	cost=GearPrice.price(source,id,cost)
 if pool.pool.mana<cost then return false,"Mana" end
	local point = fighter.root.Position
	local range = Units.toStuds(spell.range)
	local radius = Units.toStuds(spell.radius)
	if id=="KingOfHell" then point-=fighter.root.CFrame.LookVector*Units.toStuds(150) end
	local victim: Model? = nil
	if spell.target=="Enemy" or spell.target=="Ally" then
		if typeof(target)~="Instance" or not (target :: Instance):IsA("Model") then return false,"Target" end
		if spell.target=="Enemy" and not (if id=="BanshoTenin" then pullTarget(source,target) else enemy(source,target)) then return false,"Target" end
		if spell.target=="Ally" and ((target :: Model):GetAttribute("EntityKind")~="Hero" or Teams.GetId(source)~=Teams.GetId(target) or not Damage.CanAct(target)) then return false,"Target" end
		local root = body(target)
		if not root or Reach.distance(target,root.Position-point)>range then return false,"Range" end
		victim = target
	elseif spell.target=="Point" then
		if typeof(target)~="Vector3" or not ((target-point).Magnitude<=range) then return false,"Range" end
		if id=="ShuraCannon" or id=="ReceiverThrow" then
			point=target
		else
			if not ValleyGround.allows(source,target,2) then return false,"Ground" end
			local params = RaycastParams.new()
			params.FilterDescendantsInstances = {source}
			params.RespectCanCollide = true
			local ground = workspace:Raycast(target+Vector3.yAxis*2,-Vector3.yAxis*5,params)
			if not ground or ground.Normal.Y<.5 or (ground.Position-point).Magnitude>range then return false,"Ground" end
			point = ground.Position
		end
	elseif target~=nil then return false,"Malformed" end

	local intelligence = Stats.Get(player).Intelligence
	local round = source:GetAttribute("RoundId")
	local generation = epoch
	local life = source:GetAttribute("LifeId")
	local function alive(): boolean
		return epoch==generation and player.Character==source and source:GetAttribute("RoundId")==round
			and source:GetAttribute("LifeId")==life and Damage.CanAct(source)
	end
	local duration = if id=="KingOfHell" then math.min(7+rank,10) else spell.duration
	local function emit(effect:string,position:Vector3,size:number,seconds:number,other:Model?,caster:Model?)
		visual(effect,caster or source,position,size,seconds,other)
	end
	local function area(center:Vector3,size:number,amount:number)
		nearby(center,size,function(model,hp) if enemy(source,model) then Damage.Apply(source,hp,amount,"Area",true) end end)
	end
	local context={source=source,player=player,root=fighter.root,fighter=fighter,profile=profile,pool=pool,
		id=id,spell=spell,rank=rank,victim=victim,point=point,radius=radius,intelligence=intelligence,
		visual=Service.Visual,alive=alive,enemy=enemy,nearby=nearby,area=area,emit=emit}
	if id=="SoulExtraction" and victim then
		local held=Fighters.GetOrCreate(victim)
		local kind = (victim :: Model):GetAttribute("NagatoVisualKind")
		if not held or held.logic.holdUntil or (victim :: Model):GetAttribute("ChibakuCore") or kind=="RinneBird" or kind=="WarBird" then return false,"Target" end
	end
	local reason=Paths.check(context)
	if reason then return false,reason end
	pool.pool.mana-=cost;pool.nextPublish=0
	source:SetAttribute("Ready_"..cooldownKey,if noCooldown then now else now+forestCooldown(source,now,spell.cd))
	if Artifact.cast(source,id,cost,now,victim) then return true,"Accepted" end
 if not noCooldown and not sharedObito and not sharedMadara and Definitions.isCreatureSummon(id) then
		for other in Definitions.Spells do
			if Definitions.isCreatureSummon(other) and ((id=="RinneStatue") ~= (other=="RinneStatue")) then
				local attr = "Ready_"..Definitions.cooldownKey(other)
				source:SetAttribute(attr, math.max((source:GetAttribute(attr) or 0) :: number, now+Balance.StatueSummonGap))
			end
		end
	end
	if id=="RinneRebirth" then
		player:SetAttribute("NarakaRound",source:GetAttribute("RoundId"));player:SetAttribute("NarakaRebirthReady",if noCooldown then 0 else now+forestCooldown(source,now,spell.cd))
	end
	local gravityLock=if id=="ShinraTensei" or id=="BanshoTenin" then 5 elseif id=="StrongShinra" then 33.6 elseif id=="GreatShinra" then 200.4 else 0
	if gravityLock>0 and not noCooldown then
		for _,related in {"ShinraTensei","StrongShinra","GreatShinra"} do
			source:SetAttribute("Ready_"..related,math.max((source:GetAttribute("Ready_"..related) or 0) :: number,now+forestCooldown(source,now,gravityLock)))
		end
	end
	if id~="SoulMode" and id~="KyuinCancel" then
		source:SetAttribute("NagatoGesture",id)
		source:SetAttribute("NagatoGestureAt",now)
		source:SetAttribute("NagatoGestureUntil",now+(if Definitions.isCreatureSummon(id) then Definitions.SummonRecovery else math.clamp(duration,.65,2.5)))
	end
	if sharedMadara or sharedObito then
		if id~="KyuinCancel" then Service.Visual:Fire({kind="HeroCastAudio",character=source,clip=id}) end
	else
		Service.Visual:Fire({kind="NagatoCastAudio",id=id,character=source,position=fighter.root.Position})
	end
	if Paths.cast(context) then return true,"Cast" end
	local shinra=id=="ShinraTensei" or id=="StrongShinra" or id=="GreatShinra"
	if not shinra then visual(id,source,point,radius,duration,victim) end
	if shinra then
		local strong=id=="StrongShinra"
		local great=id=="GreatShinra"
		local delay=if great then 2 elseif strong then 1.1 else .46
		Fighters.LockCast(fighter,now+(if great then 7.4 elseif strong then 2.1 else .65))
		Fire.Extinguish(point,Units.toStuds(if great then 2500 elseif strong then 700 else 300))
		if great or strong then
			source:SetAttribute("ShinraGuardUntil",now+(if great then 6 else 2.1))
			task.delay(if great then 7.4 else 2.6,function()
				if alive() then fighter.humanoid.Health=math.max(1,fighter.humanoid.Health-fighter.humanoid.MaxHealth*(if great then .4 else .1)) end
			end)
		end
		if great or strong then
			local pin=Instance.new("Attachment");pin.Parent=fighter.root
			local hold=Instance.new("AlignPosition")
			hold.Mode=Enum.PositionAlignmentMode.OneAttachment;hold.Attachment0=pin
			hold.MaxForce=math.max(1,fighter.root.AssemblyMass)*workspace.Gravity*6
			hold.Position=point+Vector3.yAxis*(if great then 8 else 3);hold.MaxVelocity=18;hold.Responsiveness=12;hold.Parent=fighter.root
			local rise=if great then 6 else 1.1
			Fighters.LeaseNetworkOwnership(fighter,now+rise);visual("Ascend",source,point,5,rise,nil)
			task.delay(rise,function() hold:Destroy();pin:Destroy() end)
		end
		task.delay(delay,function()
			if not alive() then return end
			visual(id,source,point,radius,if great then 4 else 1,nil)
			if not great then Scenery.FellTrees(point,Units.toStuds(if strong then 700 else 200),not strong) end
			local speeds:{[Model]:number}={}
			local remaining:{[Model]:number}={}
			local siegeDamage: {[Model]: number} = {}
			local total=if great then 100 elseif strong then 25 else 40
			local period=if great or strong then .04 else .025
			local begin=workspace:GetServerTimeNow()
			for tick=1,total do
				if not alive() then break end
				local reach=if great then Definitions.greatShinraReach(radius,(tick-1)/total) else radius
				if great then
					for _,structure in Structures.GetAll() do
						if Structures.Alive(structure) and ((structure.root.Position-point)*Vector3.new(1,0,1)).Magnitude<=reach then
							local dealt = siegeDamage[structure.model] or 0
							local remaining = Balance.shinraBudget(structure.humanoid.MaxHealth,dealt)
							if remaining>0 then
								local pulse = (500+4*intelligence)/40 * Balance.ShinraStructureScale
								siegeDamage[structure.model] = dealt + Damage.Apply(source,structure.humanoid,pulse,"Pure",false,remaining)
							end
						end
					end
				end
				nearby(point,reach,function(model,hp,root)
					if not enemy(source,model) then return end
					local delta=(root.Position-point)*Vector3.new(1,0,1)
					if great then Damage.Apply(source,hp,(500+4*intelligence)/40,"Pure") end
					if speeds[model]==nil and (great or strong or tick==1) then
						local distance=if great then reach+Definitions.greatShinraReach(radius,0) else Units.toStuds(700)
						speeds[model]=math.min(distance,distance/math.max(delta.Magnitude,.1)*Units.toStuds(10))
						remaining[model]=distance
						local held=Fighters.GetOrCreate(model)
						if held then Fighters.LeaseNetworkOwnership(held,begin+total*period) end
						if not root.Anchored then
							local launch = if great then 47 elseif strong then 36 else 26
							root:ApplyImpulse(Vector3.yAxis*root.AssemblyMass*launch)
						end
						if not great and tick==1 then Damage.Apply(source,hp,if strong then 75*rank+3*intelligence else 15+15*rank+.3*intelligence,"Pure",true) end
					end
					if strong and delta.Magnitude>.01 then displace(source,model,delta.Unit*Units.toStuds(math.max(10,140-5*tick))) end
				end)
				if not strong then
					for model,speed in speeds do
						local root=body(model)
						if not root or not enemy(source,model) or remaining[model]<=0 then continue end
						local delta=(root.Position-point)*Vector3.new(1,0,1)
						local shift=math.min(remaining[model],math.max(Units.toStuds(10),speed*(1-(tick-1)*.025)))
						if delta.Magnitude>.01 then displace(source,model,delta.Unit*shift) end
						remaining[model]-=shift
					end
				end
				task.wait(math.max(0,begin+period*tick-workspace:GetServerTimeNow()))
			end
		end)
	elseif id=="BanshoTenin" and victim then
		local chosen: Model = victim
		Fighters.LockCast(fighter,now+2.5)
		local held=Fighters.GetOrCreate(chosen)
		if held then
			local deadline=now+.5
			require(script.Parent.EquipmentEffects).control(chosen)
			chosen:SetAttribute("BanshoRootUntil",deadline)
			Fighters.SetWalkSpeed(chosen,Fighters.GetWalkSpeed(chosen))
			Fighters.LeaseNetworkOwnership(held,now+2.5)
			task.delay(.5,function()
				if chosen.Parent and chosen:GetAttribute("BanshoRootUntil")==deadline then
					chosen:SetAttribute("BanshoRootUntil",nil)
					Fighters.SetWalkSpeed(chosen,Fighters.GetWalkSpeed(chosen))
				end
			end)
		end
		task.delay(.5,function()
			local root=body(chosen)
			local deadline=now+2.5
			while root and alive() and pullTarget(source,chosen) and workspace:GetServerTimeNow()<deadline do
				local delta=fighter.root.Position-root.Position
				local dt=Run.Heartbeat:Wait()
				if not root.Parent or not alive() or not pullTarget(source,chosen) then break end
				nearby(root.Position,Units.toStuds(100),function(other,_,part)
					if other==source or other==chosen then return end
					local away=(part.Position-root.Position)*Vector3.new(1,0,1)
					if away.Magnitude>.01 then displace(chosen,other,away.Unit*math.min(Units.toStuds(50),Units.toStuds(500)*dt)) end
				end)
				local distance=Reach.distance(chosen,delta)
				if distance<130/16 then
					Paths.afterPull(context,chosen)
					if fighter.castLockUntil==now+2.5 then Fighters.LockCast(fighter,0) end
					break
				end
				displace(source,chosen,delta.Unit*math.min(75*dt,distance-3.5))
			end
		end)
	elseif id=="SoulExtraction" and victim then
		local chosen = victim
		local held = Fighters.GetOrCreate(chosen)
		if held then
			source:SetAttribute("SoulChannelUntil",now+spell.duration)
			Fighters.LockCast(fighter,now+spell.duration)
			local release = Fighters.HoldForChannel(held, now+spell.duration)
			task.delay(spell.duration + .25, release)
			Paths.soulCombo(context,chosen)
			task.spawn(function()
				for tick=1,40 do
					local delayUntilTick=now+tick*.1-workspace:GetServerTimeNow()
					if delayUntilTick>0 then task.wait(delayUntilTick) end
					local sleep = fighter.sleep
					if not alive() or fighter.logic.mode=="Stunned" or (sleep and sleep.active)
						or held.logic.holdUntil~=now+spell.duration or source:GetAttribute("SoulChannelUntil")~=now+spell.duration or not enemy(source,chosen) then break end
					local hp = held.humanoid
					Damage.Apply(source,hp,hp.MaxHealth*.001*rank,"Fixed")
					if hp.Health>0 and hp.Health<hp.MaxHealth*.2 then Damage.Apply(source,hp,hp.Health,"Fixed") end
					if hp.Health<=0 then break end
				end
				release()
				if source.Parent and source:GetAttribute("SoulChannelUntil")==now+spell.duration then source:SetAttribute("SoulChannelUntil",0) end
				if alive() and fighter.castLockUntil==now+spell.duration then Fighters.LockCast(fighter,0) end
			end)
		end
	elseif id=="KingOfHell" then
		source:SetAttribute("NarakaPosition",point)
		source:SetAttribute("NarakaUntil",now+duration)
		task.spawn(function()
			for tick=1,duration do
				task.wait(1)
				if not alive() then return end
				nearby(point,radius,function(model,hp)
					if Teams.GetId(model)==Teams.GetId(source) and Damage.CanAct(model) and ((model:GetPivot().Position-point)*Vector3.new(1,0,1)).Magnitude<=Units.toStuds(50) then
						hp.Health=math.min(hp.MaxHealth,hp.Health+20*require(game.ReplicatedStorage.Shared.Game.EquipmentRules).healing(model,workspace:GetServerTimeNow())*(if rank==5 then 3 elseif rank>=3 then 2 else 1))
					elseif tick%2==0 and model:GetAttribute("EntityKind")=="Hero" and enemy(source,model) and hp.Health<hp.MaxHealth*.2 then
						visual("NarakaJudge",source,point,0,.8,model)
						Damage.Apply(source,hp,hp.Health,"Fixed")
					end
				end)
			end
		end)
	elseif id=="NagatoChibaku" then
		local finish=now+duration
		source:SetAttribute("ChibakuUntil",finish)
		Fighters.LockCast(fighter,finish)
		task.spawn(function()
			local flat=Vector3.new(1,0,1)
			local height=Definitions.ChibakuHeight
			local lifted:{[Model]:{root:BasePart,base:number,dropFrom:number?,goal:Vector3,pin:Attachment,hold:AlignPosition,life:any}}={}
			local slowed:{[Model]:boolean}={}
			local nextScan=now+2.3
			local core: Model? = nil
			local coreHP: Humanoid? = nil
			local function unitsInColumn(visit:(Model,Humanoid,BasePart,number)->())
				local seen:{[Model]:boolean}={}
				for _,p in workspace:GetPartBoundsInBox(CFrame.new(point+Vector3.yAxis*height*.5),Vector3.new(radius*2,height+64,radius*2)) do
					local model=p:FindFirstAncestorOfClass("Model")
					if not model or seen[model] then continue end
					seen[model]=true
					local root=body(model)
					local hp=model:FindFirstChildOfClass("Humanoid")
					if root and hp and enemy(source,model) then
						local distance=((root.Position-point)*flat).Magnitude
						if distance<=radius then visit(model,hp,root,distance) end
					end
				end
			end
			local function release(model:Model)
				local state=lifted[model]
				state.hold:Destroy();state.pin:Destroy()
				if state.root.Parent and model:GetAttribute("LifeId")==state.life and state.root.Anchored then
					model:PivotTo(model:GetPivot()+Vector3.yAxis*(state.base-state.root.Position.Y))
				end
				lifted[model]=nil
			end
			while alive() and source:GetAttribute("ChibakuUntil")==finish do
				local dt=Run.Heartbeat:Wait()
				local time=workspace:GetServerTimeNow()
				local age=time-now
				if age>=duration or not alive() then break end
				if coreHP and (not coreHP.Parent or coreHP.Health<=0) then break end
				if core and age>=8 then core:PivotTo(CFrame.new(point+Vector3.yAxis*height*math.clamp(duration-age,0,1))) end
				if time>=nextScan then
					if not core then
						local m=Instance.new("Model")
						m.Name="ChibakuCore";m:SetAttribute("ChibakuCore",true)
						m:SetAttribute("EntityKind","Summon")
						m:SetAttribute("AutonomousSummon",true)
						m:SetAttribute("RoundId",round)
						m:SetAttribute("TeamId",Teams.GetId(source))
						local part=Instance.new("Part")
						part.Name="HumanoidRootPart";part.Anchored=true;part.CanCollide=false
						part.Size=Vector3.one*4;part.Shape=Enum.PartType.Ball;part.Color=Color3.fromRGB(43,38,37)
						part.Position=point+Vector3.yAxis*height;part.Parent=m;m.PrimaryPart=part
						local hp=Instance.new("Humanoid")
						hp.RequiresNeck=false;hp.MaxHealth=600;hp.Health=600;hp.Parent=m
						core=m;coreHP=hp;m.Parent=workspace
						Fighters.GetOrCreate(m)
					end
					nextScan=time+.08
					unitsInColumn(function(model,_,root,distance)
						if distance<=Units.toStuds(500) then
							model:SetAttribute("ChibakuSlowUntil",time+.2)
							if not slowed[model] then Fighters.GetOrCreate(model);slowed[model]=true end
							Fighters.SetWalkSpeed(model,Fighters.GetWalkSpeed(model))
						end
						if age>7 or lifted[model] then return end
						local pin=Instance.new("Attachment");pin.Parent=root
						local hold=Instance.new("AlignPosition")
						hold.Mode=Enum.PositionAlignmentMode.OneAttachment;hold.Attachment0=pin
						hold.ApplyAtCenterOfMass=true;hold.Responsiveness=100;hold.MaxForce=1e8
						hold.MaxVelocity=150;hold.Position=root.Position;hold.Parent=root
						local f=Fighters.GetOrCreate(model)
						if f then Fighters.LeaseNetworkOwnership(f,finish) end
						lifted[model]={root=root,base=root.Position.Y,dropFrom=nil,goal=root.Position,pin=pin,hold=hold,life=model:GetAttribute("LifeId")}
					end)
				end
				for model,state in lifted do
					if not state.root.Parent or model:GetAttribute("LifeId")~=state.life or not enemy(source,model) then release(model);continue end
					local goal=state.goal
					if age<=7 and ((state.root.Position-point)*flat).Magnitude>radius then
						state.hold.Enabled=false
						state.goal=state.root.Position
						continue
					end
					state.hold.Enabled=true
					if age<=7 then
						goal+=(point-goal)*flat*(1-.98^(dt*100))
						goal+=Vector3.yAxis*(point.Y+height-goal.Y)*(1-.995^(dt*100))
					elseif age>=8 then
						local top=state.dropFrom or goal.Y
						state.dropFrom=top
						goal=Vector3.new(goal.X,state.base+(top-state.base)*math.clamp(duration-age,0,1),goal.Z)
					end
					state.goal=goal;state.hold.Position=goal
					if state.root.Anchored then model:PivotTo(model:GetPivot()+(goal-state.root.Position)) end
				end
			end
			local impact=alive() and coreHP~=nil and coreHP.Health>0 and source:GetAttribute("ChibakuUntil")==finish and workspace:GetServerTimeNow()>=finish
			if core then core:Destroy() end
			for model in lifted do release(model) end
			if source:GetAttribute("ChibakuUntil")==finish then source:SetAttribute("ChibakuUntil",nil) end
			if fighter.castLockUntil==finish then Fighters.LockCast(fighter,0) end
			if impact then
				fighter.humanoid.Health=math.max(1,fighter.humanoid.Health-fighter.humanoid.MaxHealth*.2)
				visual("ChibakuImpact",source,point,radius,.55,nil)
				unitsInColumn(function(_,hp) Damage.Apply(source,hp,480+4*Stats.Get(player).Intelligence,"Pure",true) end)
			end
		end)
	end
	return true,"Cast"
end
return Service
