--!nonstrict
-- Server-controlled heroes. The real combat clock owns contact, status, damage
-- and death. A bot's id and build survive respawn, its combat body never does.
local Shared = game.ReplicatedStorage.Shared
local A = require(Shared.Game.ArenaRules)
local AI = require(Shared.Game.TrainingRules)
local Pacing = require(Shared.Game.MatchPacingRules)
local Gear = require(Shared.Game.EquipmentRules)
local Regen = require(Shared.Config.SasukeStatsConfig)
local Spring = require(Shared.Config.FountainConfig)
local Fountain = require(Shared.Game.FountainZone)
local Learning = require(Shared.Abilities.HeroAbilityProgression)
local Visibility = require(Shared.Combat.EnemyVisibility)
local Config = require(Shared.Config.ProgressionConfig)
local Items = require(Shared.Config.ItemConfig)
local Rules = require(Shared.Game.ProgressionRules).configure(Config, Items.Items)
local Origin = require(Shared.Config.MapConfig).Origin
local Range = require(Shared.Config.TowerConfig).SingleLaneRange
local Teams = require(script.Parent.TeamService)
local Arena = require(script.Parent.ArenaService)
local Factory = require(script.Parent.MinionFactory)
local Body = require(script.Parent.NpcBody)
local Stream = require(script.Parent.NpcStream)
local Grid = require(script.Parent.UnitGrid)
local Stats = require(script.Parent.CharacterStatsService)
local Fighters = require(script.Parent.FighterStateService)
local Life = require(script.Parent.CombatLifeService)
local Combat = require(script.Parent.CombatService)
local Damage = require(script.Parent.DamageService)
local Targets = require(script.Parent.AbilityTargetService)
local Structures = require(script.Parent.StructureService)
local Bases = require(script.Parent.BaseService)
local Bots = {}
local roster, folder = {}, nil
local last = 0
local flat = Vector3.new(1,0,1)
local heroes = AI.heroes

local function stats(b, full)
	local m, h = b.model, b.hp
	Learning.apply(b.profile.Learned, b.spec.hero, b.profile.Level)
	local values = Stats.ApplyBot(m,b.profile)
	local ratio = if full then 1 else h.Health/h.MaxHealth
	h.MaxHealth = values.MaxHealth
	h.Health = values.MaxHealth * ratio
	Fighters.SetWalkSpeed(m, values.WalkSpeed)
	local fraction = if full then 1 else b.pool.mana / math.max(1,b.pool.maximum)
	b.pool = {mana=values.MaxMana*fraction, maximum=values.MaxMana}
	b.values = values
	m:SetAttribute("ItemSaving",values.Saving)
	m:SetAttribute("ItemHaste",values.Haste)
	m:SetAttribute("ItemTenacity",values.Tenacity)
	m:SetAttribute("Level",b.profile.Level)
	m:SetAttribute("MaxMana",values.MaxMana)
	b.publishedMana = b.pool.mana
	m:SetAttribute("Mana",b.publishedMana)
end

local function remove(b)
	if b.model then
		Grid.remove(b.model)
		Life.Remove(b.model)
		Fighters.Remove(b.model)
		b.model:Destroy()
		b.model, b.focus = nil, nil
	end
end

local function spawnHero(b)
	remove(b)
	local m = Factory.Create("TrainingHero",b.team,Color3.new(),b.home+4*Vector3.yAxis,{MaxHealth=100,WalkSpeed=16})
	m.Name = b.spec.name.." · Бот"
	m:SetAttribute("TrainingBotId",b.id)
	m:SetAttribute("HeroId",b.spec.hero)
	m:SetAttribute("HeroVisualForm",b.spec.hero)
	m:SetAttribute("NpcSkin",b.skin)
	m:SetAttribute("RoundId",b.round)
	if b.arena then m:SetAttribute("Arena",true) else m:SetAttribute("FountainCenter",b.home) end
	m.Parent = folder
	b.model, b.hp, b.root = m, m.Humanoid, m.PrimaryPart
	b.respawn, b.returning, b.castAt, b.evade, b.fleeUntil = nil, false, 0, 0, 0
	if b.panel then
		b.panel:SetAttribute("TrainingHero",b.spec.hero)
		b.panel:SetAttribute("TrainingRespawnAt",nil)
	end
	if b.arena then Arena.addBot(b.id,m,b.slot,b.profile,function() stats(b,false) end) end
	b.root:SetNetworkOwner(nil)
	b.f = Fighters.GetOrCreate(m)
	stats(b,true)
	Stream.track(m,b.root,b.hp)
end

function Bots.results()
	local rows = {}
	for id, b in roster do
		table.insert(rows, {id=id, name=b.model.Name, hero=b.spec.hero, teamId=b.team, profile=b.profile, gold=b.gold})
	end
	return rows
end

function Bots.stop()
	for _, b in roster do
		if b.panel then
			b.panel:SetAttribute("TrainingHero",nil)
			b.panel:SetAttribute("TrainingRespawnAt",nil)
		end
		remove(b)
	end
	table.clear(roster)
	if folder then folder:Destroy(); folder=nil end
end

function Bots.start(mode: string, player: Player)
	Bots.stop()
	local state = Teams.GetState()
	local count = workspace:GetAttribute("TrainingSize")
	if not count or not state or not player.Character then return end
	folder = Instance.new("Folder")
	folder.Name = "TrainingBots"
	folder.Parent = workspace
	last = state.startedAt
	local arena = mode=="Arena"
	local replica = game.ReplicatedStorage:FindFirstChild("SurvivalState")
	for i=1,math.min(#heroes,count-1) do
		local id = AI.id(i)
		local team = if arena then A.team(id) elseif player:GetAttribute("TeamId")=="Blue" then "Red" else "Blue"
		state.teams[team] = {active=true,count=1}
		local spec = heroes[i]
		local profile = Rules.new()
		if arena then profile.Level=Config.MaxLevel end
		local b = {
			id=id, slot=i+1, team=team, spec=spec, arena=arena, profile=profile, round=state.roundId,
			panel=if not arena and replica then replica:FindFirstChild(team) else nil,
			gold=Config.StartingGold, nextPurchase=1, passiveAt=state.startedAt+Config.PassiveInterval,
			dir=if team=="Blue" then 1 else -1, enemy=if team=="Blue" then "Red" else "Blue",
			home=if arena then Origin else Fountain.Center(workspace.Map.SpawnPoints[team].Hero),
			skin=Body.heroSkin(player.Character,spec.hero),
			ability=require(script.Parent[spec.hero.."AbilityService"]),
		}
		roster[id] = b
		spawnHero(b)
	end
end

function Bots.samples(samples, position)
	for id, b in roster do
		table.insert(samples, {userId=id, teamId=b.team, active=Teams.IsActive(b.team),
			alive=b.hp.Health>0, inRange=(b.root.Position-position).Magnitude<=Config.XPRange})
	end
end

-- Spend earned lane gold in the same recommended order as the shop.
local function purchase(b, amount)
	b.gold += amount
	local item = Items.Builds[b.spec.hero][1].Items[b.nextPurchase]
	if not item or Rules.purchaseReason(b.profile,b.gold,item,b.hp.Health,b.hp.MaxHealth) then return false end
	b.gold -= Rules.purchaseCost(b.profile.Owned,item)
	Rules.equip(b.profile.Owned,item)
	b.nextPurchase += 1
	return true
end

function Bots.grant(id, grant)
	local b = roster[id]
	if not b then return nil end
	if not b.arena then
		b.profile.TotalKills += grant.Kills
		b.profile.TotalDeaths += grant.Deaths
		b.profile.TotalMinionKills += grant.MinionKills
		b.profile.Assists += grant.Assists
		local purchased = purchase(b,grant.Gold)
		local levels = Rules.addXP(b.profile,grant.XP)
		if b.hp.Health>0 and (purchased or levels>0) then stats(b,false) end
	end
	return b.team
end

local function move(b, goal, target)
	local p = b.root.Position
	local delta = (goal-p)*flat
	if delta.Magnitude < 1 then
		b.hp:Move(Vector3.zero)
		Stream.move(b.model,Vector3.zero)
		return
	end
	-- Look around hard cover ahead. Never steer through the target itself.
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = if target then {b.model,target} else {b.model}
	local direction = delta.Unit
	local step = direction*math.min(8,delta.Magnitude)
	if workspace:Raycast(p,step,params) then
		local side = direction:Cross(Vector3.yAxis)
		if workspace:Raycast(p,side*6,params) then side=-side end
		direction = (side+direction*.16).Unit
		goal = p+direction*9
	end
	b.hp:MoveTo(goal)
	Stream.move(b.model,direction)
end

local function covered(b,tower)
	local safe = false
	Grid.near(tower.root.Position,Range,function(m,root)
		if m:GetAttribute("TeamId")==b.team and m:GetAttribute("EntityKind")=="Minion"
			and (root.Position-tower.root.Position).Magnitude<Range-3 then safe=true end
	end)
	return safe
end

local function choose(b,tower)
	local p, best, score, distance = b.root.Position,nil,-math.huge,math.huge
	local radius = if b.arena then 100 else 44
	Grid.near(p,radius,function(m,root)
		local kind = m:GetAttribute("EntityKind")
		if kind~="Hero" and kind~="Minion" and kind~="Summon" then return end
		if m==b.model or m:GetAttribute("TeamId")==b.team or Teams.IsNeutral(m) then return end
		local d = (root.Position-p).Magnitude
		if d>radius or (tower and (root.Position-tower.root.Position).Magnitude<Range+4) then return end
		local hp = m:FindFirstChildOfClass("Humanoid")
		if not hp or hp.Health<=0 then return end
		local value = AI.priority(kind,d,hp.Health/hp.MaxHealth,b.focus==m,b.arena)
		if value<=score or Visibility.hidden(b.model,m) or not Damage.CanDamage(b.model,m)
			or not Targets.Visible(b.model,m,p,root.Position) then return end
		best, score, distance = m,value,d
	end)
	b.focus = best
	return best,distance
end

local function lane(b, retreat)
	local spring = b.home-Origin
	local x,z = AI.lane(b.dir,(b.root.Position-Origin).X,spring.X,spring.Z,retreat)
	return Origin+Vector3.new(x,4,z)
end

local function canCast(b, now)
	local m = b.model
	return not m:GetAttribute("SoulHeld") and not m:GetAttribute("NagatoSheltered")
		and (m:GetAttribute("ItachiDisarmUntil") or 0)<=now and (m:GetAttribute("NejiSilenceUntil") or 0)<=now
		and (m:GetAttribute("ItemSilenceUntil") or 0)<=now and (m:GetAttribute("Ready_"..b.spec.spell) or 0)<=now
end

-- Head for nearby unclaimed equipment or a healing scroll between fights.
local function objective(b,now)
	local state = game.ReplicatedStorage:FindFirstChild("SurvivalState")
	if not state then return nil end
	local p = b.root.Position
	local best, distance = nil, 38
	local scroll = state:GetAttribute("ScrollPosition")
	if scroll and (state:GetAttribute("ScrollAt") or math.huge)<=now and (scroll-p).Magnitude<distance then
		if state:GetAttribute("ScrollType")==A.HealScroll and b.hp.Health<b.hp.MaxHealth*.6 then return scroll end
		best,distance=scroll,(scroll-p).Magnitude
	end
	local items = state:FindFirstChild("ArenaLoot")
	if items and not b.model:GetAttribute("ArenaGearToken") then
		for _, item in items:GetChildren() do
			if item:IsA("Vector3Value") and (item.Value-p).Magnitude<distance then
				best,distance=item.Value,(item.Value-p).Magnitude
			end
		end
	end
	return best
end

local function think(b,now,elapsed)
	local f, p = b.f,b.root.Position
	if not Damage.CanAct(b.model) or not Fighters.CanStartAbility(f) or f.logic.active or f.movement
		or (f.castLockUntil or 0)>now or b.root.Anchored then return end
	local health = b.hp.Health/b.hp.MaxHealth
	local tower
	if b.arena then
		local zone = A.zone(A.radius(workspace:GetAttribute("TrainingSize")),A.Duration-elapsed)
		if ((p-Origin)*flat).Magnitude > zone-4 then move(b,Origin);return end
	else
		b.returning = AI.retreat(health,b.returning)
		if b.returning then move(b,lane(b,true));return end
		tower = Structures.FrontTower(b.enemy,"Mid")
		if tower and covered(b,tower) then tower=nil end
		if tower and not AI.towerSafe((p-tower.root.Position).Magnitude,Range,false) then
			move(b,tower.root.Position-Vector3.xAxis*b.dir*(Range+9));return
		end
	end
	local enemy, d = choose(b,tower)
	if b.arena and d>22 then
		local loot = objective(b,now)
		if loot and (p-loot).Magnitude<d*.72 then move(b,loot);return end
	end
	if enemy then
		local goal = enemy.HumanoidRootPart.Position
		if b.arena and health<.23 and d<16 and now>=b.evade then
			b.evade=now+7
			b.fleeUntil=now+1.5
		end
		if b.arena and (b.fleeUntil or 0)>now then move(b,p+(p-goal));return end
		if d<=b.spec.range and now>=b.castAt and canCast(b,now) then
			b.castAt = now+.5
			local point = goal
			if b.spec.hero=="Guy" then
				point -= Vector3.yAxis*3
				if d>4 then point-=(goal-p).Unit*3 end
			end
			if b.ability.TryCast(nil,b.spec.spell,now,point,b) then
				b.model:SetAttribute("ArenaShield",nil)
				b.hp:Move(Vector3.zero)
				Stream.move(b.model,Vector3.zero)
				return
			end
		end
		if d<14 and Combat.BotAttack(f,enemy,now) then Stream.move(b.model,Vector3.zero);return end
		move(b,goal,enemy)
	elseif b.arena then
		move(b,Origin)
	elseif tower and (p-tower.root.Position).Magnitude<=Range+12 then
		move(b,tower.root.Position-Vector3.xAxis*b.dir*(Range+8))
	else
		local object = Structures.FrontTower(b.enemy,"Mid") or Bases.Get(b.enemy)
		if object and (p-object.root.Position).Magnitude<40 then
			if not Combat.BotAttack(f,object.model,now) then move(b,object.root.Position,object.model) end
		else
			move(b,lane(b,false))
		end
	end
end

function Bots.step(now)
	if not folder or now-last<.12 then return end
	local dt = math.min(.5,now-last)
	last = now
	local state = Teams.GetState()
	if not state then return end
	local elapsed = now-state.startedAt
	Grid.refresh(now)
	for _, b in roster do
		if b.hp.Health<=0 then
			if not b.respawn then
				b.respawn=now+(if b.arena then A.respawn(A.Duration-elapsed) else Pacing.respawn(elapsed))
				if b.panel then b.panel:SetAttribute("TrainingRespawnAt",b.respawn) end
				b.root.Anchored=true
			elseif now>=b.respawn then spawnHero(b) end
			continue
		end
		if not b.arena and now>=b.passiveAt then
			b.passiveAt=now+Config.PassiveInterval
			if purchase(b,Config.SingleLanePassive) then stats(b,false) end
		end
		local h = b.hp
		if h.Health<h.MaxHealth then
			local gain = Regen.BaseHealthRegen + Regen.HealthRegenPerStrength*b.values.Strength + b.values.Recovery
			h.Health = math.min(h.MaxHealth,h.Health+dt*gain*Gear.healing(b.model,now))
		end
		-- Enemy drains and arena bounties write the model balance between ticks.
		local current = b.model:GetAttribute("Mana")
		if current~=b.publishedMana then b.pool.mana=current end
		local regen = b.values.ManaRegen
		if b.arena then regen+=b.pool.maximum*A.regen((b.model:GetAttribute("ArenaCombat") or 0)>now,false)
		elseif Fountain.Protects(b.model) then regen+=b.pool.maximum*Spring.ChakraPerSecond end
		b.pool.mana=math.min(b.pool.maximum,b.pool.mana+regen*dt)
		local mana=math.floor(b.pool.mana)
		if mana~=current then b.model:SetAttribute("Mana",mana) end
		b.publishedMana=mana
		think(b,now,elapsed)
	end
end

return Bots
