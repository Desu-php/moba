--!strict
-- The view follows the camera. Sight always belongs to living units on
-- the battlefield. The room, preview reticle and camera grant no sight.
local Players = game:GetService("Players")
local Neji = require("../Abilities/NejiDefinitions")
local Visibility = require("./EnemyVisibility")
local Sight = {}
local radius = 85 -- existing Kamui allied sight distance, in studs
local interval = .1

export type Source = {position: Vector3, radius: number, model: Model}
type Sample = {position: Vector3, visible: boolean}
type Frame = {
	map: Instance?, round: any, realm: any, expires: number,
	sources: {Source}, cells: {[number]: {[number]: {Source}}},
	ray: RaycastParams, samples: {[Model]: Sample},
}
local frames: {[string]: Frame} = {}

-- Expiry is checked only on the next query by the same team. During
-- intermission there may be no observer to replace a stale snapshot.
function Sight.reset()
	table.clear(frames)
end

-- Index coverage, not possible attack targets. Each point falls in just
-- one bucket even where several waves and a group of clones overlap.
local function add(frame: Frame, model: Model, team: string)
	if model:GetAttribute("TeamId") ~= team or model:GetAttribute("RoundId") ~= frame.round
		or model:GetAttribute("ObitoRealm") or model:GetAttribute("ObitoDimension")
		or model:GetAttribute("KakashiDimension") or model:GetAttribute("ItachiSealed") or model:GetAttribute("IsDestroyed")
		or not model:IsDescendantOf(workspace) then return end
	local hp = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not hp or hp.Health <= 0 or not root or not root:IsA("BasePart") then return end
	local p = root.Position
	if not (p.Magnitude < math.huge) then return end
	local source: Source = {position=p, radius=radius, model=model}
	table.insert(frame.sources, source)
	local cx, cz = math.floor(p.X/radius), math.floor(p.Z/radius)
	for dx=-1,1 do
		local x = cx+dx
		local row = frame.cells[x]
		if not row then row = {}; frame.cells[x] = row end
		for dz=-1,1 do
			local z = cz+dz
			local cell = row[z]
			if not cell then cell = {}; row[z] = cell end
			table.insert(cell,source)
		end
	end
end

local function snapshot(observer: Model, fresh: boolean?): Frame?
	local team = observer:GetAttribute("TeamId")
	if typeof(team) ~= "string" then return nil end
	local now, map = os.clock(), workspace:FindFirstChild("Map")
	local round, realm = observer:GetAttribute("RoundId"), observer:GetAttribute("ObitoRealm")
	local old = frames[team]
	if not fresh and old and now < old.expires and old.round == round and old.map == map and old.realm == realm then
		return old
	end
	local frame: Frame = {
		map=map, round=round, realm=realm, expires=now+interval,
		sources={}, cells={}, ray=RaycastParams.new(), samples={},
	}
	-- Bodies in the lane must not continually hide one another. Keep the
	-- terrain, solid scenery and dynamically created walls in the sight ray.
	local exclude: {Instance} = {}
	for _, player in Players:GetPlayers() do
		local model = player.Character
		if model then
			table.insert(exclude, model)
			add(frame,model,team)
		end
	end
	local function collect(parent: Instance?, name: string, kind: string)
		local group = if parent then parent:FindFirstChild(name) else nil
		if not group then return end
		if kind == "Minion" or kind == "Summon" or kind == "Hero" then table.insert(exclude,group) end
		for _, unit in group:GetChildren() do
			if unit:IsA("Model") and unit:GetAttribute("EntityKind") == kind then add(frame,unit,team) end
		end
	end
	collect(workspace:FindFirstChild("NPCs"),"SurvivalMinions","Minion")
	collect(workspace,"BaseGuards","Minion")
	collect(workspace,"TrainingBots","Hero")
	collect(workspace,"HeroSummons","Summon")
	collect(map,"Towers","Tower")
	collect(map,"Bases","Base")
	local jungle = workspace:FindFirstChild("JungleCamps")
	if jungle then table.insert(exclude,jungle) end
	frame.ray.RespectCanCollide = true
	frame.ray.ExcludeInstances = exclude
	frames[team] = frame
	return frame
end

function Sight.sources(observer: Model): {Source}
	local frame = snapshot(observer)
	return if frame then frame.sources else {}
end

local function covers(frame: Frame, point: Vector3, target: Model?): boolean
	if not (point.Magnitude < math.huge) then return false end
	local row = frame.cells[math.floor(point.X/radius)]
	local cell = if row then row[math.floor(point.Z/radius)] else nil
	if not cell then return false end
	for _, source in cell do
		local p = source.position
		local dx, dz = point.X-p.X, point.Z-p.Z
		if dx*dx + dz*dz > source.radius*source.radius then continue end
		if not target then return true end
		local hit = workspace:Raycast(p+Vector3.yAxis,point-p,frame.ray)
		if not hit or hit.Instance:IsDescendantOf(target) then return true end
	end
	return false
end

-- The fog paints a footprint on the ground. Units inside the footprint
-- still require visibility through terrain and all their concealment checks.
function Sight.visibleAt(observer: Model, point: Vector3): boolean
	local frame = snapshot(observer)
	return frame ~= nil and covers(frame,point,nil)
end

-- For hostile arena targets only. Allies, spectators and combat inside
-- the same room use their normal presentation and targeting rules.
function Sight.canSpot(observer: Model, target: Model, fresh: boolean?): boolean
	if target:GetAttribute("RoundId") ~= observer:GetAttribute("RoundId")
		or target:GetAttribute("ObitoRealm") or (observer:GetAttribute("ObitoRealm") and target:GetAttribute("ObitoPhase"))
		or target:GetAttribute("IsDestroyed")
		or not target:IsDescendantOf(workspace) or Visibility.hidden(observer,target) then return false end
	local hp = target:FindFirstChildOfClass("Humanoid")
	local root = target:FindFirstChild("HumanoidRootPart")
	if not hp or hp.Health <= 0 or not root or not root:IsA("BasePart") then return false end
	-- The server already checked the detecting defender's line of sight.
	if Visibility.revealed(observer,target) or target:GetAttribute("RiverSight") or Neji.sees(observer,target) then return true end
	local frame = snapshot(observer,fresh)
	if not frame then return false end
	local position = root.Position
	local sample = frame.samples[target]
	if sample and (sample.position-position).Magnitude <= 4 then return sample.visible end
	local visible = covers(frame,position,target)
	-- A long summon may have its navigation root behind a wall while a
	-- moving segment is within sight. Match the contact hulls used by M1.
	if not visible and (target:GetAttribute("NativeAoda") or target:GetAttribute("MeleeBodyReach")) then
		for _, part in target:GetChildren() do
			if part:IsA("BasePart") and (part.Name == "CreatureBody" or part:GetAttribute("WoodDragonHurtbox"))
				and covers(frame,part.Position,target) then visible=true; break end
		end
	end
	frame.samples[target] = {position=position, visible=visible}
	return visible
end

return table.freeze(Sight)
