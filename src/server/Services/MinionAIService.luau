--!strict
local KunaiSlow=require(script.Parent.KunaiSlow)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Players = game:GetService("Players")
local Config = require(Shared.Config.MinionConfig)
local Poses = require(Shared.Combat.MinionPoses)
local MapConfig = require(Shared.Config.MapConfig)
local Fighters = require(script.Parent.FighterStateService)
local Damage = require(script.Parent.DamageService)
local Teams = require(script.Parent.TeamService)
local Bases = require(script.Parent.BaseService)
local Structures = require(script.Parent.StructureService)
export type Minion = {
	model: Model, humanoid: Humanoid, root: BasePart, teamId: string, kind: string, lane: string,
	stats: Config.Stats, route: { Vector3 }, waypoint: number, target: Model?, mode: string,
	nextAttack: number, spawnedAt: number, deadAt: number?, lastPosition: Vector3,
	progressAt: number, recoveries: number, recoveryUntil: number, recoveryGoal: Vector3?,
	aimTarget: ObjectValue?, attackDelay: number?,
	projectedAt: Vector3?, segment: number, fraction: number, road: Vector3,
	serial: number, combatTarget: Model?, combatOffset: Vector3?,
	engageFrom: Vector3?, returnTo: Vector3?, lastSeen: Vector3?, seenAt: number,
	aggroHero: Model?, aggroUntil: number,
	laneAssault: boolean, passUntil: number, passGoal: Vector3?, passes: number,
	connections: { RBXScriptConnection },
}
local Slots = require(script.Parent.MinionSlots)
local AI = { Shot = Instance.new("BindableEvent") }
local records: { [Model]: Minion } = {}
local Pacing = require(Shared.Game.MatchPacingRules)
local towerAttacks: {[Model]: {[string]: {number}}} = {}
local towerSlots: {[string]: number} = {}
for _, kind in Config.WaveComposition do towerSlots[kind] = (towerSlots[kind] or 0) + 1 end
local grid: { [Vector3]: { Model } } = {}
local spareBuckets: {{Model}} = {}
local active = 0
local running = false
local serial = 0
local function flat(v: Vector3): Vector3 return v*Vector3.new(1,0,1) end
local function setMode(npc: Minion, mode: string)
	if npc.mode ~= mode then npc.mode = mode; npc.model:SetAttribute("AIState", mode) end
end
-- AutoRotate follows movement, so stopping alone leaves the rig looking down the lane.
local function faceTarget(npc: Minion, targetRoot: BasePart): CFrame
	local target = targetRoot.Position
	local root = npc.root
	local direction = flat(target - root.Position)
	local frame = root.CFrame
	if direction.Magnitude > .01 then
		frame = CFrame.lookAlong(root.Position, direction)
		if root.CFrame.LookVector:Dot(frame.LookVector) < .99995 then root.CFrame = frame end
	end
	-- Follow the already replicated target locally, even between AI updates.
	local ref = npc.aimTarget
	if not ref then
		ref = Instance.new("ObjectValue")
		ref.Name = "MinionAimTarget"
		ref.Value = targetRoot
		ref.Parent = npc.model
		npc.aimTarget = ref
	elseif ref.Value ~= targetRoot then
		ref.Value = targetRoot
	end
	return frame
end
-- Physical reservations are independent of the tower damage/cooldown budget.
local neighbors: {Minion} = {}
local positions: {[Model]: {[Minion]: Vector3}} = {}
local function reserve(npc: Minion, target: Model?, offset: Vector3?)
	local previous = npc.combatTarget
	if previous and (previous ~= target or not offset) then
		local group = positions[previous]
		if group then
			group[npc] = nil
			if not next(group) then positions[previous] = nil end
		end
	end
	npc.combatTarget, npc.combatOffset = target, offset
	if target and offset then
		local group = positions[target]
		if not group then group = {}; positions[target] = group end
		group[npc] = offset
	end
end

local function dead(npc: Minion)
	if npc.deadAt then return end
	reserve(npc, nil, nil)
	active -= 1; npc.deadAt = workspace:GetServerTimeNow(); npc.target = nil
	npc.model:SetAttribute("MinionDiedAt", npc.deadAt)
	setMode(npc, "Dead"); npc.model:SetAttribute("CombatDisabled", true)
	for _, item in npc.model:GetDescendants() do if item:IsA("BasePart") then item.CanCollide=false end end
	npc.humanoid:Move(Vector3.zero)
end
function AI.Remove(model: Model)
	local npc = records[model]; if not npc then return end
	if not npc.deadAt then active -= 1 end
	reserve(npc, nil, nil)
	records[model] = nil
	for _, connection in npc.connections do connection:Disconnect() end
	Fighters.Remove(model); model:Destroy()
end
function AI.Register(model: Model, teamId: string, kind: string, lane: string, route: { Vector3 }, stats: Config.Stats, waveAt: number?)
	if records[model] then return end
	local match = Teams.GetState(); if match then model:SetAttribute("RoundId", match.roundId) end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local now = waveAt or workspace:GetServerTimeNow()
	serial += 1
	local npc: Minion = { model = model, humanoid = humanoid, root = root, teamId = teamId, kind = kind, lane = lane,
		stats = stats, route = route, waypoint = 1, target = nil, mode = "Spawning",
		nextAttack = now + Config.SpawnGrace, spawnedAt = now, deadAt = nil,
		segment = 1, fraction = 0, road = root.Position,
		lastPosition = root.Position, progressAt = now, recoveries = 0, recoveryUntil = 0, recoveryGoal = nil, connections = {},
		seenAt=0,aggroUntil=-math.huge,serial=serial,combatTarget=nil,combatOffset=nil,laneAssault=false,passUntil=0,passGoal=nil,passes=0 }
	records[model] = npc; active += 1
	model:SetAttribute("Lane", lane); model:SetAttribute("AIState", "Spawning")
	if root:CanSetNetworkOwnership() then root:SetNetworkOwner(nil) end
	Fighters.GetOrCreate(model)
	table.insert(npc.connections, humanoid.Died:Connect(function() dead(npc) end))
	table.insert(npc.connections, model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then AI.Remove(model) end
	end))
end
function AI.GetCount(): number return active end
function AI.Reset()
	running = false
	for model in records do AI.Remove(model) end
	table.clear(grid); table.clear(positions); table.clear(neighbors); table.clear(towerAttacks); active = 0
end
function AI.GetAll(): { [Model]: Minion } return records end
function AI.SetRunning(value: boolean)
	running = value
	if not value then
		for _, npc in records do
			npc.target = nil; npc.humanoid:MoveTo(npc.root.Position); npc.humanoid.WalkSpeed = 0
			npc.model:SetAttribute("CombatDisabled", true)
		end
	end
end
function AI.RemoveTeam(id: string)
	local remove = {}; for model, npc in records do if npc.teamId == id then table.insert(remove, model) end end
	for _, model in remove do AI.Remove(model) end
end
local function rebuildGrid()
	-- Reuse buckets but read live positions on every pass. Units knocked into
	-- another lane must affect its next collision and aggro queries immediately.
	for _, bucket in grid do
		table.clear(bucket)
		table.insert(spareBuckets, bucket)
	end
	table.clear(grid)
	local size = Config.SpatialCellSize
	for model, fighter in Fighters.GetAll() do
		if fighter.humanoid.Health > 0 and model.Parent then
			local p = fighter.root.Position
			local key = Vector3.new(math.floor(p.X / size), 0, math.floor(p.Z / size))
			local bucket = grid[key]
			if not bucket then
				bucket = table.remove(spareBuckets) or {}
				grid[key] = bucket
			end
			table.insert(bucket, model)
		end
	end
end
local function projectRoute(route: {Vector3}, position: Vector3): (number, number, Vector3)
	local bestDistance = math.huge
	local segment, fraction, closest = 1, 0, route[1] or position
	for i=1,#route-1 do
		local start = route[i]
		local delta = flat(route[i+1]-start)
		local lengthSquared = delta:Dot(delta)
		if lengthSquared == 0 then continue end
		local t = math.clamp(flat(position-start):Dot(delta)/lengthSquared,0,1)
		local point = start + delta*t
		local offset = flat(position-point)
		local distance = offset:Dot(offset)
		if distance < bestDistance then bestDistance,segment,fraction,closest = distance,i,t,point end
	end
	return segment,fraction,closest
end

local function projectCurrent(npc: Minion): (number, number, Vector3)
	local p = npc.root.Position
	if npc.projectedAt ~= p then
		npc.segment, npc.fraction, npc.road = projectRoute(npc.route, p)
		npc.projectedAt = p
	end
	return npc.segment, npc.fraction, npc.road
end

-- Lane actors share one exclusion list. Rebuild it on the next AI step
-- so respawns and newly joined players are accounted for.
local sight = RaycastParams.new()
sight.RespectCanCollide = true
local sightFolder: Instance? = nil
local excluded: {Instance} = {}
local specialSight = RaycastParams.new()
specialSight.RespectCanCollide = true
local function visible(npc: Minion, target: Model, position: Vector3): boolean
	local folder = npc.model.Parent :: Instance
	if sightFolder ~= folder then
		sightFolder = folder
		table.clear(excluded)
		table.insert(excluded, folder)
		for _, player in Players:GetPlayers() do
			if player.Character then table.insert(excluded, player.Character :: Model) end
		end
		sight.ExcludeInstances = excluded
	end
	local params = sight
	if target.Parent ~= folder and not table.find(excluded, target) then
		-- The tower, summon or other target must not block its own ray.
		table.insert(excluded, target)
		specialSight.ExcludeInstances = excluded
		table.remove(excluded)
		params = specialSight
	end
	local origin = npc.root.Position
	return workspace:Raycast(origin, position - origin, params) == nil
end
-- Mobile targets share one engagement anchor, even if a second fighter draws aggro.
local function mobileTarget(npc: Minion, model: Model, position: Vector3): boolean
	local kind = model:GetAttribute("EntityKind")
	if kind=="Tower" or kind=="Base" then return false end
	local lane = model:GetAttribute("Lane")
	if kind=="Minion" and lane and lane~=npc.lane then return false end
	local anchor = npc.engageFrom or npc.root.Position
	return flat(position-anchor).Magnitude<=Config.MaxPursuitDistance and Damage.CanDamage(npc.model,model)
end

local function displacedFromLane(npc: Minion): Vector3?
	local position=npc.root.Position
	local segment,t,point=projectCurrent(npc)
	if flat(position-point).Magnitude<=Config.MaxPursuitDistance then return nil end
	-- The last leg from the lane endpoint to the exposed core is also a valid push.
	if segment==#npc.route-1 and t==1 then
		for _,base in Bases.GetAll() do
			if base.teamId~=npc.teamId and Structures.CanReceive(base.model)
				and flat(position-base.root.Position).Magnitude<=Config.MaxPursuitDistance then return nil end
		end
	end
	return point
end

local function beginReturn(npc: Minion)
	local anchor = npc.engageFrom
	npc.engageFrom=nil; npc.lastSeen=nil; npc.aggroHero=nil
	reserve(npc, nil, nil); npc.passGoal=nil; npc.recoveryGoal=nil
	if not anchor then return end
	local segment,fraction,road=projectCurrent(npc)
	local startSegment,startFraction=projectRoute(npc.route,anchor)
	local backtracked=segment+fraction<startSegment+startFraction and flat(npc.root.Position-anchor).Magnitude>Config.Separation*1.5
	if backtracked or flat(npc.root.Position-road).Magnitude>MapConfig.LaneWidth/2 then
		npc.returnTo=anchor
	end
end

local function selectMobile(npc: Minion, now: number): Model?
	local origin = npc.root.Position
	local radius = npc.stats.DetectionRange
	local forced = npc.aggroHero
	if forced and now<npc.aggroUntil then
		local fighter = Fighters.Get(forced)
		if fighter and mobileTarget(npc,forced,fighter.root.Position) and visible(npc,forced,fighter.root.Position) then
			npc.lastSeen=fighter.root.Position; npc.seenAt=now
			return forced
		end
	end
	local expired = forced~=nil
	npc.aggroHero=nil
	local current=npc.target
	if current and npc.engageFrom and not expired then
		local fighter=Fighters.Get(current)
		if fighter and mobileTarget(npc,current,fighter.root.Position) then
			local position=fighter.root.Position
			if (position-origin).Magnitude<=radius and visible(npc,current,position) then
				npc.seenAt=now; npc.lastSeen=position
				return current
			end
			if npc.lastSeen and now-npc.seenAt<Config.AggroDuration and flat(npc.lastSeen-origin).Magnitude>Config.WaypointRadius then
				return current
			end
		end
	end
	local nearestNPC, nearestHero: Model? = nil,nil
	local npcDistance, heroDistance = math.huge,math.huge
	local minX,maxX=math.floor((origin.X-radius)/Config.SpatialCellSize), math.floor((origin.X+radius)/Config.SpatialCellSize)
	local minZ,maxZ=math.floor((origin.Z-radius)/Config.SpatialCellSize), math.floor((origin.Z+radius)/Config.SpatialCellSize)
	for x=minX,maxX do for z=minZ,maxZ do
		local bucket=grid[Vector3.new(x, 0, z)]
		if not bucket then continue end
		for _,model in bucket do
			-- Discard the local formation before expensive character, status
			-- and protection checks. All surviving candidates still go through CanDamage.
			local peer = records[model]
			if peer and (peer.teamId == npc.teamId or peer.lane ~= npc.lane) then continue end
			local fighter=Fighters.Get(model)
			if not fighter then continue end
			local position=fighter.root.Position
			local distance=(position-origin).Magnitude
			if distance>radius then continue end
			local minion=peer ~= nil or model:GetAttribute("EntityKind")=="Minion"
			if distance>=(if minion then npcDistance else heroDistance) then continue end
			if not mobileTarget(npc,model,position) or not visible(npc,model,position) then continue end
			if minion then nearestNPC,npcDistance=model,distance else nearestHero,heroDistance=model,distance end
		end
	end end
	local chosen=nearestNPC or nearestHero
	if chosen then
		npc.lastSeen=((chosen :: Model):FindFirstChild("HumanoidRootPart") :: BasePart).Position; npc.seenAt=now
	end
	return chosen
end

Damage.AttackAttempt.Event:Connect(function(attacker: Model, victim: Model)
	if not running or attacker:GetAttribute("EntityKind")~="Hero" or victim:GetAttribute("EntityKind")~="Hero" then return end
	local fighter=Fighters.Get(attacker)
	if not fighter then return end
	local now=workspace:GetServerTimeNow()
	for _,npc in records do
		if npc.deadAt or npc.returnTo or npc.teamId~=Teams.GetId(victim) or now<npc.aggroUntil+Config.AggroCooldown-Config.AggroDuration then continue end
		if (npc.root.Position-fighter.root.Position).Magnitude<=Config.HeroAggroRange and mobileTarget(npc,attacker,fighter.root.Position) then
			npc.aggroHero=attacker; npc.aggroUntil=now+Config.AggroDuration
		end
	end
end)

local function laneTower(npc: Minion): Model?
	for teamId in MapConfig.Teams :: {[string]: any} do
		if teamId == npc.teamId then continue end
		local tower = Structures.FrontTower(teamId, npc.lane)
		if tower and Damage.CanDamage(npc.model, tower.model) then return tower.model end
	end
	return nil
end
local function structureTarget(npc: Minion): Model?
	local origin=npc.root.Position
	-- Once a wave reaches its lane defenses, the newly unlocked tower is its
	-- objective even beyond local detection range. Never return to an old waypoint.
	local ownTower = laneTower(npc)
	if ownTower then
		local root=ownTower.PrimaryPart
		if root and (npc.laneAssault or (root.Position-origin).Magnitude<=math.max(npc.stats.DetectionRange,Config.StructureDetectionRange)) then return ownTower end
	end
	local selected: Model? = nil; local distance=math.huge
	for _, base in Bases.GetAll() do
		local separation = (base.root.Position - origin).Magnitude
		if separation <= npc.stats.AttackRange and separation < distance and Damage.CanDamage(npc.model, base.model) then
			selected = base.model; distance = separation
		end
	end
	return selected
end
local function baseGoal(npc: Minion): Vector3?
	local tower = laneTower(npc)
	if tower and tower.PrimaryPart then return tower.PrimaryPart.Position end
	local coreGoal: Vector3? = nil; local coreDistance = math.huge
	for _, base in Bases.GetAll() do
		if Teams.IsActive(base.teamId) and base.teamId ~= npc.teamId and Structures.CanReceive(base.model) then
			local distance = (base.root.Position - npc.root.Position).Magnitude
			if distance < coreDistance then coreGoal = base.root.Position; coreDistance = distance end
		end
	end
	return coreGoal
end
-- AI.Update runs synchronously. Reuse the same nearby candidates for both
-- congestion and steering, including across negative cell boundaries.
local function collectNeighbors(npc: Minion): boolean
	table.clear(neighbors)
	local origin = npc.root.Position
	local radius, size = Config.AvoidanceRadius, Config.SpatialCellSize
	local congestion = false
	for x = math.floor((origin.X-radius)/size), math.floor((origin.X+radius)/size) do
		for z = math.floor((origin.Z-radius)/size), math.floor((origin.Z+radius)/size) do
			local bucket = grid[Vector3.new(x, 0, z)]
			if not bucket then continue end
			for _, model in bucket do
				local peer = records[model]
				if not peer or peer == npc or peer.deadAt then continue end
				local delta = peer.root.Position - origin
				local height = math.abs(delta.Y)
				if height > 4 or flat(delta).Magnitude >= radius then continue end
				-- At exactly four studs only steering applies.
				if height < 4 then congestion = true end
				table.insert(neighbors, peer)
			end
		end
	end
	return congestion
end
-- Scratch data for one synchronous AI pass. Bind after collision group
-- registration and refresh exclusions when switching between arenas.
local rings: {[number]: {[number]: {Vector3}}} = {}
local function ringOffsets(radius: number, count: number): {Vector3}
	local byCount = rings[radius]
	if not byCount then byCount = {}; rings[radius] = byCount end
	local cached = byCount[count]
	if cached then return cached end
	local points: {Vector3} = {}
	for i = 0, count - 1 do
		local angle = i * 2 * math.pi / count
		points[i + 1] = Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
	end
	byCount[count] = points
	return points
end

local distances: {number} = {}
local bodySize = Vector3.new(Config.BodyDiameter,4,Config.BodyDiameter)
local overlap = OverlapParams.new()
overlap.RespectCanCollide = true
overlap.MaxParts = 1
local steerParams = RaycastParams.new()
steerParams.RespectCanCollide = true
local queryFolder: Instance? = nil
local function bindFolder(folder: Instance)
	if queryFolder == folder then return end
	queryFolder = folder
	overlap.CollisionGroup = "SurvivalMinions"
	steerParams.CollisionGroup = "SurvivalMinions"
	overlap.ExcludeInstances = {folder}
	steerParams.ExcludeInstances = {folder}
end
local function combatGoal(npc: Minion, target: Model, center: Vector3): Vector3?
	if npc.combatTarget~=target then
		reserve(npc, target, nil);npc.passUntil=0;npc.passGoal=nil;npc.recoveryUntil=0
	end
	bindFolder(npc.model.Parent :: Instance)
	local group = positions[target]
	local function free(offset: Vector3): boolean
		if group then
			for other, occupied in group do
				if other ~= npc and (offset - occupied).Magnitude < Config.Separation then return false end
			end
		end
		return #workspace:GetPartBoundsInBox(CFrame.new(center+offset),bodySize,overlap)==0
	end
	local origin = npc.root.Position
	local function distance(offset: Vector3): number
		return flat(center + offset - origin).Magnitude
	end
	local radius=npc.stats.AttackRange-.6
	if npc.combatOffset and npc.combatOffset.Magnitude<=radius+.01 and free(npc.combatOffset) then return center+npc.combatOffset end
	-- Full melee positions must not strand the rest of a wave at the old tower.
	-- Reserve spaced waiting rings and promote them as inner positions become free.
	for ring=0,3 do
		if ring>0 and npc.combatOffset and math.abs(npc.combatOffset.Magnitude-(radius+ring*Config.Separation))<.01
			and free(npc.combatOffset) then return center+npc.combatOffset end
		local best = Slots.nearest(ringOffsets(radius + ring*Config.Separation, 12 + ring*6), distance, free, distances)
		if best then reserve(npc, target, best);return center+best end
	end
	reserve(npc, target, nil);return nil
end
local function steer(npc: Minion, goal: Vector3): Vector3
	local delta=flat(goal-npc.root.Position);if delta.Magnitude<.2 then return goal end
	local forward=delta.Unit;local force=Vector3.zero
	for _, peer in neighbors do
		local away=flat(npc.root.Position-peer.root.Position);local distance=away.Magnitude
		if distance<.01 then away=Vector3.new(if npc.serial<peer.serial then -1 else 1,0,0);distance=.01 end
		if distance<Config.Separation then force+=away.Unit*((Config.Separation-distance)/Config.Separation)*2 end
		local ahead=-away:Dot(forward)
		if ahead>0 and ahead<Config.AvoidanceRadius and (away+forward*ahead).Magnitude<Config.BodyDiameter then
			local side=if npc.serial%2==0 then 1 else -1
			force+=Vector3.new(-forward.Z,0,forward.X)*side*(1-distance/Config.AvoidanceRadius)
		end
	end
	local direction=forward+force
	-- The far side of a tower needs a route beside its solid base, not MoveTo
	-- through its center. Keep the detour outside the full horizontal footprint.
	bindFolder(npc.model.Parent :: Instance)
	local hit=workspace:Blockcast(CFrame.new(npc.root.Position),bodySize,forward*math.min(delta.Magnitude,6),steerParams)
	if hit and hit.Instance:IsA("BasePart") then
		local obstacle=hit.Instance;local radial=flat(npc.root.Position-obstacle.Position)
		if radial.Magnitude>.1 then
			local toward=flat(goal-obstacle.Position)
			local cross=radial.X*toward.Z-radial.Z*toward.X
			local side=if math.abs(cross)>.1 then (if cross>0 then 1 else -1) else (if npc.serial%2==0 then 1 else -1)
			local clearance=Vector2.new(obstacle.Size.X,obstacle.Size.Z).Magnitude/2+Config.BodyDiameter/2+.4
			local tangent=Vector3.new(-radial.Unit.Z,0,radial.Unit.X)*side
			local around=obstacle.Position+radial.Unit*clearance+tangent*3
			direction=flat(around-npc.root.Position).Unit+force*.4
		end
	end
	return if direction.Magnitude>.1 then npc.root.Position+direction.Unit*math.min(delta.Magnitude,6) else npc.root.Position
end
-- Stop on arrival, then only issue a new stop if displaced. Repeated
-- MoveTo(root.Position) for tiny physics jitter rewrites WalkToPoint.
local function stop(npc: Minion, mode: string, now: number)
	local p = npc.root.Position
	if npc.mode ~= mode or (npc.humanoid.WalkToPoint - p).Magnitude > .25 then
		npc.humanoid:MoveTo(p)
	end
	setMode(npc, mode)
	npc.progressAt = now
end
local function move(npc: Minion, goal: Vector3, now: number)
	setMode(npc, "Moving")
	local displacement = (npc.root.Position - npc.lastPosition) * Vector3.new(1, 0, 1)
	if displacement.Magnitude >= Config.ProgressDistance then
		npc.lastPosition = npc.root.Position; npc.progressAt = now
	end
	local congestion = collectNeighbors(npc)
	-- A stationary ally must not suppress recovery forever. Use a short, stable
	-- passing maneuver while retaining collisions and the lane objective.
	if congestion and now-npc.progressAt>=1.2 and now>=npc.passUntil then
		local delta=flat(goal-npc.root.Position)
		if delta.Magnitude>.1 then
			npc.passes+=1
			local side=if (npc.serial+npc.passes)%2==0 then 1 else -1
			npc.passGoal=npc.root.Position+Vector3.new(-delta.Unit.Z,0,delta.Unit.X)*side*Config.Separation+delta.Unit*2
			npc.passUntil=now+1;npc.progressAt=now
		end
	end
	if now - npc.progressAt >= Config.StuckTime and not congestion then
		npc.recoveries += 1; npc.progressAt = now
		if npc.recoveries > Config.MaxRecoveryAttempts then
			warn(string.format("[Minions] Despawn stuck %s lane=%s waypoint=%d", npc.model.Name, npc.lane, npc.waypoint))
			AI.Remove(npc.model); return
		end
		local delta = goal - npc.root.Position
		local side = Vector3.new(-delta.Z, 0, delta.X)
		if side.Magnitude > 0.01 then side = side.Unit else side = Vector3.zAxis end
		npc.recoveryGoal = npc.root.Position + side * Config.RecoveryOffset * (if npc.recoveries % 2 == 1 then 1 else -1)
		npc.recoveryUntil = now + 1
		warn(string.format("[Minions] Recovery %d/%d: %s %s", npc.recoveries, Config.MaxRecoveryAttempts, npc.model.Name, npc.lane))
	end
	local destination=if now<npc.passUntil and npc.passGoal then npc.passGoal
		elseif now < npc.recoveryUntil and npc.recoveryGoal then npc.recoveryGoal else goal
	npc.humanoid:MoveTo(steer(npc,destination))
end
-- Project onto the lane polyline. Between distant towers keep every bend;
-- a global assault objective must never turn into a shortcut through the jungle.
local function laneGoal(npc: Minion, objective: Vector3?): Vector3?
	local segment,t=projectCurrent(npc)
	if objective then
		local targetSegment=projectRoute(npc.route,objective)
		if targetSegment<=segment then return nil end
	end
	local index=math.max(npc.waypoint,segment+1)
	if t>.97 then index=math.max(index,segment+2) end
	if index>#npc.route then return nil end
	if npc.waypoint~=index then npc.waypoint=index;npc.recoveries=0 end
	local point=npc.route[index];local direction=flat(point-npc.route[index-1]).Unit
	return point+Vector3.new(-direction.Z,0,direction.X)*((npc.model:GetAttribute("LaneOffset") or 0) :: number)
end
function AI.Update(now: number, lane: string?)
	-- Corpse cleanup also runs after the match has stopped.
	local remove = {}
	for model, npc in records do
		if (not lane or npc.lane == lane) and npc.deadAt and now - npc.deadAt >= Config.CorpseLifetime then table.insert(remove, model) end
	end
	for _, model in remove do AI.Remove(model) end
	if not running or active == 0 then return end
	sightFolder = nil
	rebuildGrid()
	for model, npc in records do
		if lane and npc.lane ~= lane then continue end
		if npc.deadAt or now - npc.spawnedAt < Config.SpawnGrace then continue end
		if npc.humanoid.Health <= 0 then dead(npc); continue end
		if npc.root.Position.Y < MapConfig.Origin.Y - 15 then AI.Remove(model); continue end
		local fighter = Fighters.Get(model)
		if not fighter or fighter.logic.mode == "Stunned" or (fighter.sleep and fighter.sleep.active) then
			npc.progressAt = now; npc.lastPosition = npc.root.Position; continue
		end
		if not Damage.CanAct(model) then continue end
		local target: Model?=nil
		if not npc.engageFrom and not npc.returnTo then npc.returnTo=displacedFromLane(npc) end
		if not npc.returnTo then
			target=selectMobile(npc,now)
			if target then
				if not npc.engageFrom then npc.engageFrom=npc.root.Position end
			elseif npc.engageFrom then beginReturn(npc) end
		end
		if npc.returnTo then
			local home=npc.returnTo
			npc.target=nil
			if flat(npc.root.Position-home).Magnitude>Config.Separation*1.5 then
				move(npc,home,now);continue
			end
			npc.returnTo=nil
		end
		if not target then target=structureTarget(npc) end
		npc.target = target
		local goal: Vector3? = nil
		if target then
			if target:GetAttribute("EntityKind")=="Tower" and target:GetAttribute("Lane")==npc.lane then npc.laneAssault=true end
			local targetRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart
			local position=targetRoot.Position
			if npc.engageFrom and npc.lastSeen and npc.seenAt<now then
				move(npc,npc.lastSeen,now);continue
			end
			if target:GetAttribute("EntityKind")=="Tower" and target:GetAttribute("Lane")==npc.lane and flat(position-npc.root.Position).Magnitude>30 then
				local routeGoal=laneGoal(npc,position)
				if routeGoal then
					reserve(npc, nil, nil)
					move(npc,routeGoal,now);continue
				end
			end
			-- Mobile selection already tested this line of sight in the same pass.
			local seen = npc.engageFrom ~= nil and npc.seenAt == now and npc.lastSeen == position
			if (position - npc.root.Position).Magnitude <= npc.stats.AttackRange and (seen or visible(npc, target, position)) then
				reserve(npc, target, flat(npc.root.Position-position))
				npc.passGoal=nil; npc.recoveryGoal=nil
				local facing = faceTarget(npc, targetRoot)
				stop(npc, "Attacking", now)
				if now >= npc.nextAttack then
					local damage = npc.stats.Damage
					if target:GetAttribute("EntityKind") == "Tower" then
						local slots = towerAttacks[target]
						if not slots then slots = {Melee={}, Ranged={}}; towerAttacks[target] = slots end
						local base = Config.Types[npc.kind]
						if not Pacing.claimTowerAttack(slots[npc.kind], towerSlots[npc.kind], now, base.AttackCooldown) then continue end
						damage = base.Damage
					elseif records[target] then
						-- Jungle units share EntityKind = "Minion" but are outside the lane registry.
						damage = Config.damageAgainstMinion(npc.kind, damage)
					end
					local delay = npc.stats.AttackCooldown/KunaiSlow.multiplier(model,now)/((model:GetAttribute("MistAttackRate") or 1) :: number)
					npc.nextAttack = now + delay
					-- Presentation timestamp only; the existing server damage/cooldown stays authoritative.
					if npc.kind == "Melee" then
						model:SetAttribute("MinionBackhand", model:GetAttribute("MinionBackhand") == false)
					end
					if npc.attackDelay ~= delay then
						npc.attackDelay = delay
						model:SetAttribute("MinionAttackDelay", delay)
					end
					model:SetAttribute("MinionAttackAt", now)
					local humanoid = target:FindFirstChildOfClass("Humanoid")
					if humanoid and Damage.ApplyAttack(model, humanoid, damage) > 0 then
						local origin = facing.Position
						if npc.kind == "Ranged" then
							local delta = position - origin
							local distance = flat(delta).Magnitude
							local pitch = Poses.AimPitch(delta.Y, distance)
							local offset = Vector3.new(Poses.LaunchOffset(pitch))
							-- A point-blank shot must not start on the far side of its victim.
							origin = facing * (offset * math.min(1, distance * .85 / -offset.Z))
						end
						AI.Shot:Fire(origin, position, npc.kind, npc.teamId, target, model:GetAttribute("RoundId"))
					end
				end
				continue
			end
			goal = combatGoal(npc,target,position)
			if goal and flat(goal-npc.root.Position).Magnitude<.8 and (position-npc.root.Position).Magnitude>npc.stats.AttackRange then
				-- An occupied melee front has a real waiting position. Arrival is
				-- progress, not a stuck MoveTo that should eventually delete the unit.
				stop(npc, "Waiting", now)
				npc.passUntil=0;npc.recoveryUntil=0;continue
			end
		else
			reserve(npc, nil, nil)
			goal = laneGoal(npc,nil) or baseGoal(npc)
		end
		if goal then move(npc, goal, now)
		else stop(npc, "Waiting", now) end
	end
end
return AI
