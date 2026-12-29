--!strict
local KunaiSlow=require(script.Parent.KunaiSlow)
local Pathfinding = game:GetService("PathfindingService")
local Policy = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Abilities.CloneNavigationPolicy)
export type Agent = {
	model: Model, root: BasePart, clock: Policy.Clock, target: Model?, slot: number?, goal: Vector3?,
	waypoints: { Vector3 }, waypoint: number, pathGoal: Vector3?, nextSlot: number,
	formationTarget: Model?, frontline: boolean?, flank: Vector3?,
	restingAt: Vector3?, escortAnchor: Vector3?, bestGap: number, improvedAt: number,
	progressAt: number, progressPosition: Vector3, failures: number, serial: number, groundOffset: number, queued: boolean, fallSpeed: number,
}
local Stream = require(script.Parent.NpcStream)
local Grid = require(script.Parent.UnitGrid)
local Navigation = {}
local reservations: {[Model]: {[number]: Agent}} = {}
local function claim(agent: Agent, slot: number?)
	local target = agent.target
	if target then
		local seats = reservations[target]
		if seats and agent.slot then
			seats[agent.slot] = nil
			if not next(seats) then reservations[target] = nil end
		end
		if slot then
			if not reservations[target] then reservations[target] = {} end
			reservations[target][slot] = agent
		end
	end
	agent.slot = slot
end
local agents: { [Model]: Agent } = {}
-- All registered agents are excluded for the same owner/target pair.
local filters: {[Model]: {[Model]: RaycastParams}} = {}
local waiting: { { agent: Agent, generation: number, ray: RaycastParams } } = {}
local serial, active, nextRequest = 0, 0, 0
local function flat(v: Vector3): Vector3 return v * Vector3.new(1, 0, 1) end
local function unqueue(agent: Agent)
	agent.queued = false
	for index = #waiting, 1, -1 do if waiting[index].agent == agent then table.remove(waiting, index) end end
end
function Navigation.Register(model: Model, root: BasePart, humanoid: Humanoid, groundOffset: number?)
	Grid.track(model,root,humanoid)
	if model:GetAttribute("NpcSkin") then Stream.track(model,root,humanoid) end
	table.clear(filters)
	serial += 1
	agents[model] = { model = model, root = root, clock = Policy.new(), target = nil, slot = nil, goal = nil,
		formationTarget = nil, frontline = nil, flank = nil,
		restingAt=nil, escortAnchor=nil, bestGap=math.huge, improvedAt=0,
		waypoints = {}, waypoint = 1, pathGoal = nil, nextSlot = 0, progressAt = 0,
		progressPosition = root.Position, failures = 0, serial = serial, fallSpeed = 0,
		groundOffset = groundOffset or math.max(humanoid.HipHeight + root.Size.Y / 2, math.max(4, root.Size.Y) / 2 + 0.05), queued = false }
end
function Navigation.Remove(model: Model)
	local agent = agents[model]; if not agent then return end
	claim(agent,nil); Policy.cancel(agent.clock); unqueue(agent); agents[model] = nil
	table.clear(filters)
end
-- A windup pauses following without giving another clone this fighting slot.
function Navigation.Hold(model: Model)
	local agent = agents[model]
	if agent then agent.progressAt = workspace:GetServerTimeNow() end
	if model:GetAttribute("NpcSkin") then
		Stream.move(model,Vector3.zero)
	elseif model:GetAttribute("SummonMoving") ~= false then
		model:SetAttribute("SummonMoving", false)
	end
end

function Navigation.Stop(model: Model)
	local agent = agents[model]; if not agent then return end
	if Policy.change(agent.clock, "idle") then
		claim(agent,nil); agent.target = nil; agent.goal = nil; table.clear(agent.waypoints); agent.pathGoal = nil; unqueue(agent)
	end
	Navigation.Hold(model)
end
function Navigation.SetFrontline(model: Model, target: Model, frontline: boolean, flank: Vector3?)
	local agent = agents[model]; if not agent then return end
	agent.flank = flank
	if agent.formationTarget == target and agent.frontline == frontline then return end
	agent.formationTarget = target; agent.frontline = frontline
	claim(agent,nil); agent.goal = nil; agent.nextSlot = 0; agent.pathGoal = nil
	table.clear(agent.waypoints); unqueue(agent)
	Policy.change(agent.clock, tostring(agent.clock.generation + 1))
	model:SetAttribute("SummonFrontline", frontline)
end
function Navigation.CanStrike(model: Model, target: Model): boolean
	local agent = agents[model]
	return agent ~= nil and agent.formationTarget == target and agent.frontline == true
		and agent.target == target
end
local function parameters(agent: Agent, owner: Model, target: Model): RaycastParams
	local byTarget = filters[owner]
	if not byTarget then
		byTarget = setmetatable({}, {__mode = "kv"}) :: {[Model]: RaycastParams}
		filters[owner] = byTarget
	end
	local cached = byTarget[target]
	if cached then return cached end
	local excluded: { Instance } = { owner, target }
	-- Registered clones and Gamakichi use explicit body clearance/peer avoidance.
	-- Terrain probes ignore creature contact hulls and other navigation agents.
	for model in agents do table.insert(excluded, model) end
	local ray = RaycastParams.new(); ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = excluded; ray.RespectCanCollide = true
	ray.CollisionGroup = "SurvivalSummons"
	byTarget[target] = ray
	return ray
end
-- Wide summons meet a raised lane with their toes before their center ray does.
-- Sweep a shallow foot plate; do not use the visual mesh or ignore world collision.
local stepHeight = .65
local function support(agent: Agent, point: Vector3, lift: number, drop: number, ray: RaycastParams): Vector3?
	local feet = Vector3.new(math.max(2.2,agent.root.Size.X)-.04,.04,math.max(2.2,agent.root.Size.Z)-.04)
	local from = point + Vector3.new(0,-agent.groundOffset+lift+.04,0)
	local hit = workspace:Blockcast(CFrame.new(from),feet,Vector3.new(0,-(lift+drop+.04),0),ray)
	if not hit or hit.Normal.Y < .7 then return nil end
	return Vector3.new(point.X,hit.Position.Y+agent.groundOffset,point.Z)
end
-- Anchored navigation rigs need explicit gravity, including while holding/stunned.
-- Sweep the feet to the floor; never teleport an airborne spawn to its destination.
function Navigation.Settle(model: Model, owner: Model, delta: number): boolean
	local agent = agents[model]; if not agent then return false end
	local dt = math.clamp(delta, 0, .1)
	local fall = agent.fallSpeed * dt + workspace.Gravity * dt * dt / 2
	local ray = parameters(agent, owner, owner)
	local position = agent.root.Position
	local floor = support(agent,position,.08,fall+.15,ray)
	if floor then
		local y = floor.Y
		if math.abs(y - position.Y) > .001 then model:PivotTo(model:GetPivot() + Vector3.new(0, y - position.Y, 0)) end
		agent.fallSpeed = 0; model:SetAttribute("SummonGrounded", true)
		return true
	end
	agent.fallSpeed += workspace.Gravity * dt
	model:PivotTo(model:GetPivot() - Vector3.new(0, fall, 0))
	model:SetAttribute("SummonGrounded", false)
	return false
end
local function ground(agent: Agent, point: Vector3, ray: RaycastParams): Vector3?
	return support(agent,point,stepHeight,8,ray)
end
local function bodySize(agent: Agent): Vector3
	-- Low-profile animals need clearance above their feet even when their hitbox is taller.
	local height = math.min(math.max(4, agent.root.Size.Y), 2 * agent.groundOffset - .04)
	return Vector3.new(math.max(2.2, agent.root.Size.X), height, math.max(2.2, agent.root.Size.Z))
end
-- Each immutable ray filter has a matching overlap filter. Weak keys let
-- both go away together when an agent is registered or removed.
local overlaps: {[RaycastParams]: OverlapParams} = setmetatable({}, {__mode="k"}) :: any
local function bodyClear(agent: Agent, point: Vector3, ray: RaycastParams): boolean
	local overlap = overlaps[ray]
	if not overlap then
		overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Exclude
		overlap.FilterDescendantsInstances = ray.FilterDescendantsInstances
		overlap.RespectCanCollide = true
		overlap.CollisionGroup = ray.CollisionGroup
		overlap.MaxParts = 4
		overlaps[ray] = overlap
	end
	local size=bodySize(agent)
	local hits=workspace:GetPartBoundsInBox(CFrame.new(point),size,overlap)
	if #hits>=overlap.MaxParts then return false end
	for _,part in hits do
		-- The bounding box of a ramp also contains the air above its slope.
		-- Only discard a wedge if the entire body is above its inclined plane.
		if not part:IsA("WedgePart") then return false end
		local cf=part.CFrame
		local normal=cf.UpVector+cf.LookVector*(part.Size.Y/part.Size.Z)
		local extent=(math.abs(normal.X)*size.X+math.abs(normal.Y)*size.Y+math.abs(normal.Z)*size.Z)*.5
		if (point-part.Position):Dot(normal)<=extent then return false end
	end
	return true
end
local function floorPoint(agent:Agent,position:Vector3,ray:RaycastParams):Vector3?
 local hit=workspace:Raycast(position+Vector3.yAxis*6,-Vector3.yAxis*18,ray)
 return if hit and hit.Normal.Y>=.7 then Vector3.new(position.X,hit.Position.Y+agent.groundOffset,position.Z) else nil
end
function Navigation.GroundPoint(model:Model,owner:Model,target:Model,position:Vector3):Vector3?
 local agent=agents[model]
 return if agent then floorPoint(agent,position,parameters(agent,owner,target)) else nil
end
-- Spawn searches nearby clear ground instead of clamping into a wall/floor overlap.
-- RespectCanCollide ignores visual grass and foliage, while retaining actual terrain.
function Navigation.Place(model:Model,owner:Model,origin:CFrame,distance:number):boolean
 local agent=agents[model];if not agent then return false end
 local ray=parameters(agent,owner,owner)
 for _,radius in {distance,distance+4,math.max(2,distance-3),distance+8} do
  for index=0,11 do
   local angle=index*math.pi/6
   local raw=(origin*CFrame.new(math.cos(angle)*radius,0,math.sin(angle)*radius)).Position
   local point=floorPoint(agent,raw,ray)
   if point and bodyClear(agent,point,ray) and not workspace:Raycast(origin.Position,point-origin.Position,ray) then
    model:PivotTo(CFrame.new(point)*origin.Rotation);return true
   end
  end
 end
 -- Airborne/fully enclosed spawn: gravity settles it as soon as clear ground exists.
 model:PivotTo(origin+CFrame.new(0,agent.groundOffset,0).Position);return false
end
local function clear(agent: Agent, origin: Vector3, goal: Vector3, ray: RaycastParams): boolean
	local delta = goal - origin
	if delta.Magnitude < 0.001 then return true end
	return workspace:Blockcast(CFrame.new(origin), bodySize(agent), delta, ray) == nil
end
local function stepClear(agent: Agent, origin: Vector3, goal: Vector3, ray: RaycastParams): boolean
	if clear(agent,origin,goal,ray) then return true end
	-- Raise / move / lower is a swept route over a small curb, never through a wall.
	if math.abs(goal.Y-origin.Y)>stepHeight then return false end
	local y=math.max(origin.Y,goal.Y)+stepHeight
	local up=Vector3.new(origin.X,y,origin.Z);local across=Vector3.new(goal.X,y,goal.Z)
	return clear(agent,origin,up,ray) and bodyClear(agent,up,ray)
		and clear(agent,up,across,ray) and bodyClear(agent,across,ray) and clear(agent,across,goal,ray)
end
local function available(agent: Agent, target: Model, index: number): boolean
	local seats = reservations[target]
	return not seats or not seats[index] or seats[index]==agent
end
local function chooseGoal(agent: Agent, target: Model, destination: BasePart, radius: number, ray: RaycastParams, now: number): Vector3?
	local center = destination.Position
	-- A tall summon probing from a short target's pivot can start below
	-- the floor. Raise the slot probe, never the actual step height.
	local lift = stepHeight + math.max(0, agent.groundOffset - destination.Size.Y/2)
	local function candidate(index: number): Vector3?
		if agent.formationTarget == target and agent.frontline ~= nil
			and (index <= Policy.SlotsPerRing) ~= agent.frontline then return nil end
		if not available(agent, target, index) then return nil end
		local x, z = Policy.slot(index, radius, Policy.RingSpacing)
		local point = support(agent, center + Vector3.new(x, 0, z), lift, 8, ray)
		if not point then return nil end
		-- Blockcast omits initial overlap, so also validate destination body bounds.
		if not bodyClear(agent, point, ray) then return nil end
		if workspace:Raycast(point, center - point, ray) then return nil end
		return point
	end
	if now < agent.nextSlot then
		-- A blocked ring used to repeat up to 80 probes on every frame.
		if not agent.goal then return nil end
		-- Translate the existing slot with a moving target between selection ticks.
		if agent.slot then
			local x, z = Policy.slot(agent.slot, radius, Policy.RingSpacing)
			return Vector3.new(center.X + x, agent.goal.Y, center.Z + z)
		end
		return agent.goal
	end
	agent.nextSlot = now + Policy.SlotInterval
	if agent.slot and agent.failures < 2 then
		-- A settled waiting clone must claim newly freed inner positions instead
		-- of keeping its outer reservation forever after a front clone dies.
		local innerBest: Vector3? = nil; local innerSlot: number? = nil; local innerDistance = math.huge
		for index = 1, math.floor((agent.slot - 1) / Policy.SlotsPerRing) * Policy.SlotsPerRing do
			local point = candidate(index)
			if point then
				local distance = flat(point-agent.root.Position).Magnitude
				if distance < innerDistance then innerBest = point; innerSlot = index; innerDistance = distance end
			end
			if index % Policy.SlotsPerRing == 0 and innerBest then break end
		end
		if innerBest then claim(agent,innerSlot); return innerBest end
		local point = candidate(agent.slot); if point then return point end
	end
	local best: Vector3? = nil; local bestSlot: number? = nil; local bestScore = math.huge
	-- Attack positions plus waiting rings for mass-clone casts. Occupied
	-- slots do not query geometry; stop after the first ring with a usable slot.
	for index = 1, 80 do
		local point = candidate(index)
		if point then
			local score = flat(point - agent.root.Position).Magnitude + math.floor((index - 1) / Policy.SlotsPerRing) * 20
			local flank = agent.flank
			if flank and agent.formationTarget==target then
				score -= flat(point-center):Dot(flank)*2
			end
			if index == agent.slot and agent.failures >= 2 then score += 100 end
			if score < bestScore then best = point; bestSlot = index; bestScore = score end
		end
		if index % Policy.SlotsPerRing == 0 and best then break end
	end
	claim(agent,bestSlot); agent.failures = 0
	return best
end
-- Roblox's navmesh can omit collidable parts inside Humanoid models (towers).
-- Build a small visibility graph around blockers actually hit by our body sweep.
-- Grounded corners and every edge use the same clearance rules as movement.
local function physicsRoute(agent: Agent, origin: Vector3, goal: Vector3, ray: RaycastParams): { Vector3 }?
	local nodes = { origin, goal }
	local edges: { { [number]: number } } = { {}, {} }
	local blockers: { BasePart } = {}
	local seen: { [BasePart]: boolean } = {}
	local function connect(a: number, b: number)
		if stepClear(agent, nodes[a], nodes[b], ray) then
			local distance = (nodes[a] - nodes[b]).Magnitude
			edges[a][b] = distance; edges[b][a] = distance
		else
			-- Lift above walkable curbs before identifying the solid obstacle.
			local hit = workspace:Blockcast(CFrame.new(nodes[a] + Vector3.new(0, stepHeight, 0)),
				bodySize(agent), nodes[b] - nodes[a], ray)
			if hit and hit.Instance:IsA("BasePart") and not seen[hit.Instance] then
				seen[hit.Instance] = true; table.insert(blockers, hit.Instance)
			end
		end
	end
	local function shortest(): { Vector3 }?
		local distances: { [number]: number } = { [1] = 0 }
		local previous: { [number]: number } = {}
		local visited: { [number]: boolean } = {}
		for _ = 1, #nodes do
			local selected: number? = nil; local best = math.huge
			for index, distance in distances do
				if not visited[index] and distance < best then selected = index; best = distance end
			end
			if not selected then return nil end
			if selected == 2 then
				local route = {}; local index = 2
				while index ~= 1 do table.insert(route, 1, nodes[index]); index = previous[index] end
				table.insert(route, 1, origin); return route
			end
			visited[selected] = true
			for neighbor, length in edges[selected] do
				if best + length < (distances[neighbor] or math.huge) then
					distances[neighbor] = best + length; previous[neighbor] = selected
				end
			end
		end
		return nil
	end
	connect(1, 2)
	-- Bounded work: at most 26 nodes. Complex terrain still uses the navmesh.
	for obstacleIndex = 1, 6 do
		local obstacle = blockers[obstacleIndex]; if not obstacle then break end
		local cf, half = obstacle.CFrame, obstacle.Size / 2
		local extentX = math.abs(cf.RightVector.X)*half.X + math.abs(cf.UpVector.X)*half.Y + math.abs(cf.LookVector.X)*half.Z
		local extentZ = math.abs(cf.RightVector.Z)*half.X + math.abs(cf.UpVector.Z)*half.Y + math.abs(cf.LookVector.Z)*half.Z
		local extent = Vector3.new(extentX + bodySize(agent).X/2 + .45, 0, extentZ + bodySize(agent).Z/2 + .45)
		for _, sign in { Vector3.new(-1,0,-1), Vector3.new(-1,0,1), Vector3.new(1,0,-1), Vector3.new(1,0,1) } do
			local point = ground(agent, Vector3.new(cf.X, origin.Y, cf.Z) + extent*sign, ray)
			if point and bodyClear(agent, point, ray) then
				table.insert(nodes, point); edges[#nodes] = {}
				for index = 1, #nodes - 1 do connect(index, #nodes) end
			end
		end
		local route = shortest(); if route then return route end
		task.wait()
		if agents[agent.model] ~= agent then return nil end
	end
	return nil
end
local function request(requester: Agent, now: number, ray: RaycastParams)
	if not requester.queued and Policy.canRequest(requester.clock, now) then
		requester.queued = true
		table.insert(waiting, { agent = requester, generation = requester.clock.generation, ray = ray })
	end
	if active >= Policy.MaxConcurrent or now < nextRequest then return end
	local selected: Agent? = nil
	while #waiting > 0 do
		local entry = table.remove(waiting, 1); assert(entry); local candidate = entry.agent
		if entry.generation == candidate.clock.generation and candidate.queued and agents[candidate.model] == candidate then
			candidate.queued = false
			if candidate.goal and Policy.canRequest(candidate.clock, now) then selected = candidate; ray = entry.ray; break end
		end
	end
	if not selected or not selected.goal then return end
	local agent, goal = selected, selected.goal
	nextRequest = now + Policy.RequestInterval; active += 1
	local generation = Policy.begin(agent.clock, now)
	local origin = agent.root.Position
	agent.pathGoal = goal
	task.spawn(function()
		local points: { Vector3 } = {}
		local path: Path? = nil
		local ok = pcall(function()
			-- Circumscribe the rectangular body so corners clear diagonal turns.
			local size = bodySize(agent)
			local computed = Pathfinding:CreatePath({ AgentRadius = math.sqrt(size.X*size.X + size.Z*size.Z)/2 + .2,
				AgentHeight = math.max(5, agent.root.Size.Y), AgentCanJump = false, AgentCanClimb = false, WaypointSpacing = 3 })
			path = computed; computed:ComputeAsync(origin, goal)
			if agents[agent.model] ~= agent or agent.clock.generation ~= generation then return end
			if computed.Status == Enum.PathStatus.Success then
				table.insert(points, origin)
				for index, waypoint in computed:GetWaypoints() do
					if index == 1 then continue end
					local point = ground(agent, waypoint.Position + Vector3.new(0, agent.groundOffset, 0), ray)
					if waypoint.Action ~= Enum.PathWaypointAction.Walk or not point or not bodyClear(agent, point, ray)
						or not stepClear(agent, points[#points], point, ray) then table.clear(points); break end
					table.insert(points, point)
				end
			end
			if #points < 2 then
				local detour = physicsRoute(agent, origin, goal, ray)
				if detour then points = detour end
			end
		end)
		if path then path:Destroy() end
		active -= 1
		local accepted = Policy.finish(agent.clock, generation, workspace:GetServerTimeNow(), ok and #points > 1)
		if not accepted or agents[agent.model] ~= agent then return end
		-- A completed calculation for an old moving goal cannot replace the current route.
		if not agent.goal or flat(agent.goal - goal).Magnitude > Policy.GoalDrift then agent.pathGoal = nil; return end
		if ok and #points > 1 then
			agent.waypoints = points; agent.waypoint = 2
		else
			table.clear(agent.waypoints); agent.pathGoal = nil; agent.failures += 1
		end
	end)
end
-- Player-sized NPCs keep normal Humanoid locomotion and collision. Use the
-- same bounded route queue as summons only when a walk stops making progress.
function Navigation.walkGoal(model: Model, target: Model?, goal: Vector3, now: number): Vector3
	local agent = assert(agents[model])
	local p = agent.root.Position
	local gap = flat(goal-p).Magnitude
	local ray = parameters(agent,model,target or model)
	if agent.target ~= target or not agent.goal or flat(goal-agent.goal).Magnitude > 12 then
		Policy.change(agent.clock, tostring(agent.clock.generation+1))
		unqueue(agent)
		table.clear(agent.waypoints)
		agent.pathGoal, agent.target, agent.goal = nil,target,goal
		agent.progressAt, agent.bestGap, agent.failures, agent.progressPosition = now,gap,0,p
	end
	if not agent.pathGoal and not agent.clock.pending and not agent.queued then agent.goal=goal end
	-- Moving goals (a lane waypoint ahead of us or another runner) may
	-- stay equally distant for the whole walk. Measure our own advance too.
	if gap < agent.bestGap-1 or flat(goal-agent.progressPosition).Magnitude > gap+1 then
		agent.bestGap, agent.progressAt, agent.progressPosition = gap,now,p
	end
	local stuck = now-agent.progressAt > Policy.StuckTime
	if stuck then
		agent.progressAt, agent.bestGap, agent.progressPosition = now,gap,p
		table.clear(agent.waypoints)
		agent.pathGoal=nil
		agent.goal=goal
		agent.failures+=1
	end
	if stuck or agent.queued then request(agent,now,ray) end
	while agent.waypoints[agent.waypoint] do
		local point = agent.waypoints[agent.waypoint]
		if flat(point-p).Magnitude>1.6 then return point end
		agent.waypoint+=1
	end
	agent.pathGoal=nil
	local delta = flat(goal-p)
	if gap>1 then
		local dir=delta.Unit
		if stuck or workspace:Raycast(p,dir*math.min(gap,6),ray) then
			local side=dir:Cross(Vector3.yAxis)*(if agent.failures%2==0 then 1 else -1)
			if workspace:Raycast(p,side*5,ray) then side=-side end
			return p+side*6+dir
		end
	end
	return goal
end

local nearby: {Agent} = {}
function Navigation.Reset()
	-- In-flight pathfinding retains its concurrency slot until it returns.
	-- Remove cancels its generation, so the result cannot drive a new body.
	for model in agents do Navigation.Remove(model) end
	table.clear(waiting)
	table.clear(reservations)
	table.clear(filters)
	table.clear(nearby)
	table.clear(overlaps)
	nextRequest = 0
end

local function peerClear(agent: Agent, nextPosition: Vector3, destination: BasePart): boolean
	local origin, center = agent.root.Position, destination.Position
	if math.abs(center.Y-nextPosition.Y) < 4 and not Policy.clearPeer(origin.X,origin.Z,nextPosition.X,nextPosition.Z,
		center.X,center.Z,(agent.root.Size.X+destination.Size.X)/2+0.2) then return false end
	for _, other in nearby do
		if other ~= agent and math.abs(other.root.Position.Y - nextPosition.Y) < 4 then
			local p = other.root.Position; local a = agent.root.Position
			local spacing = (agent.root.Size.X + other.root.Size.X) / 2 + 0.35
			if not Policy.clearPeer(a.X, a.Z, nextPosition.X, nextPosition.Z, p.X, p.Z, spacing) then return false end
		end
	end
	return true
end
export type Escort = {offset: Vector3, trail: Vector3, radius: number, heading: Vector3}
local function followGoal(agent: Agent, destination: BasePart, escort: Escort, ray: RaycastParams, now: number): Vector3?
	local center = destination.Position
	local position = agent.root.Position
	local anchor = agent.escortAnchor
	if not anchor or flat(anchor-center).Magnitude > 1.5 then
		agent.escortAnchor = center
		agent.restingAt = nil
		agent.bestGap = math.huge
		agent.improvedAt = now
	end
	if agent.restingAt and flat(position-agent.restingAt).Magnitude < 1 then return nil end
	-- A wall can cut off a side of the formation. Fall in behind the
	-- owner's recent footsteps there, returning to ranks in open space.
	local wanted = center + escort.offset
	local point = ground(agent,wanted,ray)
	if not point or not bodyClear(agent,point,ray) or workspace:Raycast(center,point-center,ray) then
		point = ground(agent,escort.trail,ray)
		if not point or not bodyClear(agent,point,ray) then
			-- A corner or an incline can also hide the old trail sample.
			-- Approach the owner only from outside the formation.
			if flat(position-center).Magnitude<=escort.radius then return nil end
			point=ground(agent,center,ray)
			if not point or not bodyClear(agent,point,ray) then return nil end
		end
	end
	if not point then return nil end
	local gap = flat(point-position).Magnitude
	if gap < agent.bestGap-.4 then agent.bestGap=gap; agent.improvedAt=now end
	local relative = flat(position-center)
	local behind = relative:Dot(escort.heading) <= 0
	if gap < 1 or (behind and relative.Magnitude <= escort.radius and now-agent.improvedAt > .65) then
		agent.restingAt = position
		unqueue(agent)
		table.clear(agent.waypoints)
		agent.pathGoal = nil
		return nil
	end
	return point
end

function Navigation.Step(model: Model, owner: Model, target: Model, destination: BasePart, radius: number, now: number, delta: number, speed: number, drive: AlignPosition?, escort: Escort?): boolean
	local agent = agents[model]; if not agent then return false end
	if model:GetAttribute("NpcSkin") then Stream.move(model,Vector3.zero) end
	if agent.target ~= target then
		Policy.change(agent.clock, tostring(agent.clock.generation + 1))
		claim(agent,nil); agent.target = target; agent.goal = nil; agent.pathGoal = nil; unqueue(agent)
		agent.restingAt=nil; agent.escortAnchor=nil
		table.clear(agent.waypoints); agent.nextSlot = 0; agent.failures = 0; agent.progressAt = now
		agent.progressPosition = agent.root.Position
	end
	local ray = parameters(agent, owner, target)
	agent.goal = if escort then followGoal(agent,destination,escort,ray,now)
		else chooseGoal(agent, target, destination, math.max(2.5, radius - 0.65), ray, now)
	local goal = agent.goal
	if not goal then return false end
	local position = agent.root.Position
	if flat(goal - position).Magnitude < 0.3 then agent.progressAt = now; return false end
	if flat(position - agent.progressPosition).Magnitude > 0.4 then
		agent.progressPosition = position; agent.progressAt = now
	elseif now - agent.progressAt > Policy.StuckTime then
		table.clear(agent.waypoints); agent.pathGoal = nil; agent.failures += 1; agent.progressAt = now
	end
	local aim = goal
	-- A direct diagonal from a roof intersects the platform itself. Walk
	-- to the lip at the current elevation and let Settle integrate gravity.
	local descending = escort and position.Y-goal.Y>stepHeight and position.Y-goal.Y<=14
	local across = if descending then Vector3.new(goal.X,position.Y,goal.Z) else goal
	if not stepClear(agent, position, across, ray) then
		while agent.waypoint <= #agent.waypoints and flat(agent.waypoints[agent.waypoint] - position).Magnitude < 0.5 do agent.waypoint += 1 end
		local waypoint = agent.waypoints[agent.waypoint]
		if waypoint then aim = waypoint else aim = position end
		if not agent.pathGoal or flat(agent.pathGoal - goal).Magnitude > Policy.GoalDrift or not waypoint then request(agent, now, ray) end
	else
		table.clear(agent.waypoints); agent.pathGoal = nil; unqueue(agent)
		if agent.formationTarget == target and agent.frontline then
			-- Approach a free melee place from its outside. Cutting straight through
			-- the occupied front arc traps rear clones behind settled attackers.
			local from = flat(position - destination.Position)
			local to = flat(goal - destination.Position)
			if from.Magnitude > .1 and to.Magnitude > .1 then
				local angle = math.atan2(from.X * to.Z - from.Z * to.X, from:Dot(to))
				if math.abs(angle) > .25 then
					local step = math.clamp(angle, -.35, .35)
					local direction = from.Unit
					local radial = Vector3.new(direction.X * math.cos(step) - direction.Z * math.sin(step), 0,
						direction.X * math.sin(step) + direction.Z * math.cos(step))
					local orbit = Vector3.new(destination.Position.X, position.Y, destination.Position.Z) + radial * (to.Magnitude + Policy.RingSpacing / 2)
					if clear(agent, position, orbit, ray) then aim = orbit end
				end
			end
		end
	end
	local direction = flat(aim - position)
	if direction.Magnitude < 0.001 then return false end
	local length = math.min(direction.Magnitude, speed * KunaiSlow.multiplier(model,now) * math.clamp(delta, 0, 0.1))
	local forward = direction.Unit
	-- Look ahead beyond this frame's step. A short sidestep only at contact can
	-- oscillate against a settled melee ring; steer toward a tangent beside its
	-- nearest blocking body before reaching contact instead.
	local blockerRoot: BasePart? = nil; local nearest = math.huge
	local nearestSerial = math.huge
	table.clear(nearby)
	Grid.refresh(now)
	Grid.near(position,math.max(length,6)+agent.root.Size.X/2+16,function(other)
		local otherAgent = agents[other]
		if otherAgent then table.insert(nearby,otherAgent) end
	end)
	local look = position + forward * math.min(direction.Magnitude, 6)
	for _, other in nearby do
		local p = other.root.Position
		if other ~= agent and math.abs(p.Y-position.Y) < 4 then
			local spacing = (agent.root.Size.X + other.root.Size.X) / 2 + 0.5
			local distance = flat(p-position).Magnitude
			-- Stable ties prevent steering changes when grid buckets reorder.
			if (distance < nearest or (distance==nearest and other.serial<nearestSerial))
				and not Policy.clearPeer(position.X,position.Z,look.X,look.Z,p.X,p.Z,spacing) then
				blockerRoot = other.root; nearest = distance; nearestSerial=other.serial
			end
		end
	end
	local center = destination.Position
	if math.abs(center.Y-position.Y) < 4 and flat(center-position).Magnitude < nearest
		and not Policy.clearPeer(position.X,position.Z,look.X,look.Z,center.X,center.Z,(agent.root.Size.X+destination.Size.X)/2+0.5) then
		blockerRoot = destination
	end
	if blockerRoot then
		local side = if agent.serial % 2 == 0 then 1 else -1
		local spacing = (agent.root.Size.X + blockerRoot.Size.X) / 2 + 1
		local tangent = flat(blockerRoot.Position-position) + Vector3.new(-forward.Z,0,forward.X) * side * spacing
		if tangent.Magnitude > 0.001 then forward = tangent.Unit end
	end
	-- Deterministic side preference breaks symmetric head-on deadlocks; final sweep
	-- and peer segment checks are mandatory even for local avoidance steps.
	local side = if agent.serial % 2 == 0 then 1 else -1
	for _, angle in { 0, side * math.pi/4, -side * math.pi/4, side * math.pi/2, -side * math.pi/2 } do
		local rotated = Vector3.new(forward.X * math.cos(angle) - forward.Z * math.sin(angle), 0,
			forward.X * math.sin(angle) + forward.Z * math.cos(angle))
		local nextPoint = position + rotated * length
		local point = if descending then support(agent,nextPoint,stepHeight,14,ray) else ground(agent,nextPoint,ray)
		if descending and point and position.Y-point.Y>stepHeight then
			-- Validate the landing column too. No snap to a lower floor.
			if not bodyClear(agent,point,ray) or not clear(agent,nextPoint,point,ray) then continue end
			point=nextPoint
		end
		-- Reserve fighters must not cut across occupied melee positions.
		if point and agent.formationTarget==target and agent.frontline==false
			and not Policy.clearPeer(position.X,position.Z,point.X,point.Z,center.X,center.Z,radius+.5) then continue end
		if point and math.abs(point.Y - position.Y) <= math.max(stepHeight,length + 0.25)
			and peerClear(agent, point, destination) and stepClear(agent, position, point, ray) and bodyClear(agent, point, ray) then
			if drive then
				drive.Position = point
			else
				local heading = flat(point-position)
				if agent.root.Anchored and heading.Magnitude > .001 then
					-- Rotate about the root, even for rigs with a pivot offset.
					model:PivotTo(CFrame.lookAlong(point,heading) * agent.root.CFrame:ToObjectSpace(model:GetPivot()))
				else
					model:PivotTo(model:GetPivot() + (point - position))
				end
			end
			Grid.touch(model)
			Stream.move(model,point-position)
			return true
		end
	end
	return false
end
return Navigation
