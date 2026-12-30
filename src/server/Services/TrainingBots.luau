--!nonstrict
-- Server-controlled heroes. The real combat clock owns contact, status, damage
-- and death. A bot's id and build survive respawn, its combat body never does.
local Shared = game.ReplicatedStorage.Shared
local A = require(Shared.Game.ArenaRules)
local AI = require(Shared.Game.TrainingRules)
local Pacing = require(Shared.Game.MatchPacingRules)
local Recovery = require(Shared.Game.HeroRecovery)
local Resource = require(Shared.Abilities.NarutoResources)
local Suggestions = require(Shared.Game.ShopSuggestions)
local Identity = require(Shared.Game.CloneIdentity)
local Sight = require(Shared.Combat.TeamSight)
local Sizes = require(Shared.Config.MatchSizes)
local Abilities = require(script.Parent.TrainingAbilities)
local Tactics = require(script.Parent.TrainingArena)
local Navigation = require(script.Parent.CloneNavigation)
local Stream = require(script.Parent.NpcStream)
local Regen = require(Shared.Config.SasukeStatsConfig)
local Spring = require(Shared.Config.FountainConfig)
local Fountain = require(Shared.Game.FountainZone)
local Learning = require(Shared.Abilities.HeroAbilityProgression)
local Config = require(Shared.Config.ProgressionConfig)
local Items = require(Shared.Config.ItemConfig)
local Rules = require(Shared.Game.ProgressionRules).configure(Config, Items.Items)
local Origin = require(Shared.Config.MapConfig).Origin
local Range = require(Shared.Config.TowerConfig).SingleLaneRange
local Teams = require(script.Parent.TeamService)
local Arena = require(script.Parent.ArenaService)
local Factory = require(script.Parent.MinionFactory)
local Body = require(script.Parent.NpcBody)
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
	local values = Stats.ApplyBot(m,b.profile,function() if b.model==m and h.Health>0 then stats(b,false) end end)
	local before,maximum = h.Health,h.MaxHealth
	h.MaxHealth = values.MaxHealth
	h.Health = if full then h.MaxHealth else Resource.rescale(before,maximum,h.MaxHealth)
	Fighters.SetWalkSpeed(m, values.WalkSpeed)
	if full then
		b.pool = {mana=values.MaxMana,maximum=values.MaxMana}
	else
		local current = m:GetAttribute("Mana")
		if current~=b.publishedMana then b.pool.mana=current end
		b.pool.mana=Resource.rescale(b.pool.mana,b.pool.maximum,values.MaxMana)
		b.pool.maximum=values.MaxMana
	end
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
		Navigation.Remove(b.model)
		Stats.RemoveBot(b.model)
		Grid.remove(b.model)
		Life.Remove(b.model)
		Fighters.Remove(b.model)
		b.model:Destroy()
		b.model, b.focus = nil, nil
	end
end

local function spawnHero(b)
	local saved = Abilities.capture(b.model,workspace:GetServerTimeNow())
	remove(b)
	b.combo,b.lastSeen=nil,{}
	b.nextShop=0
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
	b.respawn, b.returning, b.castAt, b.comparing = nil, false, 0, nil
	if b.panel then
		b.panel:SetAttribute("TrainingHero",b.spec.hero)
		b.panel:SetAttribute("TrainingRespawnAt",nil)
	end
	if b.arena then
		Arena.addBot(b.id,m,b.slot,b.profile,function() stats(b,false) end)
	else
		m:SetAttribute("TrainingSpawn",m:GetPivot())
	end
	b.root:SetNetworkOwner(nil)
	b.f = Fighters.GetOrCreate(m)
	stats(b,true)
	Abilities.restore(m,saved)
	Navigation.Register(m,b.root,b.hp)
end

function Bots.character(id: number): Model?
	local b=roster[id]
	return if b then b.model else nil
end

function Bots.results(): {{id:number,name:string,hero:string,teamId:string,profile:any,gold:number}}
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
	if not count or count~=Sizes.Training[mode] or not state or not player.Character or Teams.Count()~=1 then return end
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
			gold=Config.StartingGold, build=Suggestions.build(spec.hero),
			dir=if team=="Blue" then 1 else -1, enemy=if team=="Blue" then "Red" else "Blue",
			home=if arena then Origin else Fountain.Center(workspace.Map.SpawnPoints[team].Hero),
			skin=Body.heroSkin(player.Character,spec.hero),
		}
		roster[id] = b
		spawnHero(b)
	end
end

function Bots.samples(samples: { {userId:number,teamId:string,active:boolean,alive:boolean,inRange:boolean} }, position: Vector3)
	for id, b in roster do
		table.insert(samples, {userId=id, teamId=b.team, active=Teams.IsActive(b.team),
			alive=b.hp.Health>0, inRange=(b.root.Position-position).Magnitude<=Config.XPRange})
	end
end

-- Passive and tower gold come from the same events as the player's.
function Bots.pay(team: string?,amount: number)
	for _,b in roster do
		if not b.arena and (not team or team==b.team) and Teams.IsActive(b.team) then
			b.gold=Rules.balanceAfter(b.gold,amount,false) or b.gold
		end
	end
end

require(script.Parent.EquipmentEffects).bindBotProfile(Stats.BotProfile)
require(script.Parent.TowerRewardService).bindTraining(Bots.pay)

local function purchase(b,now)
	if now<b.nextShop or not b.build or b.model:GetAttribute("ObitoPhase") or b.model:GetAttribute("CombatDisabled") then return end
	b.nextShop=now+1
	local bag = b.profile.Owned
	local path = Suggestions.path(bag,b.build)
	local offer = Suggestions.offers(bag,b.gold,path)[1]
	if not offer or Rules.purchaseReason(b.profile,b.gold,offer.id,b.hp.Health,b.hp.MaxHealth) then return end
	local paid = Rules.balanceAfter(b.gold,Rules.purchaseCost(bag,offer.id),true)
	if not paid then return end
	b.gold=paid
	Rules.equip(bag,offer.id)
	stats(b,false)
end

function Bots.grant(id, grant)
	local b = roster[id]
	if not b then return nil end
	if not b.arena then
		b.profile.TotalKills += grant.Kills
		b.profile.TotalDeaths += grant.Deaths
		b.profile.TotalMinionKills += grant.MinionKills
		b.profile.Assists += grant.Assists
		b.gold=Rules.balanceAfter(b.gold,grant.Gold,false) or b.gold
		local levels = Rules.addXP(b.profile,grant.XP)
		if b.hp.Health>0 and levels>0 then stats(b,false) end
	end
	return b.team
end

local function stop(b)
	b.hp:Move(Vector3.zero)
	Navigation.Stop(b.model)
end

local function move(b,goal,now,target)
	local p=b.root.Position
	if ((goal-p)*flat).Magnitude<1 then stop(b);return end
	local waypoint=Navigation.walkGoal(b.model,target,goal,now)
	b.hp:MoveTo(waypoint)
	local delta=(waypoint-p)*flat
	Stream.move(b.model,if delta.Magnitude>.01 then delta.Unit else Vector3.zero)
end

local function isWave(m)
	local kind=m:GetAttribute("MinionType")
	return kind=="Melee" or kind=="Ranged"
end

local function wave(team,point,radius,dir)
	local lead
	Grid.near(point,radius,function(m,root)
		if m:GetAttribute("TeamId")==team and isWave(m) and (root.Position-point).Magnitude<=radius then
			local x=(root.Position-Origin).X*dir
			lead=math.max(lead or -math.huge,x)
		end
	end)
	return lead
end

-- A live allied creep has to reach the enemy tower while the human escorts
-- it. If that tower fell before a replay, escort the wave to the throne.
local function escort(b)
	local human=Teams.Host()
	local hero=human and human.Character
	local root=hero and hero:FindFirstChild("HumanoidRootPart")
	local hp=hero and hero:FindFirstChildOfClass("Humanoid")
	local post=Structures.FrontTower(b.team,"Mid") or Bases.Get(b.team)
	local arrived=false
	if post and root and hp and hp.Health>0 and (root.Position-post.root.Position).Magnitude<=Range then
		Grid.near(root.Position,24,function(m,part)
			if m:GetAttribute("TeamId")==b.enemy and isWave(m) and (root.Position-part.Position).Magnitude<=24
				and (part.Position-post.root.Position).Magnitude<=Range then arrived=true end
		end)
	end
	if arrived and not b.escorted then
		human:SetAttribute("TrainingObjective",(human:GetAttribute("TrainingObjective") or 0)+1)
	end
	b.escorted=arrived
end

local function choose(b,tower,now)
	local p,best,score,distance,finish = b.root.Position,nil,-math.huge,math.huge,false
	local radius=if b.arena then 100 else 44
	local profile=b.f.profile
	local hit=profile.Damage*b.values.AttackDamageMultiplier+b.values.AttackDamageBonus+profile.DamageDice
	local visible={}
	Grid.near(p,radius,function(m,root)
		if m==b.model or m:GetAttribute("TeamId")==b.team or Teams.IsNeutral(m) then return end
		local kind=Identity.targetKind(m)
		if kind~="Hero" and kind~="Minion" and kind~="Summon" then return end
		local d=(root.Position-p).Magnitude
		if d>radius or (tower and (root.Position-tower.root.Position).Magnitude<Range+4) then return end
		local hp=m:FindFirstChildOfClass("Humanoid")
		if not hp or hp.Health<=0 or not Sight.canSpot(b.model,m) or not Damage.CanDamage(b.model,m)
			or not Targets.Visible(b.model,m,p,root.Position) then return end
		-- React to a new appearance only after seeing it across several samples.
		visible[m]=b.lastSeen[m] or now
		if now-visible[m]<.22 then return end
		local lethal=not b.arena and AI.lastHit(hp.Health,hit,d,isWave(m))
		local value=AI.priority(kind,d,hp.Health/hp.MaxHealth,b.focus==m,b.arena)+(if lethal then 32 else 0)
		if value>score then best,score,distance,finish=m,value,d,lethal end
	end)
	b.lastSeen=visible
	b.focus=best
	return best,distance,finish
end

local function lane(b, retreat)
	local spring = b.home-Origin
	local x,z = AI.lane(b.dir,(b.root.Position-Origin).X,spring.X,spring.Z,retreat)
	return Origin+Vector3.new(x,4,z)
end

local function think(b,now,elapsed)
	local f,p=b.f,b.root.Position
	if not Damage.CanAct(b.model) or not Fighters.CanStartAbility(f) or f.logic.active or f.movement
		or (f.castLockUntil or 0)>now or b.root.Anchored then
		Navigation.Hold(b.model)
		return
	end
	local tower,post
	if not b.arena then
		tower=Structures.FrontTower(b.enemy,"Mid")
		local inside=tower and (p-tower.root.Position).Magnitude<=Range
		b.returning=AI.retreat(b.hp.Health/b.hp.MaxHealth,b.returning,inside)
		if b.returning then move(b,lane(b,true),now);return end
		post=tower or Bases.Get(b.enemy)
		if tower and wave(b.team,tower.root.Position,Range-3,b.dir) then tower=nil end
		if tower and not AI.towerSafe((p-tower.root.Position).Magnitude,Range,false) then
			move(b,tower.root.Position-Vector3.xAxis*b.dir*(Range+9),now)
			return
		end
	end
	local enemy,d,finish=choose(b,tower,now)
	local avoid=false
	if b.arena then
		local goal
		goal,avoid=Tactics.decide(b,now,elapsed,enemy,d)
		if goal then move(b,goal,now);return end
	elseif post and not tower and (post.root.Position-p).Magnitude<48 and not finish then
		-- Stick to the siege unless there is an immediate threat at our feet.
		if not enemy or d>10 or (post.root.Position-p).Magnitude<12 then
			if not Combat.BotAttack(f,post.model,now) then move(b,post.root.Position,now,post.model)
			else Navigation.Hold(b.model) end
			return
		end
	end
	if enemy then
		if not finish and not (avoid and b.spec.hero=="Guy") and Abilities.tryCast(b,enemy,now) then
			stop(b)
			return
		end
		if d<14 and Combat.BotAttack(f,enemy,now) then Navigation.Hold(b.model);return end
		if avoid then stop(b) else move(b,enemy.HumanoidRootPart.Position,now,enemy) end
	elseif b.arena then
		stop(b)
	elseif tower and (p-tower.root.Position).Magnitude<=Range+12 then
		move(b,tower.root.Position-Vector3.xAxis*b.dir*(Range+8),now)
	else
		local front=wave(b.team,p,75,b.dir)
		if AI.waitForWave((p-Origin).X*b.dir,front,Teams.GetState().wave>0) then stop(b)
		else move(b,lane(b,false),now) end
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
		if not b.arena then escort(b) end
		if b.hp.Health<=0 then
			if not b.respawn then
				b.respawn=now+(if b.arena then A.respawn(A.Duration-elapsed) else Pacing.respawn(elapsed))
				if b.panel then b.panel:SetAttribute("TrainingRespawnAt",b.respawn) end
				b.root.Anchored=true
			elseif now>=b.respawn then spawnHero(b) end
			continue
		end
		if not b.arena then purchase(b,now) end
		local h = b.hp
		if h.Health<h.MaxHealth then
			h.Health = math.min(h.MaxHealth,h.Health+dt*Recovery.health(b.model,b.values,Regen,now))
		end
		-- Enemy drains and arena bounties write the model balance between ticks.
		local current = b.model:GetAttribute("Mana")
		if current~=b.publishedMana then b.pool.mana=current end
		local regen=Recovery.mana(b.model,b.values,now)
		if not b.arena and Fountain.Protects(b.model) then regen+=b.pool.maximum*Spring.ChakraPerSecond end
		b.pool.mana=math.min(b.pool.maximum,b.pool.mana+regen*dt)
		local mana=b.pool.mana
		if mana~=current then b.model:SetAttribute("Mana",mana) end
		b.publishedMana=mana
		think(b,now,elapsed)
	end
end

return Bots
