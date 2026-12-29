--!strict
local Shared=game:GetService("ReplicatedStorage").Shared
local Config=require(Shared.Config.JungleConfig)
local Origin=require(Shared.Config.MapConfig).Origin
local Rules=require(Shared.Game.JungleRules)
local Factory=require(script.Parent.MinionFactory)
local Fighters=require(script.Parent.FighterStateService)
local Damage=require(script.Parent.DamageService)
local Teams=require(script.Parent.TeamService)
local Life=require(script.Parent.CombatLifeService)
local Targets=require(script.Parent.AbilityTargetService)
local Field=require(script.Parent.ForestControl)
local Grid=require(script.Parent.UnitGrid)
local Slots=require(script.Parent.MinionSlots)
local Strike=require(script.Parent.NpcStrike)
local Visibility=require(Shared.Combat.EnemyVisibility)
local KunaiSlow=require(script.Parent.KunaiSlow)

type Member={
	model:Model, root:BasePart, hp:Humanoid, home:Vector3, damage:number, speed:number,
	nextHit:number, deadAt:number?, slot:Vector3?, goal:Vector3?, movedAt:number, winding:boolean,
}
type Threat={life:any, untilAt:number, retainUntil:number}
type Camp={
	id:string, kind:string, home:Vector3, logic:Rules.Camp, model:Model?, target:Model?,
	members:{Member}, threats:{[Model]:Threat}, first:number, respawn:number, returnAt:number, marker:Part,
}
local Jungle={}
local camps:{Camp}={}
local byId:{[string]:Camp}={}
local horizontal=Vector3.new(1,0,1)
local function stop(m:Member)
	if m.goal then m.hp:Move(Vector3.zero);m.goal=nil end
end
local function move(m:Member,goal:Vector3,now:number)
	if m.goal and (m.goal-goal).Magnitude<.45 and now-m.movedAt<1 then return end
	m.hp:MoveTo(goal)
	m.goal,m.movedAt=goal,now
end
local function cancel(m:Member)
	if not m.winding then return end
	if Strike.busy(m.model) then
		Strike.cancel(m.model)
		m.model:SetAttribute("StrikeAt",nil)
	end
	m.winding=false
	m.model:SetAttribute("CampWindupUntil",nil)
end
local function forget(c:Camp)
	c.target=nil
	table.clear(c.threats)
	for _,m in c.members do
		m.slot=nil
		cancel(m)
	end
end

local folder:Folder?=nil
local markers:Folder?=nil
local damageConnection:RBXScriptConnection?=nil
local running=false
local inValley=false
local profiles=Config.Profiles
function Jungle.GetAll():{Camp} return camps end
local function remove(m:Member)
	Grid.remove(m.model)
	Teams.RemoveNeutral(m.model); Fighters.Remove(m.model); Life.Remove(m.model);m.model:Destroy()
end
local function spawn(c:Camp,now:number,elapsed:number,roundId:number)
	local p=profiles[c.kind]
	local boss=p.tier>=4
	forget(c)
	c.logic=Rules.new();c.returnAt=0;c.marker:SetAttribute("SpawnAt",nil)
	for slot=1,p.count do
		local small=slot>1
		local a=(slot-2)*math.pi*2/math.max(1,p.count-1)
		local home=c.home+(if small then Vector3.new(math.cos(a)*5,0,math.sin(a)*5) else Vector3.zero)
		local health, damage = Rules.memberStats(p.tier, p.hp, p.damage, slot, elapsed)
		local stats={MaxHealth=health, Damage=damage,
			WalkSpeed=p.speed or (if boss then 10 else 12),
			AttackCooldown=Config.AttackCooldown,AttackRange=p.reach or (if boss then Config.BossRange else Config.AttackRange),DetectionRange=Config.Leash}
		local model=Factory.Create("Jungle",Config.TeamId,Color3.fromRGB(116,89,62),home,stats)
		model.Name=c.id.."_"..slot
		model:SetAttribute("CampHome",c.home);model:SetAttribute("NeutralCampId",c.id);model:SetAttribute("RoundId",roundId)
		model:SetAttribute("ForestKind",c.kind);model:SetAttribute("PackSlot",slot)
		model:SetAttribute("PackSize",p.count);model:SetAttribute("CampTier",p.tier)
		if inValley then model:SetAttribute("RequiresProvocation",true) end
		model:SetAttribute("AIState","Idle")
		local hp=model:FindFirstChildOfClass("Humanoid") :: Humanoid
		hp.DisplayName=if small then p.young or p.name else p.name
		model.Parent=folder
		Teams.RegisterNeutral(model);Fighters.GetOrCreate(model);Life.Register(model)
		local root=model.PrimaryPart :: BasePart
		if root:CanSetNetworkOwnership() then root:SetNetworkOwner(nil) end
		table.insert(c.members,{model=model,hp=hp,root=root,home=home,damage=stats.Damage,speed=stats.WalkSpeed,nextHit=now+Config.FirstStrikeDelay,movedAt=0,winding=false})
		if slot==1 then c.model=model end
	end
end
function Jungle.Stop()
	if not running then return end
	running=false
	if damageConnection then damageConnection:Disconnect();damageConnection=nil end
	for _,c in camps do
		forget(c)
		for _,m in c.members do
			m.model:SetAttribute("CombatDisabled",true);m.hp:Move(Vector3.zero);m.hp.WalkSpeed=0
		end
	end
	Field.stop()
end
function Jungle.Reset()
	Jungle.Stop()
	for _,c in camps do
		for _,m in c.members do remove(m) end
	end
	table.clear(camps)
	table.clear(byId)
	if markers then markers:Destroy();markers=nil end
	if folder then folder:Destroy();folder=nil end
end
function Jungle.Start(arena:Folder, valley:boolean)
	if folder then return end
	inValley=valley
	local f=Instance.new("Folder");f.Name="JungleCamps";f.Parent=workspace;folder=f
	local anchors=Instance.new("Folder");anchors.Name="Jungle";anchors.Parent=arena;markers=anchors
	local definitions=if valley then Config.ValleyCamps else Config.Camps
	for _,def in definitions do
		local boss=profiles[def.Kind].tier>=4
		if valley and boss and not arena:GetAttribute("ValleyBossEnabled") then continue end
		local home=Origin+def.Offset
		local marker=Instance.new("Part");marker.Name=def.Id;marker.Anchored=true
		marker.CanCollide=false;marker.CanQuery=false;marker.CanTouch=false
		local diameter=if boss then 32 else 22
		marker.Shape=Enum.PartType.Cylinder;marker.Size=Vector3.new(.12,diameter,diameter)
		marker.CFrame=CFrame.new(home-Vector3.yAxis*2.79)*CFrame.Angles(0,0,math.pi/2)
		marker.Color=if boss then Color3.fromRGB(79,65,73) else Color3.fromRGB(115,91,59)
		-- The valley surface already paints each clearing and the pool.
		-- Keep the timer anchor separate from the visible ground.
		if valley then marker.Transparency=1;marker.CastShadow=false end
		marker.Material=Enum.Material.Ground;marker:SetAttribute("Kind",def.Kind);marker.Parent=anchors
		local logic=Rules.new()
		Rules.die(logic,0,0)
		local camp:Camp={id=def.Id,kind=def.Kind,first=def.First,respawn=def.Respawn,home=home,marker=marker,
			logic=logic,members={},threats={},returnAt=0}
		table.insert(camps,camp)
		byId[camp.id]=camp
	end
	running=true
	Field.start(arena,valley)
	damageConnection=Damage.Applied.Event:Connect(function(attacker:Model,target:Model,amount:number,roundId:number?)
		if not running or amount<=0 or not Teams.IsNeutral(target) or target:GetAttribute("RoundId")~=roundId then return end
		local c=byId[target:GetAttribute("NeutralCampId") :: string]
		if not c then return end
		local now=workspace:GetServerTimeNow()
		if not Rules.provoke(c.logic,now) then return end
		local threat=c.threats[attacker]
		if not threat or threat.life~=attacker:GetAttribute("LifeId") then
			threat={life=attacker:GetAttribute("LifeId"),untilAt=now,retainUntil=now}
			c.threats[attacker]=threat
		end
		threat.untilAt=now+Config.ThreatMemory
	end)
	local match=Teams.GetState()
	if valley and match then arena:SetAttribute("StageRoundId",match.roundId) end
end

-- Idle camps do no searches. Once provoked, the shared grid narrows the
-- candidates to nearby aggressors. A passing hero never inherits a chase.
local function acquire(c:Camp,leader:Model,now:number):(Model?,Vector3?)
	for model,threat in c.threats do
		if not model.Parent or model:GetAttribute("LifeId")~=threat.life
			or (model~=c.target and now>=threat.untilAt and now>=threat.retainUntil) then c.threats[model]=nil end
	end
	if not next(c.threats) then return nil,nil end
	Grid.refresh(now)
	local chosen:Model?,dest:Vector3?=nil,nil
	local group,distance,order=math.huge,math.huge,math.huge
	local radius=Config.Leash+Config.ChaseMargin
	Grid.near(c.home,radius,function(model,root,id)
		local threat=c.threats[model]
		if not threat then return end
		local at=root.Position
		local range=(at-c.home).Magnitude
		if range>radius or not Damage.CanDamage(leader,model) or Visibility.hidden(leader,model)
			or model:FindFirstChildOfClass("ForceField") then return end
		-- The adult can be dead or obstructed while a juvenile still has sight.
		local gap=math.huge
		for _,m in c.members do
			if m.deadAt then continue end
			local from=m.root.Position
			local d=(at-from).Magnitude
			if d<gap and Targets.Visible(m.model,model,from,at) then gap=d end
		end
		if gap==math.huge then return end
		local rank,score=Rules.priority(range<=Config.Leash,now<threat.untilAt,model==c.target,gap)
		if rank<group or (rank==group and (score<distance or (score==distance and id<order))) then
			chosen,dest,group,distance,order=model,at,rank,score,id
		end
	end)
	return chosen,dest
end

-- Seven bearings leave 3.8 studs of clearance around an ordinary hero.
-- Use the lane slot selector, with a small bias for the previous approach.
local bearings:{Vector3}={}
for i=1,7 do
	local angle=i*math.pi*2/7
	table.insert(bearings,Vector3.new(math.cos(angle),0,math.sin(angle)))
end
local occupied:{[Vector3]:boolean}={}
local distances:{number}={}
local function approach(m:Member,dest:Vector3,reach:number):Vector3
	local radius=reach-1.1
	local delta=(m.root.Position-dest)*horizontal
	local slot=Slots.nearest(bearings,function(axis:Vector3)
		return (delta-axis*radius).Magnitude-(if axis==m.slot then 1 else 0)
	end,function(axis:Vector3) return not occupied[axis] end,distances)
	m.slot=slot
	if slot then occupied[slot]=true;return dest+slot*radius end
	return dest
end

local function contact(model:Model,target:Model,now:number)
	local kind=model:GetAttribute("ForestKind") :: string
	if profiles[kind].web or kind=="Toad" then
		model:SetAttribute("StrikeDistance",(target:GetPivot().Position-model:GetPivot().Position).Magnitude)
	end
	model:SetAttribute("CampWindupUntil",nil)
	model:SetAttribute("StrikeAt",now)
	Field.strike(kind,model,target,now)
end

local function engage(c:Camp,m:Member,target:Model,dest:Vector3,now:number)
	local model=m.model
	local fighter=Fighters.Get(model)
	if not fighter or fighter.logic.mode=="Stunned" or (fighter.sleep and fighter.sleep.active)
		or model:GetAttribute("CombatDisabled") then
		cancel(m);stop(m);return
	end
	local p=profiles[c.kind]
	local reach=p.reach or (if p.tier>=4 then Config.BossRange else Config.AttackRange)
	local goal=approach(m,dest,reach)
	if m.winding then
		if Strike.busy(model) then stop(m);return end
		cancel(m)
	end
	local from=m.root.Position
	local dist=(dest-from).Magnitude
	local speed=if dist>8 then p.rush or m.speed else m.speed
	if Fighters.GetWalkSpeed(model)~=speed then Fighters.SetWalkSpeed(model,speed) end
	if dist>reach or not Targets.Visible(model,target,from,dest) then
		local offset=(goal-c.home)*horizontal
		if offset.Magnitude>Config.Leash then goal=c.home+offset.Unit*Config.Leash end
		move(m,goal,now)
		return
	end
	stop(m)
	if now<m.nextHit then return end
	local speedFactor=KunaiSlow.multiplier(model,now)*((model:GetAttribute("MistAttackRate") or 1) :: number)
	if speedFactor<=0 then return end
	local windup=Config.Windup/speedFactor
	local interval=Config.AttackCooldown/speedFactor
	-- ForestCreatures retracts the striking limb for .32 s after contact.
	local duration=math.min(interval,windup+.32)
	if Strike.begin(model,target,now,windup,reach,m.damage,contact,{duration=duration}) then
		m.winding=true
		m.nextHit=now+interval
		model:SetAttribute("CampWindupUntil",now+windup)
	end
end
local function updateCamp(c:Camp,now:number,elapsed:number,roundId:number)
	if c.logic.mode=="Dead" then
		if elapsed>=c.first and now>=c.logic.respawnAt then spawn(c,now,elapsed,roundId)
		elseif c.logic.respawnAt==0 then c.logic.respawnAt=now-elapsed+c.first;c.marker:SetAttribute("SpawnAt",c.logic.respawnAt) end
		return
	end
	local farthest=0
	c.model=nil
	for i=#c.members,1,-1 do
		local m=c.members[i]
		if not m.model.Parent or m.hp.Health<=0 then
			cancel(m)
			m.deadAt=m.deadAt or now
			if now-(m.deadAt :: number)>=Config.CorpseLifetime then remove(m);table.remove(c.members,i) end
		else
			c.model=m.model
			local home=if c.logic.mode=="Chasing" then c.home else m.home
			farthest=math.max(farthest,(m.root.Position-home).Magnitude)
		end
	end
	if not c.model then
		forget(c)
		if #c.members==0 then
			Rules.die(c.logic,now,c.respawn-Config.CorpseLifetime)
			c.marker:SetAttribute("SpawnAt",c.logic.respawnAt)
		end
		return
	end
	local leader=c.model
	local target:Model?,dest:Vector3?=nil,nil
	if c.logic.mode=="Chasing" then target,dest=acquire(c,leader,now) end
	if target~=c.target then
		-- A long duel can outlive ThreatMemory. Give its current aggressor
		-- the same brief chance to re-enter the leash as a fresh attacker.
		local old=c.target
		if not target and old and c.threats[old] then c.threats[old].retainUntil=now+Config.Patience end
		-- Reassign approach slots for the next order without interrupting
		-- any member's own locked attack or its follow-through.
		for _,m in c.members do m.slot=nil end
		c.target=target
	end
	local delta=now-c.logic.updatedAt
	local previous=c.logic.mode
	local mode=Rules.step(c.logic,now,true,farthest,target~=nil,
		if dest then (dest-c.home).Magnitude else 0,Config.Leash,Config.Patience)
	if mode=="Returning" and previous~="Returning" then
		forget(c)
		c.returnAt=now
	end
	local patience=if mode=="Chasing" then math.max(5,math.round(c.logic.patience*20)*5)
		elseif mode=="Returning" then 0 else nil
	table.clear(occupied)
	for _,m in c.members do
		if m.deadAt then continue end
		local model=m.model
		if model:GetAttribute("AIState")~=mode then
			model:SetAttribute("AIState",mode)
			if mode=="Returning" then
				model:SetAttribute("CombatDisabled",true)
			elseif previous=="Returning" then
				model:SetAttribute("CombatDisabled",false)
				Fighters.SetWalkSpeed(model,m.speed)
				m.hp.Health=m.hp.MaxHealth
			end
		end
		if model:GetAttribute("CampPatience")~=patience then model:SetAttribute("CampPatience",patience) end
		if mode=="Returning" then
			-- CombatDisabled rejects new damage and aggro. RefreshWalkSpeed
			-- normally freezes disabled actors, so walking home is explicit.
			if m.hp.WalkSpeed~=m.speed then m.hp.WalkSpeed=m.speed end
			if m.hp.Health<m.hp.MaxHealth then
				m.hp.Health=Rules.heal(m.hp.Health,m.hp.MaxHealth,delta,Config.ReturnRecovery)
			end
			if now-c.returnAt>Config.ReturnTimeout then
				model:PivotTo(CFrame.new(m.home))
				m.root.AssemblyLinearVelocity=Vector3.zero
				stop(m)
			elseif (m.root.Position-m.home).Magnitude>1.5 then move(m,m.home,now)
			else stop(m) end
		elseif mode=="Idle" then
			if (m.root.Position-m.home).Magnitude>1.5 then move(m,m.home,now) else stop(m) end
		elseif target and dest then engage(c,m,target,dest,now)
		else
			if m.winding and not Strike.busy(model) then cancel(m) end
			stop(m)
		end
	end
end
function Jungle.Update(now:number)
	local state=Teams.GetState()
	if not running or not state or state.phase~="InProgress" then return end
	Field.update(now)
	for _,c in camps do updateCamp(c,now,now-state.startedAt,state.roundId) end
end
return Jungle
