--!strict
-- Stationary posts belong to the courtyard, not to the wave or the
-- tower's protection chain. A fallen guard stays dead until the next game.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Map = require(Shared.Config.MapConfig)
local Minions = require(Shared.Config.MinionConfig)
local Visibility = require(Shared.Combat.EnemyVisibility)
local Grid = require(script.Parent.UnitGrid)
local Body = require(script.Parent.NpcBody)
local Fighters = require(script.Parent.FighterStateService)
local Life = require(script.Parent.CombatLifeService)
local Damage = require(script.Parent.DamageService)
local Targets = require(script.Parent.AbilityTargetService)
local Navigation = require(script.Parent.CloneNavigation)
local Collision = require(script.Parent.SummonCollision)
local Strike = require(script.Parent.NpcStrike)
local Slow = require(script.Parent.KunaiSlow)

local Guards = {}
local Config = Minions.Guards
type Guard = {
	model: Model, root: BasePart, hp: Humanoid, stats: typeof(Config.Melee),
	center: Vector3, radius: number, post: Vector3, forward: Vector3,
	marker: BasePart, escort: Navigation.Escort,
	ready: number, target: Model?, body: BasePart?, castReady: number, victims: {Humanoid},
}
local active: {Guard} = {}
local container: Folder? = nil
local lastStep, nextScan, nextTemplate = 0, 0, 0
local horizontal = Vector3.new(1,0,1)
local function face(guard: Guard, direction: Vector3)
	local flat = direction * horizontal
	local root = guard.root
	if flat.Magnitude > .01 and root.CFrame.LookVector:Dot(flat.Unit) < .99995 then
		root.CFrame = CFrame.lookAlong(root.Position, flat)
	end
end

local function template(now: number)
	-- A lobby can finish loading before the first player's R15 joints arrive.
	if now < nextTemplate then return end
	nextTemplate = now + .5
	for _, player in Players:GetPlayers() do
		local source = player.Character
		if source and Body.publishGuard(source) then nextTemplate = math.huge; return end
	end
end

local function spawnGuard(folder: Folder, marker: BasePart, team: string, roundId: number,
	skin: string, name: string, archer: boolean)
	local layout = (Map.teamsFor("SingleLane") :: {[string]: typeof(Map.Teams.Blue)})[team]
	local frame = CFrame.new(Map.Origin) * layout.Frame
	local stats = if archer then Config.Ranged else Config.Melee
	-- Rotate both posts with the fortress. Keep the middle free for the wave.
	local post = frame * Vector3.new(if archer then 10 else -10, 3, 18)
	local forward = frame.ZVector
	local model = Body.combat(CFrame.lookAlong(post, forward), Vector3.new(2,2,1), 2)
	local root = model.PrimaryPart :: BasePart
	local hp = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	hp.MaxHealth = stats.health
	hp.Health = stats.health
	hp.WalkSpeed = stats.speed
	hp.DisplayName = name
	model.Name = skin
	model:SetAttribute("TeamId", team)
	model:SetAttribute("RoundId", roundId)
	model:SetAttribute("EntityKind", "Minion")
	-- No lane or lane reward profile. It cannot enable siege bonuses.
	model:SetAttribute("MinionType", "Guard")
	model:SetAttribute("GuardName", name)
	model:SetAttribute("GuardRanged", archer)
	model:SetAttribute("MagicResistance", Config.MagicResistance)
	model:SetAttribute("NpcSkin", skin)
	Collision.Apply(model)
	model.Parent = folder
	Fighters.GetOrCreate(model)
	Navigation.Register(model, root, hp)
	table.insert(active, {
		model=model, root=root, hp=hp, stats=stats, center=frame.Position,
		radius=layout.CourtyardRadius-3, post=post, forward=forward, marker=marker,
		escort={offset=post-marker.Position, trail=post, radius=1, heading=forward},
		ready=0, target=nil, body=nil, castReady=0, victims={},
	})
end

function Guards.Start(arena: Folder, roundId: number)
	if container then return end
	local folder = Instance.new("Folder")
	folder.Name = "BaseGuards"
	folder.Parent = workspace
	container = folder
	nextTemplate, lastStep, nextScan = 0, 0, 0
	template(workspace:GetServerTimeNow())
	local points = arena:FindFirstChild("SpawnPoints")
	assert(points)
	for _, team in {"Blue","Red"} do
		local spawns = points:FindFirstChild(team)
		local mid = spawns and spawns:FindFirstChild("Mid")
		assert(mid and mid:IsA("BasePart"))
		if team == "Blue" then
			spawnGuard(folder, mid, team, roundId, "AnbuWolf", "АНБУ · Волк", false)
			spawnGuard(folder, mid, team, roundId, "AnbuFox", "АНБУ · Лис", true)
		else
			spawnGuard(folder, mid, team, roundId, "GedoMace", "Страж палицы", false)
			spawnGuard(folder, mid, team, roundId, "GedoChain", "Страж цепей", true)
		end
	end
end

local function remove(g: Guard)
	Strike.cancel(g.model)
	Navigation.Remove(g.model)
	Grid.remove(g.model)
	Fighters.Remove(g.model)
	Life.Remove(g.model)
	g.model:Destroy()
end

function Guards.Stop()
	for _, g in active do remove(g) end
	table.clear(active)
	if container then container:Destroy(); container = nil end
end

local function inside(g: Guard, position: Vector3): boolean
	return ((position-g.center)*horizontal).Magnitude <= g.radius
end

local function cast(g: Guard, now: number, origin: Vector3)
	local stats, model = g.stats, g.model
	g.castReady = now + stats.cooldown
	model:SetAttribute("GuardCastOrigin", origin)
	model:SetAttribute("GuardCastAt", now)
	local hit = false
	-- Resolve only after leaving the grid iterator. A lethal hit may remove
	-- a unit from the same cell. Damage.Apply validates each live target.
	for _, hp in g.victims do
		local enemy = hp.Parent
		if enemy and enemy:IsA("Model") and Damage.Apply(model, hp, stats.areaDamage, "Area") > 0 then
			hit = true
			if stats.slowDuration > 0 and hp.Health > 0 then
				Fighters.ApplyKunaiSlow(enemy, stats.slowDuration)
			end
		end
	end
	-- A wave of clones must never multiply the heal.
	if hit and stats.healFraction > 0 and g.hp.Health > 0 then
		g.hp.Health = math.min(g.hp.MaxHealth, g.hp.Health + g.hp.MaxHealth * stats.healFraction)
	end
end

local function scanCourt(g: Guard, now: number, swinging: boolean)
	local m = g.model
	local canCast = now >= g.castReady and not m:GetAttribute("SoulHeld")
		and ((m:GetAttribute("NejiSilenceUntil") or 0) :: number) <= now
		and ((m:GetAttribute("ItachiDisarmUntil") or 0) :: number) <= now
	if swinging and not canCast then return end
	local from, team = g.root.Position, g.model:GetAttribute("TeamId")
	local selected: Model?, body: BasePart? = nil, nil
	local best, order = math.huge, math.huge
	Grid.near(g.center, g.radius, function(enemy, root, serial)
		if enemy:GetAttribute("TeamId") == team then return end
		local kind = enemy:GetAttribute("EntityKind")
		if kind ~= "Hero" and kind ~= "Minion" and kind ~= "Summon" then return end
		local at = root.Position
		if not inside(g, at) or math.abs(at.Y-from.Y) > 10 then return end
		-- Prioritize intruding heroes, then the nearest body. A small bias
		-- prevents two moving targets trading focus on every scan.
		local distance = (at-from).Magnitude
		local score = distance - (if kind == "Hero" then 100 else 0) - (if enemy == g.target then 3 else 0)
		local better = not swinging and (score < best or (score == best and serial < order))
		local inArea = canCast and distance <= g.stats.radius
		if not better and not inArea then return end
		if enemy:FindFirstChildOfClass("ForceField") or Visibility.hidden(g.model, enemy)
			or not Damage.CanDamage(g.model, enemy) or not Targets.Visible(g.model, enemy, from, at) then return end
		if better then selected, body, best, order = enemy, root, score, serial end
		if inArea then
			local hp = enemy:FindFirstChildOfClass("Humanoid")
			if hp then table.insert(g.victims, hp) end
		end
	end)
	if not swinging then g.target, g.body = selected, body end
	if #g.victims >= Config.MinEnemies then cast(g, now, from) end
	table.clear(g.victims)
end

local function update(g: Guard, now: number, dt: number, scan: boolean)
	local m, root = g.model, g.root
	local fighter = Fighters.Get(m)
	if not fighter or fighter.logic.mode == "Stunned" or (fighter.sleep and fighter.sleep.active)
		or m:GetAttribute("CombatState") == "Stunned" or ((m:GetAttribute("CombatStunUntil") or 0) :: number) > now
		or ((m:GetAttribute("SleepUntil") or 0) :: number) > now
		or m:GetAttribute("ObitoRealm") or m:GetAttribute("ItachiSealed") or not Damage.CanAct(m) then
		if Strike.busy(m) then
			Strike.cancel(m)
			m:SetAttribute("GuardAttackAt",nil)
			m:SetAttribute("GuardAim",nil)
		end
		Navigation.Stop(m)
		g.target, g.body = nil, nil
		return
	end
	local swinging = Strike.busy(m)
	if scan and inside(g,root.Position) then scanCourt(g,now,swinging) end
	if swinging then return end
	local target, body = g.target, g.body
	if not target or not body or body.Parent ~= target or not inside(g, body.Position) or not inside(g,root.Position)
		or Visibility.hidden(m,target) or not Damage.CanDamage(m,target) then
		g.target, g.body = nil, nil
		if ((root.Position-g.post)*horizontal).Magnitude < 1 then
			Navigation.Stop(m)
			face(g, g.forward)
			return
		end
		Navigation.Step(m, m, m, g.marker, 1, now, dt, g.hp.WalkSpeed, nil, g.escort)
		return
	end
	local stats = g.stats
	local delta = body.Position-root.Position
	if delta.Magnitude > stats.range then
		Navigation.Step(m, m, target, body, stats.range, now, dt, g.hp.WalkSpeed, nil)
		return
	end
	Navigation.Hold(m)
	if now < g.ready then return end
	local rate = Slow.multiplier(m,now) * ((m:GetAttribute("MistAttackRate") or 1) :: number)
	if rate <= 0 then return end
	local interval = stats.delay / rate
	-- GuardThrow, GuardSlash and GuardCrush all finish .4 s after contact.
	local duration = math.min(interval, stats.windup + .4)
	if Strike.begin(m,target,now,stats.windup,stats.range,stats.damage,nil,{duration=duration}) then
		g.ready = now + interval
		m:SetAttribute("GuardAim", body.Position)
		m:SetAttribute("GuardAttackAt", now)
	end
end

-- MatchService owns the only clock. Sleeping sentries scan at lane cadence,
-- while moving guards use the same short steps as the other anchored NPCs.
function Guards.Update(now: number)
	if #active == 0 or now-lastStep < .05 then return end
	local dt = now-lastStep
	lastStep = now
	template(now)
	local scan = now >= nextScan
	if scan then nextScan = now + Minions.UpdateInterval; Grid.refresh(now) end
	debug.profilebegin("NPC.BaseGuards")
	for i = #active, 1, -1 do
		local g = active[i]
		if g.hp.Health <= 0 or not g.model.Parent or g.root.Parent ~= g.model then
			remove(g)
			table.remove(active, i)
		elseif scan or g.target or ((g.root.Position-g.post)*horizontal).Magnitude >= 1 then
			update(g, now, dt, scan)
		end
	end
	debug.profileend()
end
return Guards
