--!strict
local Artifact=require(script.Parent.EquipmentEffects)
local GearPrice=require(game.ReplicatedStorage.Shared.Game.EquipmentRules)
local forestCooldown=require(game:GetService("ReplicatedStorage").Shared.Config.JungleConfig).cooldown
local Shared=game.ReplicatedStorage.Shared
local Reach=require(Shared.Combat.AbilityReach)
local Structures=require(Shared.Game.StructureRules)
local D=require(Shared.Abilities.ObitoDefinitions)
local Kit=require(Shared.Abilities.SimpleAbilityKit)
local Units=require(Shared.Abilities.WorldUnits)
local Fighters=require(script.Parent.FighterStateService)
local Combat=require(script.Parent.CombatService)
local Damage=require(script.Parent.DamageService)
local Field=require(script.Parent.KakashiField)
local SummonTiming=require(Shared.Abilities.NagatoDefinitions)
local Fire=require(script.Parent.SasukeFireService)
local Nagato=require(script.Parent.NagatoAbilityService)
local Stats=require(script.Parent.CharacterStatsService)
local Progress=require(script.Parent.HeroProgressionService)
local Resources=require(script.Parent.NarutoAbilityService)
local Teams=require(script.Parent.TeamService)
local Displace=require(script.Parent.AbilityDisplacementService)
local Run=game:GetService("RunService")
local Players=game:GetService("Players")
local Sight=require(Shared.Combat.TeamSight)
local Landing=require(Shared.Combat.ObitoKamuiLanding)
local Room=require(script.Parent.ObitoKamuiRoom)
local Phase=require(script.Parent.ObitoPhaseBody)
local random=Random.new()
local Service={Visual=Instance.new("BindableEvent")}
local active:{[Model]:any}={}
local function clock():number return workspace:GetServerTimeNow() end
local function visible(id:string,source:Model,from:Vector3,to:Vector3,duration:number,victim:Model?)
	Service.Visual:Fire({kind="Obito",id=id,character=source,origin=from,position=to,duration=duration,victim=victim,at=clock()})
end
local function pose(source:Model,name:string,started:number,duration:number)
	source:SetAttribute("ObitoClipAt",started)
	source:SetAttribute("ObitoClipUntil",started+duration)
	source:SetAttribute("ObitoClip",name)
end
local function stopPose(source:Model,started:number?)
	if started and source:GetAttribute("ObitoClipAt")~=started then return end
	source:SetAttribute("ObitoClip",nil)
	source:SetAttribute("ObitoClipUntil",nil)
	source:SetAttribute("ObitoClipAt",nil)
end
local function leave(s:any, destination:CFrame?)
	local model=s.model
	local entry=s.entry
	if not entry then return end
	s.entry=nil
	s.exitDimension=nil
	local humanoid=model:FindFirstChildOfClass("Humanoid")
	if model.Parent and humanoid and humanoid.Health>0 and model:GetAttribute("LifeId")==s.life
		and model:GetAttribute("RoundId")==s.round and s.player.Character==model then
		local landing=destination
		if not landing then
			local ground=Room.landing(model,entry.Position,nil)
			landing=if ground then CFrame.new(ground)*entry.Rotation else entry
		end
		model:PivotTo(landing :: CFrame)
		local root=model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then root.AssemblyLinearVelocity=Vector3.zero;root.AssemblyAngularVelocity=Vector3.zero end
		visible("ObitoTravel",model,landing.Position,landing.Position,.5,model)
	end
	model:SetAttribute("ObitoDimension",nil)
	model:SetAttribute("ObitoKamuiEntry",nil)
	model:SetAttribute("ObitoKamuiFacing",nil)
	model:SetAttribute("ObitoRealm",nil)
	s.releaseRoom()
	s.releaseRoom=nil
end
local function realmExit(target:Model): (()->())?
	local state=active[target]
	return if state and state.exitDimension then state.exitDimension else Room.guestExit(target)
end
local function endPhase(s:any, relocate:boolean)
	if s.phase then s.phase.finish(relocate);s.phase=nil end
end
local function clear(model:Model)
	local s=active[model]
	active[model]=nil
	if s then
		if s.stopCapture then s.stopCapture() end
		if s.fire then Fire.Cancel(s,clock()) end
		endPhase(s,s.model:GetAttribute("LifeId")==s.life and s.model:GetAttribute("RoundId")==s.round and s.player.Character==model)
		leave(s,nil)
		for _,release in table.clone(s.guests) do release() end
	end
	if model.Parent then
		stopPose(model,nil)
		model:SetAttribute("ObitoPhase",nil)
		model:SetAttribute("ObitoEye",nil)
		model:SetAttribute("ObitoMangekyo",nil)
	end
end
local function current(s:any):boolean
	return active[s.model]==s and s.player.Character==s.model and s.model:GetAttribute("LifeId")==s.life
		and s.model:GetAttribute("RoundId")==s.round and Damage.CanAct(s.model)
end
local function session(player:Player,model:Model):any
	local state=active[model]
	if not state then
		state={model=model,player=player,life=model:GetAttribute("LifeId"),round=model:GetAttribute("RoundId"),pendingUntil=0,passiveAt=0,guests={}}
		active[model]=state
	end
	return state
end
local function slow(target:Model)
	local untilAt=clock()+6
	target:SetAttribute("ObitoWoodSlowUntil",untilAt);Fighters.RefreshWalkSpeed(target)
	task.delay(6,function()
		if target.Parent and target:GetAttribute("ObitoWoodSlowUntil")==untilAt then
			target:SetAttribute("ObitoWoodSlowUntil",nil);Fighters.RefreshWalkSpeed(target)
		end
	end)
end
local function capture(s:any,fighter:Fighters.Fighter,held:Fighters.Fighter,now:number,duration:number,strength:number)
	local source,victim=fighter.character,held.character
	local origin,point=fighter.root.Position,held.root.Position
	local deadline=now+duration
	local release=Fighters.HoldForChannel(held,deadline)
	local connections:{RBXScriptConnection}={}
	local function stop()
		for _,connection in connections do connection:Disconnect() end
		release()
		if s.stopCapture~=stop then return end
		s.stopCapture=nil
		source:SetAttribute("ObitoChannelUntil",nil)
		stopPose(source,now)
		visible("ObitoCaptureEnd",source,origin,point,0,victim)
	end
	s.stopCapture=stop
	source:SetAttribute("ObitoChannelUntil",deadline)
	pose(source,"CastHold",now,duration)
	visible("ObitoCapture",source,origin,point,duration,victim)
	table.insert(connections,held.humanoid.Died:Connect(stop))
	table.insert(connections,fighter.humanoid.Died:Connect(stop))
	local ticks=0
	table.insert(connections,Run.Heartbeat:Connect(function()
		if not current(s) or held.releaseHold~=release or not Damage.CanDamage(source,victim)
			or fighter.logic.mode=="Stunned" or (fighter.sleep and fighter.sleep.active)
			or (fighter.root.Position-origin).Magnitude>.25 then stop();return end
		local at=clock()
		local due=math.min(math.floor((at-now)*10),math.round(duration*10))
		while ticks<due and held.humanoid.Health>0 do
			ticks+=1
			Field.hit(source,victim,.15*strength,0)
		end
		if at>=deadline or held.humanoid.Health<=0 then stop() end
	end))
end
local function attackable(target:Model):boolean
	local kind=target:GetAttribute("EntityKind")
	return kind=="Hero" or kind=="Minion" or kind=="Summon"
end
-- Sweep each projectile through the units and terrain it actually passes.
local function projectile(s:any,id:string,origin:Vector3,dir:Vector3,range:number,radius:number,speed:number,hit:(Model,number)->())
	local finish=origin+dir*range
	local params=RaycastParams.new()
	local excluded:{Instance}={s.model}
	for model in Fighters.GetAll() do table.insert(excluded,model) end
	params.FilterDescendantsInstances=excluded;params.RespectCanCollide=true
	local wall=workspace:Raycast(origin,finish-origin,params)
	if wall then range=wall.Distance;finish=wall.Position end
	visible(id,s.model,origin,finish,range/speed,nil)
	task.spawn(function()
		local travelled=0
		while travelled<range and current(s) do
			local dt=Run.Heartbeat:Wait()
			if not current(s) then return end
			local step=math.min(range-travelled,speed*dt)
			local start=origin+dir*travelled
			local best:Model?=nil
			local nearest=math.huge
			for _,target in Field.near(s.model,start+dir*(step/2),step/2+radius) do
				local delta=target:GetPivot().Position-start
				local along=math.clamp(delta:Dot(dir),0,step)
				if (delta-dir*along).Magnitude<=radius and along<nearest then best=target;nearest=along end
			end
			if best then
				if id=="ObitoWood" then visible("ObitoWoodImpact",s.model,start,best:GetPivot().Position,.58,best) end
				hit(best,travelled+nearest)
				return
			end
			travelled+=step
		end
	end)
end
-- Each chain advances 40 WC units every .04 s. A unit cast follows only its
-- chosen victim. A point cast bends back toward the central axis and can collide.
local function chain(s:any,origin:Vector3,forward:Vector3,angle:number,target:Model?,agi:number)
	local pos=origin
	local steps=if target then 55 else 30
	task.spawn(function()
		for tick=1,steps do
			if not current(s) or (target and not Damage.CanDamage(s.model,target :: Model)) then return end
			local direction=CFrame.fromAxisAngle(Vector3.yAxis,math.rad(angle)):VectorToWorldSpace(forward)
			if target then
				local delta=(target :: Model):GetPivot().Position-pos
				if delta.Magnitude>.001 then direction=delta.Unit end
			end
			local nextPos=pos+direction*Units.toStuds(40)
			if tick%4==1 then
				visible("ObitoChains",s.model,pos,pos+direction*Units.toStuds(160),.16,nil)
			end
			pos=nextPos
			local victims:{Model}=if target then {target :: Model} else Field.near(s.model,pos,Units.toStuds(50))
			for _,victim in victims do
				local radius=if target then 60 else 50
				if Reach.distance(target,victim:GetPivot().Position-pos)<=Units.toStuds(radius) then
					Field.hit(s.model,victim,(if target then 200 else 250)+2*agi,4)
					return
				end
			end
			angle-=math.sign(angle)*math.min(4,math.abs(angle))
			task.wait(.04)
		end
	end)
end
function Service.Capture(_p:Player,m:Model):any
	local s=active[m]
	if not s then return nil end
	return {eye=m:GetAttribute("ObitoEye"),advanced=m:GetAttribute("ObitoMangekyo"),passiveAt=s.passiveAt}
end
function Service.Resume(player:Player,f:Fighters.Fighter,saved:any)
	local s=session(player,f.character)
	s.passiveAt=saved.passiveAt
	f.character:SetAttribute("ObitoEye",saved.eye)
	f.character:SetAttribute("ObitoMangekyo",saved.advanced)
end
function Service.Ready(player:Player):{[string]:number}
	local ready:{[string]:number}={}
	local model=player.Character
	if model then for id in D.Spells do ready[id]=(model:GetAttribute("Ready_"..D.cooldownKey(id)) or 0) :: number end end
	return ready
end
function Service.Reset()
	for model in table.clone(active) do clear(model) end
end
function Service.Start()
	Combat.SetHeroHandlers("Obito",function(fighter,target)
		local owner=Players:GetPlayerFromCharacter(fighter.character)
		if not owner then return false end
		local s=session(owner,fighter.character)
		if not current(s) or not Damage.CanDamage(s.model,target) then return false end
		local profile=Progress.Get(s.player)
		if not profile then return false end
		local stats=Stats.Get(s.player)
		if s.model:GetAttribute("ObitoEye") then Field.eyeStrike(s.model,fighter.root,target,stats.Agility,profile.Learned.ObitoEye or 0) end
		local wood=profile.Learned.ObitoWood or 0
		local strike=fighter.logic.attackSerial
		if not Structures.isStructure(target:GetAttribute("EntityKind")) and not s.model:GetAttribute("ObitoPhase") and wood>0 and
			clock()>=s.passiveAt and s.woodStrike~=strike then
			s.woodStrike=strike
			if D.woodProc(wood,random:NextNumber(1,100)) then
				s.passiveAt=clock()+5
				visible("ObitoWoodProc",s.model,fighter.root.Position,target:GetPivot().Position,.65,target)
				local targetLife=target:GetAttribute("LifeId")
				task.delay(.2,function()
					if current(s) and target:GetAttribute("LifeId")==targetLife and Damage.CanDamage(s.model,target) then
						Field.hit(s.model,target,D.woodProcDamage(wood,stats.Strength),0)
					end
				end)
			end
		end
		return false
	end,function(fighter)
		local m=fighter.character
		return not m:GetAttribute("ObitoPhase")
			and ((m:GetAttribute("ObitoChannelUntil") or 0) :: number)<=clock()
	end)
	Damage.RegisterGlobalIncoming("ObitoBarrier",function(target,amount,kind)
		if ((target:GetAttribute("ObitoBarrierUntil") or 0) :: number)<=clock() or kind=="Pure" then return amount end
		if not Damage.IsMagical(kind) then return amount/(1+.06*150) end
		return amount*.2
	end)
	Run.Heartbeat:Connect(function(dt)
		for model,s in active do
			if not current(s) then clear(model);continue end
			if s.fire then
				local started=s.fire.at
				Fire.UpdateCast(s,clock())
				if not s.fire then stopPose(model,started) end
			end
			if not model:GetAttribute("ObitoEye") then
				endPhase(s,true)
				if s.entry then leave(s,nil);model:SetAttribute("ObitoMangekyo",nil) end
				continue
			end
			local pool=Resources.Get(s.player)
			if not pool then clear(model);continue end
			local profile=Progress.Get(s.player)
			local rank=if profile then profile.Learned.ObitoEye or 0 else 0
			local advanced=D.eyeAction(rank)=="ObitoMangekyo"
			if profile and advanced~=(model:GetAttribute("ObitoMangekyo")==true) then
				model:SetAttribute("ObitoMangekyo",if advanced then true else nil)
			end
			local rate=if model:GetAttribute("Arena") then 0 elseif model:GetAttribute("ObitoMangekyo") then 12 else 10
			if s.phase then
				s.phase.step()
				if clock()>=(s.cleanseAt or 0) then
					s.cleanseAt=clock()+.01
					local f=Fighters.Get(model)
					if f and f.logic.mode=="Stunned" and not f.logic.holdUntil then
						f.logic.stunUntil=clock();Fighters.Update(f,clock())
					end
				end
				rate+=4+pool.pool.maximum*(if rank>=4 then .032 else .04)
			end
			pool.pool.mana=math.max(0,pool.pool.mana-dt*rate)
			if pool.pool.mana<=D.ChakraReserve and (rate>0 or s.entry) then
				leave(s,nil)
				endPhase(s,true)
				model:SetAttribute("ObitoEye",nil)
				model:SetAttribute("ObitoMangekyo",nil)
				pool.nextPublish=0
			end
		end
	end)
end
function Service.TryCast(player:Player,id:string,now:number,value:any):(boolean,string)
	local source=player.Character
	local pool=Resources.Get(player)
	local profile=Progress.Get(player)
	local spell=D.Spells[id]
	if not source or not pool or not profile or not spell or source:GetAttribute("HeroId")~="Obito" then return false,"Unavailable" end
	local eyeToggle=id=="ObitoEye" or id=="ObitoMangekyo"
	if eyeToggle then
		local available=D.eyeAction(profile.Learned.ObitoEye or 0)
		if id=="ObitoMangekyo" and id~=available then return false,"Unlearned" end
		id=available
		spell=D.Spells[id]
	end
	local fighter=Fighters.GetOrCreate(source)
	if not fighter or not Fighters.CanStartAbility(fighter)
		or (fighter.castLockUntil or 0)>now or ((source:GetAttribute("ObitoChannelUntil") or 0) :: number)>now then return false,"Busy" end
	local eye=source:GetAttribute("ObitoEye")==true
	local phased=source:GetAttribute("ObitoPhase")==true
	local away=source:GetAttribute("ObitoDimension")==true
	local rank=profile.Learned[spell.line] or 0
	if rank<1 then return false,"Unlearned" end
	local opening=if phased then nil else Kit.eyeActivation("Obito",id,rank,eye)
	local advanced=source:GetAttribute("ObitoMangekyo")==true or (opening~=nil and opening.mode==2)
	local gate=D.gate(id,eye or opening~=nil,phased,away,advanced,source:GetAttribute("ObitoRealm")~=nil)
	if gate then return false,gate end
	local s=session(player,source)
	if s.fire or s.stopCapture then return false,"Busy" end
	local noCD=Run:IsStudio() and player:GetAttribute("DeveloperNoCooldown")==true
	if opening and not noCD and ((source:GetAttribute("Ready_"..opening.key) or 0) :: number)>now then return false,"Cooldown" end
	local function commitEye()
		if not opening then return end
		source:SetAttribute("ObitoMangekyo",if opening.mode==2 then true else nil)
		source:SetAttribute("ObitoEye",true)
		source:SetAttribute("Ready_"..opening.key,if noCD then now else now+forestCooldown(source,now,opening.cd))
	end
	local eyeFee=if opening and not source:GetAttribute("Arena") then opening.mana else 0
	if id=="RinneStatue" or id=="ReceiverStance" then
		local ok,reason=Nagato.TryCast(player,id,now,value,eyeFee)
		if ok then
			commitEye()
			if id=="RinneStatue" then pose(source,"CastSummon",now,SummonTiming.SummonContact)
			else pose(source,"CastSeal",now,.2) end
		end
		return ok,reason
	end
	local key="Ready_"..D.cooldownKey(id)
	if not noCD and ((source:GetAttribute(key) or 0) :: number)>now then return false,"Cooldown" end
	if id=="ObitoDimension" and away then return false,"Target" end
	local cancel=(eyeToggle and eye) or (id=="ObitoPhase" and phased)
	local cost=if cancel then 0 else D.cost(id,rank,pool.pool.maximum)+eyeFee
	cost=GearPrice.price(source,id,cost)
 if id=="ObitoDimension" and pool.pool.mana-cost<=D.ChakraReserve then return false,"Mana" end
	if pool.pool.mana<cost then return false,"Mana" end
	local origin=fighter.root.Position
	local point=origin
	local target:Model?=nil
	if spell.target=="Self" then
		if value~=nil then return false,"Target" end
	elseif typeof(value)=="Vector3" and (spell.target=="Point" or spell.target=="Either") then point=value
	elseif typeof(value)=="Instance" and (value :: Instance):IsA("Model") and spell.target~="Point" then
		target=value :: Model
		if id=="ObitoVortex" and (target==source or (away and not realmExit(target))) then return false,"Target" end
		if not attackable(target) or not Damage.CanAct(target) or (id~="ObitoTravel" and target:GetAttribute("ObitoRealm")~=source:GetAttribute("ObitoRealm")) or target:GetAttribute("ObitoPhase") or target:FindFirstChildOfClass("ForceField") then return false,"Target" end
		local ally=Teams.GetId(value)==Teams.GetId(source)
		if spell.target=="Ally" then
			if not ally then return false,"Target" end
		elseif id=="ObitoTravel" then
			if not Damage.CanArriveAtEnemy(source,value) then return false,"Target" end
		elseif not (spell.target=="Unit" and ally) and not Damage.CanDamage(source,value) then return false,"Target" end
		point=target:GetPivot().Position
	else return false,"Target" end
	local reach=D.castRange(id,target~=nil)
	if id~="ObitoTravel" and not (Reach.distance(target,point-origin)<=Units.toStuds(reach)) then return false,"Range" end
	local held=if id=="ObitoCapture" and target then Fighters.GetOrCreate(target) else nil
	if id=="ObitoCapture" and (not held or held.logic.holdUntil) then return false,"Target" end
	if id=="ObitoWood" then
		local params=RaycastParams.new()
		local excluded:{Instance}={source}
		for model in Fighters.GetAll() do table.insert(excluded,model) end
		params.FilterDescendantsInstances=excluded
		params.RespectCanCollide=true
		local ground=workspace:Raycast(point+Vector3.yAxis*2,-Vector3.yAxis*4,params)
		if not ground or ground.Normal.Y<.5 then return false,"Ground" end
		point=ground.Position
	end
	local destination:Vector3?=nil
	if id=="ObitoTravel" then
		if target and not Sight.canSpot(source,target,true) then return false,"OutOfSight" end
		if not s.entry or pool.pool.mana<=D.ChakraReserve then return false,"Mana" end
		destination=Landing.resolve(source,point,target)
		if not destination then return false,"Ground" end
	end
	if id=="ObitoPhase" and not phased then
		local phase=Phase.begin(source)
		if not phase then return false,"Ground" end
		s.phase=phase
	end
	pool.pool.mana-=cost;pool.nextPublish=0
	commitEye()
	local cd=if id=="ObitoPhase" and not phased then .4 else spell.cd
	source:SetAttribute(key,if noCD then now else now+forestCooldown(source,now,cd))
	if Artifact.cast(source,id,cost,now,target) then return true,"Accepted" end
 local stats=Stats.Get(player)
	local agility,strength=stats.Agility,stats.Strength
	local delta=(point-origin)*Vector3.new(1,0,1)
	local dir=if delta.Magnitude>.01 then delta.Unit else fighter.root.CFrame.LookVector
	local function channel(seconds:number,finish:()->())
		source:SetAttribute("ObitoChannelUntil",now+seconds)
		task.delay(seconds,function()
			if current(s) and (fighter.root.Position-origin).Magnitude<1.5 and fighter.logic.mode~="Stunned" and not (fighter.sleep and fighter.sleep.active) then finish() end
		end)
	end
	local clip=id
	if eyeToggle then
		source:SetAttribute("ObitoMangekyo",if not eye and id=="ObitoMangekyo" then true else nil)
		source:SetAttribute("ObitoEye",if eye then nil else true)
		pose(source,if id=="ObitoMangekyo" then "CastMangekyo" else "CastEye",now,.16)
	elseif id=="ObitoIllusion" and target then
		Field.illusion(target,now);pose(source,"CastIllusion",now,.18)
	elseif id=="ObitoPhase" then
		if phased then endPhase(s,true) end
		pose(source,"CastKamui",now,.2)
		s.cleanseAt=now
	elseif id=="ObitoDimension" then
		pose(source,"CastKamui",now,1);visible(id,source,origin,origin,1,source)
		channel(1,function()
			if not source:GetAttribute("ObitoMangekyo") or pool.pool.mana<=D.ChakraReserve or source:GetAttribute("ObitoRealm") then return end
			s.entry=source:GetPivot()
			s.exitDimension=function() leave(s,nil) end
			local spawn,release=Room.acquire(source)
			s.releaseRoom=release
			source:SetAttribute("ObitoRealm",Room.id(source))
			source:SetAttribute("ObitoKamuiEntry",s.entry.Position)
			source:SetAttribute("ObitoKamuiFacing",s.entry.LookVector)
			fighter.root.AssemblyLinearVelocity=Vector3.zero
			source:PivotTo(spawn*s.entry.Rotation)
			source:SetAttribute("ObitoDimension",true)
		end)
	elseif id=="ObitoVortex" and target then
		local victim:Model=target
		local returnVictim=realmExit(victim)
		local realm=source:GetAttribute("ObitoRealm")
		pose(source,"CastKamui",now,1);visible(id,source,origin,point,1,victim)
		channel(1,function()
			if not Damage.CanAct(victim) or source:GetAttribute("ObitoRealm")~=realm or victim:GetAttribute("ObitoRealm")~=realm or victim:GetAttribute("ObitoPhase")
				or victim==source or Reach.distance(victim,victim:GetPivot().Position-fighter.root.Position)>210/16 then return end
			if realm then
				if returnVictim and realmExit(victim)==returnVictim then returnVictim() end
			else
				s.guests[victim]=Room.sendGuest(source,victim,12,function() s.guests[victim]=nil end)
			end
		end)
	elseif id=="ObitoTravel" and destination then
		local victim:Model?=target
		pose(source,"CastKamui",now,.2)
		local facing=s.entry.LookVector
		leave(s,CFrame.lookAlong(destination,facing))
		source:SetAttribute("Ready_ObitoDimension",if noCD then now else now+forestCooldown(source,now,spell.cd))
		if victim and Damage.CanDamage(source,victim) then
			source:SetAttribute("ObitoChannelUntil",clock()+.5)
			Field.root(source,.5,true)
			task.delay(.5,function()
				if not current(s) or not Damage.CanDamage(source,victim :: Model) then return end
				Field.hit(source,victim :: Model,100+3*strength,0,false,true)
				Displace.Begin(source,victim :: Model,clock(),.375,.375,20,20,.025,function() return current(s) and Damage.CanDamage(source,victim :: Model) end)
			end)
		end
	elseif id=="ObitoFire" then
		if source:GetAttribute("ObitoMangekyo") and ((source:GetAttribute("Ready_ObitoTravel") or 0) :: number)<=now then
			clip="ObitoRanbu"
			pose(source,"CastRanbu",now,3)
			source:SetAttribute("ObitoChannelUntil",now+3)
			visible("ObitoRanbu",source,origin,origin+dir*Units.toStuds(1725),3,nil)
			task.spawn(function()
				local hit:{[Model]:boolean}={}
				local tick=0
				while tick<75 and current(s) do
					Run.Heartbeat:Wait()
					local due=math.min(75,math.floor((clock()-now)/.04))
					if due<=tick then continue end
					if not current(s) or fighter.logic.mode=="Stunned" then break end
					local steps=math.min(due-tick,math.max(0,math.floor(pool.pool.mana-9)))
					if steps==0 then break end
					pool.pool.mana-=steps
					tick+=steps
					-- The first flame is laid on tick 3, then every fifth tick.
					if tick>=3 then
						local node=3+5*math.floor((tick-3)/5)
						local reach=Units.toStuds(23*node)
						local radius=Units.toStuds(350)
						for _,victim in Field.near(source,origin+dir*reach/2,reach/2+radius) do
							local offset=victim:GetPivot().Position-origin
							local nearest=math.clamp(math.round((offset:Dot(dir)*16/23-3)/5),0,(node-3)/5)
							if not hit[victim] and (offset-dir*Units.toStuds(23*(3+5*nearest))).Magnitude<=radius then
								hit[victim]=true
								Field.hit(source,victim,45+60*rank+3*agility,0)
							end
						end
					end
				end
				stopPose(source,now)
				if source:GetAttribute("ObitoChannelUntil")==now+3 then source:SetAttribute("ObitoChannelUntil",nil) end
			end)
		else
			Fire.Cast(s,"SasukeFireball",point,rank,agility,now)
			pose(source,"CastFire",now,s.pendingUntil-now)
		end
	elseif id=="ObitoBarrier" or id=="ObitoGuardSelf" then
		local ward=target or source
		local duration=5+rank
		local deadline=now+duration
		local protected=Fighters.GetOrCreate(ward)
		if protected then Fighters.StunSpell(protected,duration) end
		ward:SetAttribute("ObitoBarrierUntil",deadline);pose(source,"CastFireWard",now,.24)
		visible("ObitoBarrier",source,origin,ward:GetPivot().Position,duration,ward)
		task.spawn(function()
			local previous=now
			while previous<deadline do
				task.wait(.04)
				if not current(s) or not Damage.CanAct(ward) or ward:GetAttribute("ObitoBarrierUntil")~=deadline then break end
				local at=math.min(clock(),deadline)
				if not source:GetAttribute("ObitoPhase") then
					for _,enemy in Field.near(source,ward:GetPivot().Position,220/16) do Field.hit(source,enemy,(20*rank+agility)*(at-previous),0) end
				end
				previous=at
			end
			if ward.Parent and ward:GetAttribute("ObitoBarrierUntil")==deadline then ward:SetAttribute("ObitoBarrierUntil",nil) end
		end)
	elseif id=="ObitoCapture" and held then
		capture(s,fighter,held,now,spell.duration,strength)
	elseif id=="ObitoWood" then
		pose(source,"CastWood",now,spell.duration)
		local realm=source:GetAttribute("ObitoRealm")
		source:SetAttribute("ObitoChannelUntil",now+spell.duration)
		task.delay(spell.duration,function()
			if not current(s) or fighter.logic.mode=="Stunned" or source:GetAttribute("ObitoRealm")~=realm then return end
			local radius=Units.toStuds(spell.radius)
			visible("ObitoWoodSpikes",source,origin,point,6,nil)
			local height=6
			for _,enemy in Field.near(source,point,math.sqrt(radius^2+height^2)) do
				local offset=enemy:GetPivot().Position-point
				if math.abs(offset.Y)<=height and offset.X^2+offset.Z^2<=radius^2 then
					Field.hit(source,enemy,80+70*rank+strength,0,false,true,true);slow(enemy)
				end
			end
		end)
	elseif id=="ObitoWoodSpear" then
		pose(source,"CastSpear",now,.2)
		projectile(s,"ObitoWood",origin,dir,Units.toStuds(reach),Units.toStuds(spell.radius),Units.toStuds(1200),function(victim)
			Field.hit(source,victim,50+60*rank+strength,spell.duration,false,true)
		end)
	elseif id=="ObitoChains" or id=="ObitoShuriken" then
		local chains=id=="ObitoChains"
		local shots=if not chains then 6 elseif target then 1 else 10
		local duration=if chains and target then 2.2 elseif chains then 3 else .9
		Field.root(source,duration,true)
		source:SetAttribute("ObitoChannelUntil",now+duration)
		task.spawn(function()
			for i=1,shots do
				if not current(s) or fighter.logic.mode=="Stunned" then break end
				pose(source,"CastThrow",clock(),if chains then .2 else .15)
				if chains then
					local angle=if target then 0 else random:NextNumber(30,80)*(if i%2==0 then 1 else -1)
					chain(s,origin,dir,angle,target,agility)
				else
					pool.pool.mana=math.max(0,pool.pool.mana-8);pool.nextPublish=0
					local aim=CFrame.fromAxisAngle(Vector3.yAxis,math.rad(random:NextNumber(-15,15))):VectorToWorldSpace(dir)
					local start=origin+aim*Units.toStuds(random:NextNumber(40,90))
					projectile(s,id,start,aim,reach/16,2,90,function(victim)
						local close=(victim:GetPivot().Position-fighter.root.Position).Magnitude<Units.toStuds(300)
						Field.hit(source,victim,(80+1.5*agility)*(if close then .4 else 1),0)
					end)
					if pool.pool.mana<5 then break end
				end
				task.wait(if chains then .2 else .15)
			end
		end)
	end
	if not cancel then Service.Visual:Fire({kind="HeroCastAudio",character=source,clip=clip}) end
	return true,"Cast"
end
return Service
