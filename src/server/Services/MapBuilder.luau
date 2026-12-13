--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.MapConfig)
local Mode = require(Shared.Config.GameModeConfig)
local Progression = require(Shared.Config.ProgressionConfig)
local TowerFactory = require(script.Parent.TowerFactory)
local MapScenery = require(script.Parent.MapScenery)
local GameMode = require(script.Parent.GameModeService)
local MapBuilder = {}
local settings = Config.Teams :: { [string]: typeof(Config.Teams.Blue) }
function MapBuilder.EnsureShops(map: Folder)
	local existing = map:FindFirstChild("Shops")
	assert(not existing or existing:IsA("Folder"), "Map.Shops must be a Folder")
	local shops = existing or Instance.new("Folder"); shops.Name = "Shops"; shops.Parent = map
	local spawns = map:FindFirstChild("SpawnPoints"); assert(spawns)
	for _, team in Mode.Teams do
		if shops:FindFirstChild(team.Id) then continue end
		local points = spawns:FindFirstChild(team.Id); assert(points)
		local hero = points:FindFirstChild("Hero"); assert(hero and hero:IsA("BasePart"))
		local offset = Progression.ShopOffset
		local shop = Instance.new("Part"); shop.Name = team.Id; shop.Size = Vector3.new(5, 3, 5); shop.Anchored = true
		if hero:GetAttribute("FountainCenter") ~= nil then
			shop.Position = Config.Origin + settings[team.Id].Shop
			shop.Transparency = 1
			shop.CanCollide, shop.CanQuery, shop.CanTouch = false, false, false
		else
			shop.Position = hero.Position + Vector3.new(offset.X, offset.Y, offset.Z)
		end
		shop.Color = Color3.fromRGB(226, 181, 68); shop.Material = Enum.Material.Metal
		shop:SetAttribute("TeamId", team.Id); shop.Parent = shops
		local prompt = Instance.new("ProximityPrompt"); prompt.Name = "ShopPrompt"; prompt.ActionText = "Магазин"
		prompt.ObjectText = team.Id .. " • предметы за Gold"; prompt.MaxActivationDistance = Progression.ShopPromptDistance
		prompt.HoldDuration = 0; prompt.RequiresLineOfSight = false; prompt.Parent = shop
	end
end
local function folder(parent: Instance, name: string): Folder
	local item = Instance.new("Folder"); item.Name = name; item.Parent = parent; return item
end
local function part(parent: Instance, name: string, size: Vector3, position: Vector3, color: Color3): Part
	local item = Instance.new("Part")
	item.Name = name; item.Anchored = true; item.Size = size; item.Position = Config.Origin + position
	item.Color = color; item.Material = Enum.Material.SmoothPlastic; item.TopSurface = Enum.SurfaceType.Smooth
	item.BottomSurface = Enum.SurfaceType.Smooth; item.Parent = parent; return item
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

-- Follow the bends of Mid with paired rock walls. Leave the courtyards wide
-- enough for both fortresses, their shops and their respawn locations.
local function canyon(ground: Folder)
	local width = Config.GroundSize.X
	local floor = ground:FindFirstChild("Arena") :: Part
	floor.Size = Vector3.new(width, 2, 174)
	floor.Material = Enum.Material.Ground
	floor.Color = Color3.fromRGB(113, 105, 81)
	local route = Config.Routes.Mid
	local rock = Color3.fromRGB(96, 91, 83)
	local shale = Color3.fromRGB(125, 112, 93)
	for _, side in {-1, 1} do
		part(ground, "EndRidge", Vector3.new(10, 28, 184), Vector3.new(side*(width/2+5), 8, 0), rock).Material = Enum.Material.Rock
		local last = Vector3.new(-width/2, 6, side*82)
		for i = 1, #route + 1 do
			local p = route[i] or Vector3.new(width/2, 4, 0)
			local edge = if math.abs(p.X) >= 305 then 82 else 48
			local point = Vector3.new(p.X, 6, p.Z + side*edge)
			local delta = point - last
			local center = (last + point) / 2
			local wall = part(ground, "CanyonWall", Vector3.new(14, 22, delta.Magnitude+6), center, rock)
			wall.CFrame = CFrame.lookAlong(wall.Position, delta)
			wall.Material = Enum.Material.Rock
			for step = 1, 3 do
				local h = 20 + (math.abs(i - 7) * 7 + step * 5) % 13
				local ledge = part(ground, "Outcrop", Vector3.new(21, h, delta.Magnitude/3+6),
					last:Lerp(point, (step-.5)/3) + Vector3.new(0, h/2-9, side*9), if step == 2 then rock else shale)
				ledge.CFrame = CFrame.lookAlong(ledge.Position, delta) * CFrame.Angles(0, math.rad(7*side), math.rad(-5))
				ledge.Material = Enum.Material.Slate
				ledge.CastShadow = false
			end
			last = point
		end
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
	if map:FindFirstChild("Waypoints") then
		-- A prebuilt classic scene already owns its roads and markers.
		TowerFactory.Build(map)
		MapScenery.Ensure(map)
		map:SetAttribute("BattlefieldReady", true)
		return
	end
	local ground = map:FindFirstChild("Ground") :: Folder
	local spawns = map:FindFirstChild("SpawnPoints") :: Folder
	local lanes = folder(map, "Lanes")
	local waypoints = folder(map, "Waypoints")
	if layout.jungle then classicGround(ground) else canyon(ground) end
	local routes = Config.Routes :: { [string]: { Vector3 } }
	for _, name in layout.lanes do
		local lane = folder(lanes, name); local points = folder(waypoints, name)
		local route = routes[name]
		for index, position in route do
			local marker = part(points, tostring(index), Vector3.one, position, Color3.new(1, 1, 1))
			marker.Transparency = 1; marker.CanCollide = false; marker.CanQuery = false; marker.CanTouch = false
			if index < #route then
				local nextPosition = route[index + 1]
				local delta = nextPosition - position
				local road = part(lane, "Road" .. index, Vector3.new(Config.LaneWidth, 0.2, delta.Magnitude + Config.LaneWidth),
					(position + nextPosition) / 2 - Vector3.new(0, 2.85, 0), Color3.fromRGB(139, 124, 94))
				road.CFrame = CFrame.lookAt(road.Position, road.Position + delta)
				road.Material = Enum.Material.Ground
			end
		end
	end
	if layout.jungle then junglePaths(map) end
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
	if layout.jungle then MapScenery.Ensure(map) end
	map:SetAttribute("BattlefieldReady", true)
end

function MapBuilder.Build(lobbyOnly: boolean?): Folder
	local existing = workspace:FindFirstChild("Map")
	if existing then
		assert(existing:IsA("Folder") and (existing:GetAttribute("SurvivalMapVersion") == Config.Version or existing:GetAttribute("AuthoredSurvivalMap") == true),
			"Workspace.Map is not a supported survival map; rename your existing container or supply an authored map")
		MapBuilder.EnsureShops(existing)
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
	MapBuilder.EnsureShops(map)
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
