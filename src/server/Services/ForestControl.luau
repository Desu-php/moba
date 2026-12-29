--!strict
local Identity = require(game:GetService("ReplicatedStorage").Shared.Game.CloneIdentity)
local Players=game:GetService("Players")
local Shared=game:GetService("ReplicatedStorage").Shared
local Plan=require(Shared.Game.MapSceneryPlan)
local Valley=require(Shared.Game.ValleyPlan)
local Config=require(Shared.Config.JungleConfig)
local Rules=require(Shared.Game.JungleRules)
local Origin=require(Shared.Config.MapConfig).Origin
local Teams=require(script.Parent.TeamService)
local Life=require(script.Parent.CombatLifeService)
local Damage=require(script.Parent.DamageService)
local Fighters=require(script.Parent.FighterStateService)
local Field={}
type Seal={part:BasePart,center:Vector3,team:string?,untilAt:number,claim:string?,since:number}
local seals:{Seal}={}
local brushCenters:{Vector3}={}
local sealDuration,teamDuration=Config.SealDuration,Config.TeamDuration
local slowed:{[Model]:number}={}
local nextPulse=0
local active=false
local listeners:{RBXScriptConnection}={}
local poisons:{[thread]:boolean}={}
local function numeric(source: Instance,key: string,default: number?): number
	local value=source:GetAttribute(key)
	return if typeof(value)=="number" then value else default or 0
end
local function restore(player:Player,h:number,m:number)
	local model=player.Character
	local hp=if model then model:FindFirstChildOfClass("Humanoid") else nil
	if not hp or hp.Health<=0 then return end
	hp.Health=math.min(hp.MaxHealth,hp.Health+hp.MaxHealth*h*require(game.ReplicatedStorage.Shared.Game.EquipmentRules).healing(model,workspace:GetServerTimeNow()))
	local session=require(script.Parent.NarutoAbilityService).Get(player)
	if session and session.character==model then
		local pool=session.pool
		pool.mana=math.min(pool.maximum,pool.mana+pool.maximum*m)
	end
end
local function valid(model:Model?):boolean
	return model~=nil and Damage.CanAct(model) and not model:GetAttribute("ObitoRealm") and not model:GetAttribute("ObitoPhase")
end
local function award(e:Life.Death)
	local state=Teams.GetState()
	if not active or not state or state.phase~="InProgress" or e.roundId~=state.roundId then return end
	local actor=e.killer
	local player=if actor and actor.userId then Players:GetPlayerByUserId(actor.userId) else nil
	local model=if player then player.Character else nil
	local now=workspace:GetServerTimeNow()
	if not actor or not player or not model or not Teams.IsParticipant(player) or actor.teamId~=Teams.GetId(model) then return end
	if e.kind=="Hero" and e.teamId~=actor.teamId then
		for _,key in {"SpiritUntil","VitalityUntil"} do
			local expiry=numeric(e.model,key)
			if expiry>now then
				model:SetAttribute(key,math.max(expiry,numeric(model,key)));e.model:SetAttribute(key,nil)
			end
		end
	elseif Teams.IsNeutral(e.model) then
		local kind=e.model:GetAttribute("ForestKind")
		if typeof(kind)~="string" then return end
		local profile=Config.Profiles[kind]
		if not profile then return end
		if profile.teamBuff then
			workspace:SetAttribute(profile.teamBuff..actor.teamId,now+teamDuration)
		end
		if not valid(model) or (model:GetPivot().Position-e.position).Magnitude>70 then return end
		if profile.seal then model:SetAttribute(profile.seal,now+sealDuration) end
		local spirit = numeric(model,"SpiritUntil") > now
		local health, chakra = Rules.recovery(profile.tier, numeric(e.model,"PackSize",1), spirit)
		restore(player, health, chakra)
	end
end
local function slow(model:Model,key:string,now:number,duration:number)
	model:SetAttribute(key,now+duration)
	slowed[model]=math.max(slowed[model] or 0,now+duration)
	Fighters.RefreshWalkSpeed(model)
end
function Field.strike(kind:string,source:Model,target:Model,now:number)
	local profile=Config.Profiles[kind]
	if profile.web then slow(target,"WebUntil",now,1.2)
	elseif profile.stun then
		if numeric(source,"SlamAt")<=now then
			source:SetAttribute("SlamAt",now+6)
			local f=Fighters.Get(target)
			if f then Fighters.StunSpell(f,.45) end
		end
	elseif profile.poison then
		local power=Rules.attackPower(profile.tier,profile.poison)
		local poison=task.delay(.65,function()
			poisons[coroutine.running()]=nil
			local hp=target:FindFirstChildOfClass("Humanoid")
			if active and hp and source.Parent and target.Parent then Damage.Apply(source,hp,power,"Poison") end
		end)
		poisons[poison]=true
	end
end
local function reveal(source:Model)
	if source:GetAttribute("EntityKind")=="Hero" then
		source:SetAttribute("ForestRevealUntil",workspace:GetServerTimeNow()+2)
		source:SetAttribute("BrushHidden",nil)
	end
end
function Field.start(arena:Folder,valley:boolean)
	if active then return end
	active=true
	nextPulse=0
	sealDuration,teamDuration=Config.SealDuration,Config.TeamDuration
	local points=if valley then Valley.Brush else Plan.Brush
	for i,q in points do brushCenters[i]=Origin+Vector3.new(q[1],4,q[2]) end
	if valley then
		sealDuration,teamDuration=Config.ValleySealDuration,Config.ValleyTeamDuration
	else
		local scenery=arena:FindFirstChild("ShinobiScenery")
		for i,q in Plan.Seals do
			local part=if scenery then scenery:FindFirstChild("Scroll"..i) else nil
			if part and part:IsA("BasePart") then
				table.insert(seals,{part=part,center=Origin+Vector3.new(q[1],4,q[2]),untilAt=0,since=0})
			end
		end
	end
	table.insert(listeners,Life.Died.Event:Connect(award))
	table.insert(listeners,Damage.AttackAttempt.Event:Connect(reveal))
	table.insert(listeners,require(script.Parent.CombatService).AttackStarted.Event:Connect(function(fighter) reveal(fighter.character) end))
	table.insert(listeners,Damage.Applied.Event:Connect(function(source:Model,target:Model)
		if not active then return end
		local now=workspace:GetServerTimeNow()
		reveal(source)
		if target:GetAttribute("EntityKind")=="Hero" then
			target:SetAttribute("ForestCombatUntil",now+4)
			if numeric(source,"VitalityUntil")>now then slow(target,"EmberUntil",now,1.4) end
		end
	end))
end
function Field.stop()
	active=false
	for _,connection in listeners do connection:Disconnect() end
	table.clear(listeners)
	for poison in poisons do task.cancel(poison) end
	table.clear(poisons)
	-- Team bonuses live on Workspace, which outlives the battlefield.
	for _,profile in Config.Profiles do
		if profile.teamBuff then
			for _,team in {"Blue","Red"} do workspace:SetAttribute(profile.teamBuff..team,nil) end
		end
	end
	for _,p in Players:GetPlayers() do
		local model=p.Character
		if model then
			for _,key in {"BrushHidden","BrushIndex","RiverSight","ForestRevealUntil","ForestCombatUntil","SpiritUntil","VitalityUntil","WebUntil","EmberUntil"} do
				model:SetAttribute(key,nil)
			end
		end
	end
	table.clear(slowed)
	table.clear(brushCenters)
	table.clear(seals)
end
local function claim(s:Seal,team:string?,now:number)
	if s.team and now>=s.untilAt then
		s.team=nil;s.part.Color=Color3.fromRGB(118,217,210);s.part:SetAttribute("Owner",nil)
	end
	if not team or team==s.team then s.claim=nil;s.part:SetAttribute("Capture",nil);return end
	if team~=s.claim then s.claim=team;s.since=now end
	local ratio=math.min(1,(now-s.since)/Config.CaptureTime)
	s.part:SetAttribute("Capture",math.round(100*ratio))
	if ratio<1 then return end
	s.team=team;s.untilAt=now+Config.ScrollDuration;s.claim=nil
	s.part.Color=if team=="Blue" then Color3.fromRGB(64,161,255) else Color3.fromRGB(255,76,67)
	s.part:SetAttribute("Owner",team);s.part:SetAttribute("Expires",s.untilAt)
end
function Field.update(now:number)
	for model,at in slowed do
		if now>=at or not model.Parent then
			slowed[model]=nil
			if model.Parent then Fighters.RefreshWalkSpeed(model) end
		end
	end
	local bodies:{[Model]:Vector3}={}
	local occupied:{[number]:string}={}
	local function register(m:Model, player:boolean)
		local pos=m:GetPivot().Position
		bodies[m]=pos
		local index:number?=nil
		for i,center in brushCenters do
			if (pos-center).Magnitude<=10 then index=i;break end
		end
		m:SetAttribute("BrushIndex",index)
		if index and player then
			local team=Teams.GetId(m)
			if team then occupied[index]=if occupied[index] and occupied[index]~=team then "Contested" else team end
		end
	end
	for _,p in Players:GetPlayers() do
		local m=p.Character
		if not m then continue end
		if not valid(m) or not Teams.IsParticipant(p) then
			m:SetAttribute("BrushHidden",nil);m:SetAttribute("BrushIndex",nil);continue
		end
		register(m,true)
	end
	for _,s in seals do
		local claimant:string?=nil
		for m,pos in bodies do
			if (pos-s.center).Magnitude>8 then continue end
			local team=Teams.GetId(m)
			if claimant and claimant~=team then claimant=nil;break end
			claimant=team
		end
		claim(s,claimant,now)
	end
	-- Only players capture seals. Apply concealment and reveal separately
	-- at each copy's position, without letting copies scout occupied bushes.
	local summons=workspace:FindFirstChild("HeroSummons")
	if summons then
		for _,m in summons:GetChildren() do
			if not m:IsA("Model") or not Identity.cloneOwnerId(m) or not valid(m) then continue end
			register(m,false)
		end
	end
	for m,pos in bodies do
		local team=Teams.GetId(m)
		if not team then continue end
		local index=m:GetAttribute("BrushIndex") :: number?
		local hidden=index~=nil and (not occupied[index] or occupied[index]==team) and numeric(m,"ForestRevealUntil")<now
		local watch=false
		for i,s in seals do
			if s.team and s.team~=team and (pos-s.center).Magnitude<=(if i==1 then 104 else 54) then hidden=false;watch=true end
		end
		m:SetAttribute("BrushHidden",if hidden then true else nil)
		m:SetAttribute("RiverSight",if watch then true else nil)
		if now<nextPulse then continue end
		local player=Players:GetPlayerFromCharacter(m)
		if not player then continue end
		local h,mana=0,0
		if numeric(m,"VitalityUntil")>now and numeric(m,"ForestCombatUntil")<now then h+=.008 end
		if numeric(workspace,"Renewal"..team)>now then h+=.009;mana+=.01 end
		if seals[2] and seals[2].team==team then
			h+=.0025;mana+=.004
			if seals[1].team==team then h+=.003;mana+=.004 end
		end
		if h>0 or mana>0 then restore(player,h,mana) end
	end
	if now>=nextPulse then nextPulse=now+1 end
end
return Field
