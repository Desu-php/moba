--!strict
local Shared=game.ReplicatedStorage.Shared
local D=require(Shared.Abilities.ObitoDefinitions)
local Units=require(Shared.Abilities.WorldUnits)
local Fighters=require(script.Parent.FighterStateService)
local Combat=require(script.Parent.CombatService)
local Damage=require(script.Parent.DamageService)
local Field=require(script.Parent.KakashiField)
local Fire=require(script.Parent.SasukeFireService)
local Nagato=require(script.Parent.NagatoAbilityService)
local Stats=require(script.Parent.CharacterStatsService)
local Progress=require(script.Parent.HeroProgressionService)
local Resources=require(script.Parent.NarutoAbilityService)
local Teams=require(script.Parent.TeamService)
local Displace=require(script.Parent.AbilityDisplacementService)
local Run=game:GetService("RunService")
local Service={Visual=Instance.new("BindableEvent")}
local active:{[Model]:any}={}
local function clock():number return workspace:GetServerTimeNow() end
local function visible(id:string,source:Model,from:Vector3,to:Vector3,duration:number,victim:Model?)
	Service.Visual:Fire({kind="Obito",id=id,character=source,origin=from,position=to,duration=duration,victim=victim})
end
local function pose(source:Model,name:string)
	source:SetAttribute("ObitoClip",name);source:SetAttribute("ObitoClipAt",clock())
end
local function dimension(model:Model,on:boolean)
	model:SetAttribute("ObitoDimension",if on then true else nil)
	Field.hide(model,"obitoDimension",on)
	Fighters.RefreshWalkSpeed(model)
end
local function materialize(model:Model)
	model:SetAttribute("ObitoPhase",nil)
	if model:GetAttribute("ObitoDimension") then dimension(model,false) end
end
local function clear(model:Model)
	local s=active[model]
	active[model]=nil
	if s and s.fire then Fire.Cancel(s,clock()) end
	if model.Parent then materialize(model);model:SetAttribute("ObitoEye",nil) end
end
local function current(s:any):boolean
	return active[s.model]==s and s.player.Character==s.model and s.model:GetAttribute("LifeId")==s.life
		and s.model:GetAttribute("RoundId")==s.round and Damage.CanAct(s.model)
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
local function attackable(target:Model):boolean
	local kind=target:GetAttribute("EntityKind")
	return kind=="Hero" or kind=="Minion" or kind=="Summon"
end
local function travelGround(source:Model,point:Vector3,target:Model?):Vector3?
	local map=require(Shared.Config.MapConfig)
	if math.abs(point.X-map.Origin.X)>map.GroundSize.X/2 or math.abs(point.Z-map.Origin.Z)>map.GroundSize.Z/2 then return nil end
	local params=RaycastParams.new()
	local excluded:{Instance}={source}
	if target then table.insert(excluded,target) end
	params.FilterDescendantsInstances=excluded;params.RespectCanCollide=true
	local hit=workspace:Raycast(point+Vector3.yAxis*6,-Vector3.yAxis*18,params)
	if not hit or hit.Normal.Y<.65 then return nil end
	local surface=hit.Instance:FindFirstAncestorOfClass("Model")
	if surface and surface:FindFirstChildOfClass("Humanoid") then return nil end
	return hit.Position+Vector3.yAxis*3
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
			if best then hit(best,travelled+nearest);return end
			travelled+=step
		end
	end)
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
		local s=active[fighter.character]
		if not s or not current(s) or not Damage.CanDamage(s.model,target) then return false end
		local profile=Progress.Get(s.player)
		if not profile then return false end
		local stats=Stats.Get(s.player)
		if s.model:GetAttribute("ObitoEye") then Field.eyeStrike(s.model,fighter.root,target,stats.Agility,profile.Learned.ObitoEye or 0) end
		local wood=profile.Learned.ObitoWood or 0
		if wood>0 and clock()>=s.passiveAt and math.random(100)<=8+wood then
			s.passiveAt=clock()+5;Field.hit(s.model,target,40+35*wood+stats.Strength,0)
			visible("ObitoCapture",s.model,target:GetPivot().Position,target:GetPivot().Position,.5,target)
		end
		return false
	end,function(fighter)
		local m=fighter.character
		return not m:GetAttribute("ObitoPhase") and not m:GetAttribute("ObitoDimension")
			and ((m:GetAttribute("ObitoChannelUntil") or 0) :: number)<=clock()
	end)
	Damage.RegisterGlobalIncoming("ObitoBarrier",function(target,amount,kind)
		if ((target:GetAttribute("ObitoBarrierUntil") or 0) :: number)<=clock() or kind=="Pure" then return amount end
		if kind=="Attack" then return amount/(1+.06*150) end
		return amount*.2
	end)
	Run.Heartbeat:Connect(function(dt)
		for model,s in active do
			if not current(s) then clear(model);continue end
			if s.fire then Fire.UpdateCast(s,clock()) end
			if not model:GetAttribute("ObitoEye") then continue end
			local pool=Resources.Get(s.player)
			if not pool then clear(model);continue end
			local rate=10
			if model:GetAttribute("ObitoPhase") then
				local profile=Progress.Get(s.player)
				local rank=if profile then profile.Learned.ObitoEye or 0 else 0
				if clock()>=(s.cleanseAt or 0) then
					s.cleanseAt=clock()+1
					local f=Fighters.Get(model)
					if f and f.logic.mode=="Stunned" and not f.logic.holdUntil then
						f.logic.stunUntil=clock();Fighters.Update(f,clock())
					end
				end
				rate+=4+pool.pool.maximum*(if rank>=4 then .032 else .04)
			end
			pool.pool.mana=math.max(0,pool.pool.mana-dt*rate)
			if pool.pool.mana<=0 then materialize(model);model:SetAttribute("ObitoEye",nil);pool.nextPublish=0 end
		end
	end)
end
function Service.TryCast(player:Player,id:string,now:number,value:any):(boolean,string)
	local source=player.Character
	local pool=Resources.Get(player)
	local profile=Progress.Get(player)
	local spell=D.Spells[id]
	if not source or not pool or not profile or not spell or source:GetAttribute("HeroId")~="Obito" then return false,"Unavailable" end
	local fighter=Fighters.GetOrCreate(source)
	if not fighter or fighter.logic.mode~="Idle" or fighter.logic.nextAttackAt>now or (fighter.sleep and fighter.sleep.active)
		or (fighter.castLockUntil or 0)>now or ((source:GetAttribute("ObitoChannelUntil") or 0) :: number)>now then return false,"Busy" end
	local eye=source:GetAttribute("ObitoEye")==true
	local phased=source:GetAttribute("ObitoPhase")==true
	local away=source:GetAttribute("ObitoDimension")==true
	local gate=D.gate(id,eye,phased,away)
	if gate then return false,gate end
	local s=active[source]
	if not s then
		s={model=source,player=player,life=source:GetAttribute("LifeId"),round=source:GetAttribute("RoundId"),pendingUntil=0,passiveAt=0}
		active[source]=s
	end
	if s.fire then return false,"Busy" end
	if id=="RinneStatue" or id=="ReceiverStance" then
		local ok,reason=Nagato.TryCast(player,id,now,value)
		if ok then pose(source,"Seal") end
		return ok,reason
	end
	local rank=profile.Learned[spell.line] or 0
	local noCD=Run:IsStudio() and player:GetAttribute("DeveloperNoCooldown")==true
	local key="Ready_"..D.cooldownKey(id)
	if not noCD and ((source:GetAttribute(key) or 0) :: number)>now then return false,"Cooldown" end
	local cancel=(id=="ObitoEye" and eye) or (id=="ObitoPhase" and phased) or (id=="ObitoDimension" and away)
	local cost=if cancel then 0 else spell.mana
	if pool.pool.mana<cost then return false,"Mana" end
	local origin=fighter.root.Position
	local point=origin
	local target:Model?=nil
	if spell.target=="Self" then
		if value~=nil then return false,"Target" end
	elseif typeof(value)=="Vector3" and (spell.target=="Point" or spell.target=="Either") then point=value
	elseif typeof(value)=="Instance" and (value :: Instance):IsA("Model") and spell.target~="Point" then
		target=value :: Model
		if not attackable(target) or not Damage.CanAct(target) or target:GetAttribute("ObitoDimension") or target:GetAttribute("ObitoPhase") or target:FindFirstChildOfClass("ForceField") then return false,"Target" end
		local ally=Teams.GetId(value)==Teams.GetId(source)
		if spell.target=="Ally" then
			if not ally then return false,"Target" end
		elseif not (spell.target=="Unit" and ally) and not Damage.CanDamage(source,value) then return false,"Target" end
		point=target:GetPivot().Position
	else return false,"Target" end
	local reach=if id=="ObitoWood" and target then 450 elseif id=="ObitoChains" and not target then 1200 else spell.range
	if not ((point-origin).Magnitude<=Units.toStuds(reach)) then return false,"Range" end
	local destination:Vector3?=nil
	if id=="ObitoTravel" then
		destination=travelGround(source,point,target)
		if not destination then return false,"Ground" end
	end
	pool.pool.mana-=cost;pool.nextPublish=0
	local cd=if id=="ObitoPhase" and not phased then 1 else spell.cd
	source:SetAttribute(key,if noCD then now else now+cd)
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
	if id=="ObitoEye" then
		source:SetAttribute("ObitoEye",if eye then nil else true);pose(source,"Seal")
	elseif id=="ObitoIllusion" and target then
		Field.illusion(target,now);pose(source,"Seal")
	elseif id=="ObitoPhase" then
		source:SetAttribute("ObitoPhase",if phased then nil else true);s.cleanseAt=now+1;pose(source,"Seal")
	elseif id=="ObitoDimension" then
		pose(source,"Warp");visible(id,source,origin,origin,1,source)
		channel(1,function() dimension(source,not away) end)
	elseif id=="ObitoVortex" and target then
		local victim:Model=target
		pose(source,"Warp");visible(id,source,origin,point,1,victim)
		channel(1,function()
			if Damage.CanAct(victim) and (victim:GetPivot().Position-fighter.root.Position).Magnitude<=210/16 then Field.dimension(source,victim,12) end
		end)
	elseif id=="ObitoTravel" and destination then
		local goal=destination
		local victim:Model?=target
		pose(source,"Warp")
		channel(1,function()
			dimension(source,false)
			local landing=if victim and Damage.CanDamage(source,victim) then travelGround(source,victim:GetPivot().Position,victim) else goal
			if not landing then return end
			source:PivotTo(CFrame.lookAt(landing-dir*(if victim then 4 else 0),landing+dir))
			visible(id,source,origin,landing,.5,source)
			if victim and Damage.CanDamage(source,victim) then
				Field.hit(source,victim,100+3*strength,0)
				Displace.Begin(source,victim,clock(),.5,.5,30,30,.05,function() return current(s) and Damage.CanDamage(source,victim :: Model) end)
			end
		end)
	elseif id=="ObitoFire" then
		pose(source,"Seal")
		if eye and (profile.Learned.ObitoEye or 0)>=3 and ((source:GetAttribute("Ready_ObitoTravel") or 0) :: number)<=now then
			source:SetAttribute("Ready_ObitoTravel",if noCD then now else now+6)
			projectile(s,"ObitoRanbu",origin,dir,1725/16,350/16,50,function(victim)
				Field.hit(source,victim,45+60*rank+3*agility,0)
			end)
		else Fire.Cast(s,"SasukeFireball",point,rank,agility,now) end
	elseif id=="ObitoBarrier" or id=="ObitoGuardSelf" then
		local ward=target or source
		local duration=5+rank
		local deadline=now+duration
		ward:SetAttribute("ObitoBarrierUntil",deadline);pose(source,"Seal")
		visible("ObitoBarrier",source,origin,ward:GetPivot().Position,duration,ward)
		task.spawn(function()
			for _=1,duration do
				task.wait(1)
				if not current(s) or source:GetAttribute("ObitoDimension") or not Damage.CanAct(ward) or ward:GetAttribute("ObitoBarrierUntil")~=deadline then break end
				for _,enemy in Field.near(source,ward:GetPivot().Position,220/16) do Field.hit(source,enemy,20*rank+agility,0) end
			end
			if ward.Parent and ward:GetAttribute("ObitoBarrierUntil")==deadline then ward:SetAttribute("ObitoBarrierUntil",nil) end
		end)
	elseif id=="ObitoCapture" and target then
		local victim:Model=target
		pose(source,"Wood");visible(id,source,origin,point,4,victim)
		source:SetAttribute("ObitoChannelUntil",now+4)
		task.spawn(function()
			for _=1,40 do
				if not current(s) or not Damage.CanDamage(source,victim) or (fighter.root.Position-origin).Magnitude>1.5 or fighter.logic.mode=="Stunned" then break end
				Field.root(victim,.16);Field.hit(source,victim,.15*strength,0);task.wait(.1)
			end
			if source:GetAttribute("ObitoChannelUntil")==now+4 then source:SetAttribute("ObitoChannelUntil",nil) end
		end)
	elseif id=="ObitoWood" then
		pose(source,"Wood")
		if target then
			visible(id,source,origin,origin+dir*(450/16),.45,target)
			for _,enemy in Field.near(source,origin+dir*14,24) do
				local displacement=enemy:GetPivot().Position-origin
				local along=displacement:Dot(dir)
				if along>=0 and along<=450/16 and (displacement-dir*along).Magnitude<=150/16 then
					Field.hit(source,enemy,80+70*rank+strength,0);slow(enemy)
				end
			end
		else
			projectile(s,id,origin,dir,1000/16,2,78,function(victim) Field.hit(source,victim,50+60*rank+strength,1.5) end)
		end
	elseif id=="ObitoChains" or id=="ObitoShuriken" then
		local chains=id=="ObitoChains"
		local shots=if not chains then 6 elseif target then 1 else 10
		pose(source,"Throw")
		source:SetAttribute("ObitoChannelUntil",now+(if chains and not target then 3 else .9))
		task.spawn(function()
			for i=1,shots do
				if not current(s) or fighter.logic.mode=="Stunned" then break end
				local angle=if shots==1 then 0 else (i-(shots+1)/2)*(if chains then 2 else 4)
				local aim=CFrame.fromAxisAngle(Vector3.yAxis,math.rad(angle)):VectorToWorldSpace(dir)
				projectile(s,id,origin,aim,reach/16,2,90,function(victim,distance)
					if chains then
						Field.hit(source,victim,(if target then 200 else 250)+2*agility,0);Field.root(victim,4)
					else Field.hit(source,victim,(80+1.5*agility)*(if distance<300/16 then .4 else 1),0) end
				end)
				task.wait(if chains then .3 else .15)
			end
		end)
	end
	return true,"Cast"
end
return Service
