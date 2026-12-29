--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.MapConfig)
local Mode = require(Shared.Config.GameModeConfig)
local TowerFactory = require(script.Parent.TowerFactory)
local MapScenery = require(script.Parent.MapScenery)
local ValleyGround = require(script.Parent.ValleyGround)
local ValleyVillage = require(script.Parent.ValleyVillage)
local GameMode = require(script.Parent.GameModeService)
local MapBuilder = {}
-- The village, team spawns and authored objects keep their identity. Arena
-- temporarily moves Ground, Decorations and Bases itself. Park the rest of
-- the generated Valley so its trees and towers cannot block arena combat.
local parked: Folder? = nil
local builtValley: Folder? = nil
function MapBuilder.Suspend(map: Folder)
	map:SetAttribute("StageRoundId", nil)
	map:SetAttribute("ValleyBossEnabled", nil)
	map:SetAttribute("BattlefieldReady", nil)
	map:SetAttribute("BattlefieldMode", nil)
	if builtValley ~= map or parked then return end
	ValleyGround.Suspend()
	MapScenery.RestoreTrees()
	local cache = Instance.new("Folder")
	cache.Name = "InactiveValley"
	cache.Parent = game:GetService("ServerStorage")
	for _, name in {"Towers", "ShinobiScenery", "Lanes", "Waypoints"} do
		local child = map:FindFirstChild(name)
		if child then child.Parent = cache end
	end
	parked = cache
end
local settings = Config.Teams :: { [string]: typeof(Config.Teams.Blue) }

local function folder(parent: Instance, name: string): Folder
	local item = Instance.new("Folder"); item.Name = name; item.Parent = parent; return item
end
local function part(parent: Instance, name: string, size: Vector3, position: Vector3, color: Color3): Part
	local item = Instance.new("Part")
	item.Name = name; item.Anchored = true; item.Size = size; item.Position = Config.Origin + position
	item.Color = color; item.Material = Enum.Material.SmoothPlastic; item.TopSurface = Enum.SurfaceType.Smooth
	item.BottomSurface = Enum.SurfaceType.Smooth; item.Parent = parent; return item
end

-- The decorative ridge stays low beneath the overhead camera. A clear,
-- solid extension keeps jumping or knocked-back heroes inside the arena.
local function guardBaseEdges(ground: Folder)
	local arena = ground:FindFirstChild("Arena") :: Part
	local guards = folder(ground, "BaseBoundaries")
	for _, side in {-1, 1} do
		local wall = part(guards, "BaseBoundary", Vector3.new(4, 52, arena.Size.Z),
			Vector3.new(side * (arena.Size.X / 2 + 2), 37, 0), Color3.new())
		wall.Transparency = 1
		wall.CastShadow = false
		wall.CanTouch = false
	end
end

local function classicGround(ground: Folder)
	local battlefield=part(ground,"ScorchedFront",Vector3.new(610,.06,130),Vector3.new(0,1.035,-270),Color3.fromRGB(134,122,98))
	battlefield.Material=Enum.Material.Ground;battlefield.CanCollide=false;battlefield.CanQuery=false
	-- Visible perimeter ridges stop characters from falling off the generated arena.
	for side=-1,1,2 do
		part(ground,"NorthSouthRidge"..side,Vector3.new(Config.GroundSize.X+12,18,8),Vector3.new(0,3,side*(Config.GroundSize.Z/2+4)),Color3.fromRGB(101,109,86)).Material=Enum.Material.Rock
		part(ground,"EastWestRidge"..side,Vector3.new(8,18,Config.GroundSize.Z),Vector3.new(side*(Config.GroundSize.X/2+4),3,0),Color3.fromRGB(101,109,86)).Material=Enum.Material.Rock
	end
end

local function junglePaths(map: Folder)
	local paths=folder(map,"JunglePaths")
	for name,route in Config.Paths do
		local container=folder(paths,name)
		for i=1,#route-1 do
			local a,b=route[i],route[i+1];local delta=b-a
			local width=if string.match(name,"^Cedar") or string.match(name,"^Reeds") or string.match(name,"^Ford") or string.match(name,"^Return") then 17 else 11
			local road=part(container,"Path"..i,Vector3.new(width,.08,delta.Magnitude+width),(a+b)/2-Vector3.new(0,2.88,0),Color3.fromRGB(109,107,77))
			road.CFrame=CFrame.lookAt(road.Position,road.Position+delta);road.Material=Enum.Material.Ground
			road.CanCollide=false;road.CanQuery=false
		end
	end
end

function MapBuilder.Complete(map: Folder)
	if map:GetAttribute("BattlefieldReady") then return end
	local layout = GameMode.Layout()
	if layout.id == "SingleLane" and parked and builtValley == map then
		for _, child in parked:GetChildren() do child.Parent = map end
		parked:Destroy()
		parked = nil
		ValleyGround.Resume(map:FindFirstChild("Ground") :: Folder)
		map:SetAttribute("BattlefieldMode", layout.id)
		map:SetAttribute("BattlefieldReady", true)
		return
	end
	if map:FindFirstChild("Waypoints") then
		-- A prebuilt classic scene already owns its roads and markers.
		TowerFactory.Build(map)
		MapScenery.Ensure(map)
		map:SetAttribute("BattlefieldMode", layout.id)
		map:SetAttribute("BattlefieldReady", true)
		return
	end
	local ground = map:FindFirstChild("Ground") :: Folder
	local spawns = map:FindFirstChild("SpawnPoints") :: Folder
	local lanes = folder(map, "Lanes")
	local waypoints = folder(map, "Waypoints")
	if layout.id == "SingleLane" then
		ValleyGround.Build(ground)
		ValleyVillage.Build(map)
		builtValley = map
	else
		classicGround(ground)
		guardBaseEdges(ground)
	end
	local routes = layout.routes
	for _, name in layout.lanes do
		local lane = folder(lanes, name); local points = folder(waypoints, name)
		local route = routes[name]
		for index, position in route do
			local marker = part(points, tostring(index), Vector3.one, position, Color3.new(1, 1, 1))
			marker.Transparency = 1; marker.CanCollide = false; marker.CanQuery = false; marker.CanTouch = false
			if layout.id == "Classic" and index < #route then
				local nextPosition = route[index + 1]
				local delta = nextPosition - position
				local road = part(lane, "Road" .. index, Vector3.new(Config.LaneWidth, 0.2, delta.Magnitude + Config.LaneWidth),
					(position + nextPosition) / 2 - Vector3.new(0, 2.85, 0), Color3.fromRGB(139, 124, 94))
				road.CFrame = CFrame.lookAt(road.Position, road.Position + delta)
				road.Material = Enum.Material.Ground
			end
		end
	end
	if layout.id == "Classic" then junglePaths(map) end
	for _, team in Mode.Teams do
		local teamPoints = spawns:FindFirstChild(team.Id)
		assert(teamPoints)
		local teamLayout = settings[team.Id]
		for _, lane in layout.lanes do
			local route = routes[lane]; local location = route[if teamLayout.Reverse then #route else 1]
			local marker = part(teamPoints, lane, Vector3.one, location, team.Color)
			marker.Transparency = 1; marker.CanCollide = false; marker.CanQuery = false; marker.CanTouch = false
		end
	end
	TowerFactory.Build(map)
	if layout.id == "Classic" then MapScenery.Ensure(map) end
	map:SetAttribute("BattlefieldMode", layout.id)
	map:SetAttribute("BattlefieldReady", true)
end

function MapBuilder.Build(lobbyOnly: boolean?): Folder
	local existing = workspace:FindFirstChild("Map")
	if existing then
		assert(existing:IsA("Folder") and (existing:GetAttribute("SurvivalMapVersion") == Config.Version or existing:GetAttribute("AuthoredSurvivalMap") == true),
			"Workspace.Map is not a supported survival map; rename your existing container or supply an authored map")
		if not lobbyOnly then MapBuilder.Complete(existing) end
		return existing
	end
	assert(Config.Generated, "Generated map disabled: provide Workspace.Map with AuthoredSurvivalMap=true")
	local map = Instance.new("Folder"); map.Name = "Map"; map:SetAttribute("SurvivalMapVersion", Config.Version)
	local ground = folder(map, "Ground")
	local bases = folder(map, "Bases"); local spawns = folder(map, "SpawnPoints")
	local decorations = folder(map, "Decorations")
	part(ground, "Arena", Config.GroundSize, Vector3.zero, Color3.fromRGB(82, 100, 66)).Material = Enum.Material.Grass
	for _, team in Mode.Teams do
		local layout = settings[team.Id]; assert(layout, "Map layout missing for " .. team.Id)
		local model = Instance.new("Model"); model.Name = team.Id .. "Base"; model:SetAttribute("TeamId", team.Id)
		model:SetAttribute("EntityKind", "Base"); model.Parent = bases
		local root = part(model, "HumanoidRootPart", Vector3.new(6, 6, 6), layout.Base, team.Color)
		root.Material = Enum.Material.Neon; model.PrimaryPart = root
		local humanoid = Instance.new("Humanoid"); humanoid.RequiresNeck = false; humanoid.BreakJointsOnDeath = false
		humanoid.MaxHealth = Mode.BaseHealth; humanoid.Health = Mode.BaseHealth; humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.Parent = model
		local template = script.Parent:FindFirstChild(layout.Template)
		assert(template and template:IsA("Model"), "Missing fortress: " .. layout.Template)
		local fortress = template:Clone()
		fortress.WorldPivot = CFrame.identity
		fortress:ScaleTo(layout.Scale)
		fortress:PivotTo(CFrame.new(Config.Origin) * layout.Frame)
		local headquarters = fortress:FindFirstChild("Headquarters")
		assert(headquarters and headquarters:IsA("Model"))
		headquarters.Parent = model
		fortress.Parent = decorations
		root.Transparency = 1
		model:SetAttribute("StructureTitle", layout.Title)
		local teamSpawns = folder(spawns, team.Id)
		local spawn = Instance.new("SpawnLocation"); spawn.Name = "Hero"; spawn.Anchored = true
		spawn.Size = Vector3.new(3, 0.5, 3)
		spawn.Transparency = 1
		spawn.CanCollide = false
		spawn:SetAttribute("FountainCenter", Config.Origin + layout.Spring)
		spawn.CFrame = CFrame.lookAlong(Config.Origin + layout.Hero, layout.Frame.ZVector)
		spawn.Color = team.Color; spawn.TeamColor = BrickColor.new(team.Color); spawn.Neutral = false
		spawn.AllowTeamChangeOnTouch = false; spawn.Duration = 0; spawn.Parent = teamSpawns
	end
	for index, position in Config.Obstacles do
		part(decorations, "Rock" .. index, Vector3.new(15, 8, 12), position, Color3.fromRGB(65, 72, 77)).Material = Enum.Material.Rock
	end
	map.Parent = workspace
	if not lobbyOnly then MapBuilder.Complete(map) end
	return map
end
function MapBuilder.Route(map: Folder, lane: string, reverse: boolean): { Vector3 }
	local waypoints = map:FindFirstChild("Waypoints"); assert(waypoints, "Waypoints missing")
	local container = waypoints:FindFirstChild(lane); assert(container, "Route missing")
	local ordered = container:GetChildren()
	table.sort(ordered, function(a, b) return (tonumber(a.Name) or 0) < (tonumber(b.Name) or 0) end)
	local route = {}
	for _, item in ordered do if item:IsA("BasePart") then table.insert(route, item.Position) end end
	assert(#route >= 2, "Route requires at least two points")
	if reverse then
		local reversed = {}; for index = #route, 1, -1 do table.insert(reversed, route[index]) end
		return reversed
	end
	return route
end
return MapBuilder
