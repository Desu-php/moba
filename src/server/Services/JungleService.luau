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
type Member={model:Model,root:BasePart,hp:Humanoid,home:Vector3,damage:number,nextHit:number,deadAt:number?,speed:number}
type Camp={id:string,kind:string,home:Vector3,logic:Rules.Camp,model:Model?,target:Model?,members:{Member},candidates:{Model},first:number,returnAt:number,marker:Part}
local Jungle={}
local camps:{Camp}={}
-- Static camp detection areas. Bucket each fighter once per tick; exact
-- range, visibility, hostility and leash checks still use the live target.
local cellSize = Config.DetectionRange * 2
local campGrid: {[Vector3]: {Camp}} = {}
local function indexCamp(c: Camp)
	local p, r = c.home, Config.DetectionRange
	for x = math.floor((p.X-r)/cellSize), math.floor((p.X+r)/cellSize) do
		for z = math.floor((p.Z-r)/cellSize), math.floor((p.Z+r)/cellSize) do
			local key = Vector3.new(x,0,z)
			local bucket = campGrid[key]
			if not bucket then bucket = {}; campGrid[key] = bucket end
			table.insert(bucket,c)
		end
	end
end
local function collectCandidates()
	for _, c in camps do table.clear(c.candidates) end
	for model, fighter in Fighters.GetAll() do
		if Teams.IsNeutral(model) then continue end
		local p = fighter.root.Position
		local bucket = campGrid[Vector3.new(math.floor(p.X/cellSize),0,math.floor(p.Z/cellSize))]
		if bucket then
			for _, c in bucket do table.insert(c.candidates, model) end
		end
	end
end
local folder:Folder?=nil
local running=false
local profiles=Config.Profiles
function Jungle.GetAll():{Camp} return camps end
local function remove(m:Member)
	Teams.RemoveNeutral(m.model); Fighters.Remove(m.model); Life.Remove(m.model);m.model:Destroy()
end
local function spawn(c:Camp,now:number,elapsed:number,roundId:number)
	local p=profiles[c.kind]
	local boss=p.tier>=4
	c.logic=Rules.new();c.returnAt=0;c.target=nil;c.marker:SetAttribute("SpawnAt",nil)
	for slot=1,p.count do
		local small=slot>1
		local a=(slot-2)*math.pi*2/math.max(1,p.count-1)
		local home=c.home+(if small then Vector3.new(math.cos(a)*5,0,math.sin(a)*5) else Vector3.zero)
		local health, damage = Rules.memberStats(p.tier, p.hp, p.damage, slot, elapsed)
		local stats={MaxHealth=health, Damage=damage,
			WalkSpeed=p.speed or (if boss then 10 else 12),
			AttackCooldown=1.45,AttackRange=5.5,DetectionRange=14}
		local model=Factory.Create("Jungle",Config.TeamId,Color3.fromRGB(116,89,62),home,stats)
		model.Name=c.id.."_"..slot
		model:SetAttribute("CampHome",c.home);model:SetAttribute("NeutralCampId",c.id);model:SetAttribute("RoundId",roundId)
		model:SetAttribute("ForestKind",c.kind);model:SetAttribute("PackSlot",slot)
		model:SetAttribute("PackSize",p.count);model:SetAttribute("CampTier",p.tier)
		model:SetAttribute("AIState","Idle")
		local hp=model:FindFirstChildOfClass("Humanoid") :: Humanoid
		hp.DisplayName=if small then p.young or p.name else p.name
		model.Parent=folder
		Teams.RegisterNeutral(model);Fighters.GetOrCreate(model);Life.Register(model)
		local root=model.PrimaryPart :: BasePart
		if root:CanSetNetworkOwnership() then root:SetNetworkOwner(nil) end
		table.insert(c.members,{model=model,hp=hp,root=root,home=home,damage=stats.Damage,speed=stats.WalkSpeed,nextHit=now+.6})
		if slot==1 then c.model=model end
	end
end
function Jungle.Stop()
	running=false
	for _,c in camps do
		c.target=nil
		for _,m in c.members do
			m.model:SetAttribute("CombatDisabled",true);m.hp:Move(Vector3.zero);m.hp.WalkSpeed=0
		end
	end
	Field.stop()
end
function Jungle.Start(arena:Folder)
	if folder then return end
	local f=Instance.new("Folder");f.Name="JungleCamps";f.Parent=workspace;folder=f
	local markers=Instance.new("Folder");markers.Name="Jungle";markers.Parent=arena
	for _,def in Config.Camps do
		local home=Origin+def.Offset
		local marker=Instance.new("Part");marker.Name=def.Id;marker.Anchored=true
		marker.CanCollide=false;marker.CanQuery=false;marker.CanTouch=false
		local diameter=if def.First>0 then 32 else 22
		marker.Shape=Enum.PartType.Cylinder;marker.Size=Vector3.new(.12,diameter,diameter)
		marker.CFrame=CFrame.new(home-Vector3.yAxis*2.79)*CFrame.Angles(0,0,math.pi/2)
		marker.Color=if def.First>0 then Color3.fromRGB(79,65,73) else Color3.fromRGB(115,91,59)
		marker.Material=Enum.Material.Ground;marker:SetAttribute("Kind",def.Kind);marker.Parent=markers
		table.insert(camps,{id=def.Id,kind=def.Kind,first=def.First,home=home,marker=marker,
			logic={mode="Dead",respawnAt=0},members={},candidates={},returnAt=0})
		indexCamp(camps[#camps])
	end
	running=true
	Field.start(arena)
	Damage.Applied.Event:Connect(function(attacker:Model,target:Model)
		if not running or not Teams.IsNeutral(target) then return end
		local root=attacker:FindFirstChild("HumanoidRootPart")
		for _,c in camps do
			if c.id==target:GetAttribute("NeutralCampId") and c.logic.mode~="Returning" and root and root:IsA("BasePart")
				and (root.Position-c.home).Magnitude<=Config.Leash then c.target=attacker end
		end
	end)
end
local function acquire(c:Camp):Model?
	local nearest=Config.DetectionRange
	local found:Model?=nil
	for _,model in c.candidates do
		local fighter=Fighters.Get(model)
		if not fighter then continue end
		local range=(fighter.root.Position-c.home).Magnitude
		if range<nearest and Damage.CanDamage(c.model :: Model,model) and Targets.Visible(c.model :: Model,model,c.home,fighter.root.Position) then
			found=model;nearest=range
		end
	end
	return found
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
			m.deadAt=m.deadAt or now
			if now-(m.deadAt :: number)>=Config.CorpseLifetime then remove(m);table.remove(c.members,i) end
		else
			c.model=m.model;farthest=math.max(farthest,(m.root.Position-m.home).Magnitude)
		end
	end
	if not c.model then
		if #c.members==0 then
			Rules.die(c.logic,now,(if c.first>0 then Config.BossRespawn else Config.RespawnDelay)-Config.CorpseLifetime)
			c.marker:SetAttribute("SpawnAt",c.logic.respawnAt)
		end
		return
	end
	local target=c.target
	if target and not Damage.CanDamage(c.model,target) then target=nil end
	if not target and c.logic.mode~="Returning" then target=acquire(c) end
	local root=if target then target:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local dest=if root then root.Position else c.home
	local mode=Rules.step(c.logic,now,true,farthest,root~=nil,(dest-c.home).Magnitude,Config.Leash)
	c.target=if mode=="Chasing" then target else nil
	if mode=="Returning" then
		if c.returnAt==0 then c.returnAt=now end
	else c.returnAt=0 end
	for _,m in c.members do
		if m.deadAt then continue end
		local model=m.model
		if model:GetAttribute("AIState")~=mode then model:SetAttribute("AIState",mode);model:SetAttribute("CombatDisabled",mode=="Returning") end
		if mode=="Returning" then
			if now-c.returnAt>5 then model:PivotTo(CFrame.new(m.home)) end
			m.hp:MoveTo(m.home)
		elseif mode=="Idle" then
			if m.hp.Health<m.hp.MaxHealth then m.hp.Health=m.hp.MaxHealth end
			if (m.root.Position-m.home).Magnitude>1.5 then m.hp:MoveTo(m.home) end
		elseif target then
			local fighter=Fighters.Get(model)
			if not fighter or fighter.logic.mode=="Stunned" then continue end
			local dist=(m.root.Position-dest).Magnitude
			local profile=profiles[c.kind]
			local reach=profile.reach or (if c.first>0 then 8 else Config.AttackRange)
			Fighters.SetWalkSpeed(model,if dist>8 then profile.rush or m.speed else m.speed)
			if dist>reach then m.hp:MoveTo(dest)
			else
				m.hp:MoveTo(m.root.Position)
				local facing=(dest-m.root.Position)*Vector3.new(1,0,1)
				if facing.Magnitude>.1 and facing.Unit:Dot(m.root.CFrame.LookVector)<.97 then m.root.CFrame=CFrame.lookAlong(m.root.Position,facing) end
				if now>=m.nextHit and Targets.Visible(model,target,m.root.Position,dest) then
					m.nextHit=now+1.45
					if profile.web or c.kind=="Toad" then model:SetAttribute("StrikeDistance",dist) end
					model:SetAttribute("StrikeAt",now)
					local hp=target:FindFirstChildOfClass("Humanoid")
					if hp and Damage.ApplyAttack(model,hp,m.damage)>0 then Field.strike(c.kind,model,target,now) end
				end
			end
		end
	end
end
function Jungle.Update(now:number)
	local state=Teams.GetState()
	if not running or not state or state.phase~="InProgress" then return end
	Field.update(now)
	collectCandidates()
	for _,c in camps do updateCamp(c,now,now-state.startedAt,state.roundId) end
end
return Jungle
