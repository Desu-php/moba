--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config.MapConfig)
local Plan = require(Shared.Game.MapSceneryPlan)
local MapScenery = {}
local palette = {
	Bark = Color3.fromRGB(103, 72, 48), Leaf = Color3.fromRGB(52, 98, 65), LightLeaf = Color3.fromRGB(77, 120, 68),
	Heartwood = Color3.fromRGB(136, 94, 81),
	DarkLeaf = Color3.fromRGB(101, 45, 66), Ash = Color3.fromRGB(84, 81, 82), Rock = Color3.fromRGB(111, 115, 107),
	DarkRock = Color3.fromRGB(64, 65, 73), Moss = Color3.fromRGB(78, 104, 66), Plaster = Color3.fromRGB(211, 190, 146),
	Roof = Color3.fromRGB(68, 108, 91), Paper = Color3.fromRGB(226, 219, 185), Alliance = Color3.fromRGB(61, 94, 146),
	Enemy = Color3.fromRGB(148, 43, 52), Bone = Color3.fromRGB(174, 140, 126), Water = Color3.fromRGB(64, 131, 143),
	SandRock = Color3.fromRGB(153, 132, 103), Scorch = Color3.fromRGB(71, 65, 58), Canvas = Color3.fromRGB(194, 182, 135),
}
local ForestTrees = require(Shared.ForestTrees)
local felled: {[Model]: Instance} = {}
local function plant(parent: Folder, piece: Plan.Piece, style: string)
	local tree = Instance.new("Model")
	tree.Name = piece.name
	local foot = CFrame.new(Config.Origin + Vector3.new(piece.x,piece.y-piece.sy/2,piece.z))*CFrame.Angles(0,math.rad(piece.yaw),0)
	local trunk = Instance.new("Part")
	trunk.Name = "Trunk"
	trunk.Shape = Enum.PartType.Cylinder
	trunk.Size = Vector3.new(piece.sy,piece.sx,piece.sz)
	trunk.CFrame = foot*CFrame.new(0,piece.sy/2,0)*CFrame.Angles(0,0,math.pi/2)
	trunk.Anchored, trunk.CanCollide, trunk.CanQuery, trunk.CanTouch = true, piece.solid, piece.solid, false
	trunk.Transparency, trunk.CastShadow = 1, false
	trunk.Parent = tree
	tree.PrimaryPart = trunk
	-- Choose fixed highlights from the coordinates so both clients see the same grove.
	local ash = piece.palette == "Ash"
	local variant = (piece.x*37 + piece.z*13) % 17
	local accent = if variant == 0 and not ash then Color3.fromRGB(235,167,177)
		elseif variant == 1 or variant == 2 then Color3.fromRGB(194,142,61)
		elseif variant < 7 then (if ash then Color3.fromRGB(77,121,107) else Color3.fromRGB(62,126,81))
		elseif ash then Color3.fromRGB(83,104,73) else Color3.fromRGB(109,151,71)
	accent = accent:Lerp(Color3.fromRGB(15,38,42),.23)
	ForestTrees.draw(tree,style,foot,piece.sy,Plan.TreeRadius,ash,(piece.yaw%31)/31,accent)
	tree.Parent = parent
end
function MapScenery.FellTrees(center: Vector3, radius: number, square: boolean)
	local map = workspace:FindFirstChild("Map")
	local scenery = if map then map:FindFirstChild("ShinobiScenery") else nil
	if not scenery or not scenery:GetAttribute("GeneratedScenery") then return end
	for _, tree in scenery:GetChildren() do
		if not tree:IsA("Model") then continue end
		local trunk=tree.PrimaryPart
		if not trunk or trunk.Name~="Trunk" then continue end
		local offset = trunk.Position-center
		local distance = if square then math.max(math.abs(offset.X), math.abs(offset.Z)) else Vector2.new(offset.X,offset.Z).Magnitude
		if distance > radius then continue end
		felled[tree]=scenery
		tree.Parent=nil
	end
end
function MapScenery.RestoreTrees()
	for part,parent in felled do
		if parent:IsDescendantOf(workspace) then part.Parent=parent else part:Destroy() end
	end
	table.clear(felled)
end
-- Only the planted trees participate in combat. Valley ground art and
-- non-solid concealment foliage are drawn locally from the same plan.
function MapScenery.Valley(map: Instance)
	local valley = require(Shared.Game.ValleyPlan)
	local root = Instance.new("Folder")
	root.Name = "ShinobiScenery"
	root:SetAttribute("GeneratedScenery",true)
	for i,p in valley.Trees do
		local height = if p[2]<0 then 14 else 11
		plant(root,{
			name="BankTree"..i, x=p[1], y=1+height/2, z=p[2], sx=3.8, sy=height, sz=3.8,
			yaw=(p[1]*17+p[2]*11)%360, palette=if p[1]<0 then "Bark" else "Ash",
			shape="Cylinder", material="Wood", solid=true,
		},if p[2]<0 then "Cedar" else "Forked")
	end
	root.Parent = map
end

function MapScenery.Ensure(map: Folder)
	-- Authored maps own their appearance. Only decorate this generator's layout.
	if map:GetAttribute("AuthoredSurvivalMap") == true then return end
	local old = map:FindFirstChild("ShinobiScenery")
	if old and old:GetAttribute("SceneryVersion") == Plan.Version then return end
	assert(not old or old:GetAttribute("GeneratedScenery") == true, "ShinobiScenery is reserved for generated decor")
	local root = Instance.new("Folder")
	root.Name = "ShinobiScenery"
	root:SetAttribute("GeneratedScenery", true)
	root:SetAttribute("SceneryVersion", Plan.Version)
	local ok, failure = pcall(function()
		for _, piece in Plan.Build() do
			if piece.treeStyle then plant(root,piece,piece.treeStyle);continue end
			local frame = CFrame.new(Config.Origin + Vector3.new(piece.x,piece.y,piece.z))*CFrame.Angles(0,math.rad(piece.yaw),0)
			if piece.shape=="Foliage" then
				ForestTrees.crown(root,piece.name,frame,Vector3.new(piece.sx,piece.sy,piece.sz),palette.DarkLeaf)
				continue
			end
			local item = Instance.new("Part")
			item.Name = piece.name
			item.Anchored = true
			item.CanCollide = piece.solid
			item.CanTouch = false
			item.CanQuery = piece.solid
			item.CastShadow = false -- Canopies cannot darken combat or hide targeting telegraphs.
			item.Size = Vector3.new(piece.sx, piece.sy, piece.sz)
			item.CFrame = frame
			if piece.pitch then item.CFrame*=CFrame.Angles(math.rad(piece.pitch),0,0) end
			item.Color = (palette :: { [string]: Color3 })[piece.palette]
			item.Material = (Enum.Material :: any)[piece.material]
			item.Shape = if piece.shape == "Ball" then Enum.PartType.Ball else Enum.PartType.Block
			if piece.shape == "Cylinder" then
				item.Shape=Enum.PartType.Cylinder
				item.Size=Vector3.new(piece.sy,piece.sx,piece.sz)
				item.CFrame*=CFrame.Angles(0,0,math.pi/2)
			end
			item.TopSurface = Enum.SurfaceType.Smooth
			item.BottomSurface = Enum.SurfaceType.Smooth
			item.Parent = root
		end
	end)
	if not ok then root:Destroy(); error(failure) end
	local function sign(name: string,position: Vector3,label: string,color: Color3)
		local marker=Instance.new("Part");marker.Name=name;marker.Anchored=true
		marker.Size=Vector3.new(2,9,2);marker.Position=Config.Origin+position
		marker.CanCollide=false;marker.CanQuery=false;marker.CanTouch=false
		marker.Material=Enum.Material.Wood;marker.Color=palette.Bark;marker.Parent=root
		local gui=Instance.new("BillboardGui");gui.Name="Wayfinding";gui.Size=UDim2.fromOffset(240,44)
		gui.StudsOffsetWorldSpace=Vector3.new(0,5,0)
		gui.AlwaysOnTop=false
		gui.Enabled=false
		gui:SetAttribute("DisplayRange",115)
		gui:AddTag("BattlefieldLabel")
		gui.Parent=marker
		local text=Instance.new("TextLabel");text.Size=UDim2.fromScale(1,1);text.BackgroundColor3=Color3.fromRGB(26,33,29)
		text.BackgroundTransparency=.15;text.BorderSizePixel=0;text.Text=label;text.TextColor3=color
		text.Font=Enum.Font.GothamBold;text.TextSize=16;text.TextWrapped=true;text.Parent=gui
	end
	sign("WarFrontSign",Vector3.new(-45,5,-238),"ПЕЩЕРА РЮТИ",Color3.fromRGB(230,204,150))
	sign("IslandSign",Vector3.new(45,5,238),"ЛОГОВО ГОРИЛЛЫ",Color3.fromRGB(230,204,150))
	for _,side in {-1,1} do
		sign("TopSign"..side,Vector3.new(side*320,5,-52),"ВЕРХНЯЯ ЛИНИЯ",Color3.fromRGB(231,222,186))
		sign("BottomSign"..side,Vector3.new(side*320,5,52),"НИЖНЯЯ ЛИНИЯ",Color3.fromRGB(231,222,186))
	end
	require(script.Parent.ForestLandmarks)(root)
	local count=0
	for _,item in root:GetDescendants() do if item:IsA("BasePart") then count+=1 end end
	assert(count<=Plan.PartBudget,"Forest exceeds the scenery part budget")
	root:SetAttribute("PartCount",count)
	if old then old:Destroy() end
	root.Parent = map
	local lighting=game:GetService("Lighting")
	lighting.ClockTime=14.5;lighting.Brightness=2.5
	lighting.Ambient=Color3.fromRGB(140,143,137);lighting.OutdoorAmbient=Color3.fromRGB(164,168,155)
	lighting.ExposureCompensation=.25
	lighting.FogColor=Color3.fromRGB(184,201,199);lighting.FogStart=155;lighting.FogEnd=610
end
return MapScenery
