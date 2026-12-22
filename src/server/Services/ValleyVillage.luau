--!strict
-- The lobby still uses the original forts. Only the chosen valley match
-- opens the two courtyards and replaces the forks with one wide road.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.MapConfig)
local Plan = require(Shared.Game.ValleyPlan)
local teams = Config.teamsFor("SingleLane")
local V, rgb = Vector3.new, Color3.fromRGB
local Village = {}

-- Coordinates on the east bank. Rotate the whole neighbourhood by half
-- a turn on the west, including the doorway setbacks and house footprints.
-- X from the mouth of the pass, |Z|, frontage, depth, eaves, yaw, palette.
local front = Plan.VillageRoadWidth/2 + 4
local lots = {
	-- Short shops have adjoining foundations. Vary the eaves, not the
	-- setback. The first house reaches the cliff, closing the outside bypass.
	{14.5,front+9.25,15,18.5,7,0,1},
	{30.4,front+7,15.2,14,11,0,2},
	{46.4,front+8,15.2,16,8,0,3},
	{39,53,17,13,12,-15,1},
	{59,56,17,14,10,-7,3},
	{86,58,21,14,14,3,1},
	{113,61,22,15,10,6,2},
	{141,25,13,10,9,75,3},
}
-- The two rows of round houses are staggered in the original forts.
-- Fit one shop between the cylinders on each side of the plaza.
local cornerShops = {
	[-1]={79,40,7,15,8,0,2},
	[1]={80.6,40,10.4,15,8,0,2},
}
local plaster = {rgb(238,202,147),rgb(219,163,109),rgb(241,218,175)}
local tile = {rgb(48,105,114),rgb(59,79,99),rgb(197,85,43)}
local slate = {rgb(100,98,109),rgb(88,95,111),rgb(122,110,113)}
local zinc = {rgb(42,52,74),rgb(98,43,57),rgb(55,70,83)}

local function house(parent: Instance, frame: CFrame, blue: boolean, lot: {number}, bank: number)
	local w,d,h = lot[3],lot[4],lot[5]
	local tone = (lot[7] + (if bank>0 then 1 else 0) - 1)%3+1
	local wall = if blue then plaster[tone] else slate[tone]
	local roof = if blue then tile[tone] else zinc[tone]
	local wood = if blue then rgb(95,53,39) else rgb(47,41,54)
	local band = if blue then rgb(159,62,36) else rgb(137,36,46)
	local glass = if blue then rgb(56,69,76) else rgb(242,137,66)
	local block = Instance.new("Model")
	block.Name = if blue then "CedarHouse" else "RainHouse"
	-- Only masonry blocks movement, blink placement, and attacks.
	local function part(name: string, size: Vector3, localFrame: CFrame, color: Color3, solid: boolean?): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, frame*localFrame, color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored, p.CanTouch = true, false
		p.CanCollide, p.CanQuery = solid == true, solid == true
		p.CastShadow = solid == true or name=="Tiles"
		p.Parent = block
		return p
	end
	local function box(name: string, x: number,y: number,z: number, a: number,b: number,c: number, color: Color3)
		part(name,V(a,b,c),CFrame.new(x,y,z),color)
	end
	block.PrimaryPart = part("House",V(w,h+.35,d),CFrame.new(0,h*.5-.175,0),wall,true)
	box("Footing",0,.58,0,w+.32,1.22,d+.32,wood)
	box("Lintel",0,h-.35,0,w+.55,.67,d+.55,wood)
	box("Shutters",0,h-2,0,w+.09,1.65,d+.09,glass)
	box("Sill",0,h-3,0,w+.38,.37,d+.38,band)
	for _,s in {-1,1} do
		box("Post",s*(w*.5-.22),h*.5,0,.48,h,d+.21,wood)
		box("Mullion",s*w*.18,h-2,0,.28,2.2,d+.15,wood)
	end
	local z=d*.5
	box("Door",0,2.25,z+.085,3.3,4.5,.2,wood)
	box("Canopy",0,4.52,z+1.02,w*.62,.42,2.46,band)
	box("Shop curtain",0,3.77,z+2.05,w*.45,1.17,.14,if blue then roof else band)
	for _,s in {-1,1} do
		local lamp=part("Lantern",V(.86,1.42,.86),CFrame.new(s*w*.279,3.65,z+1.72),rgb(255,179,74))
		lamp.Shape=Enum.PartType.Ball
	end
	-- Paired roof planes, a projecting ridge and raised end tiles.
	local rise = if blue then 2.55 else 1.75
	local run = z+1.45
	local pitch = math.atan(rise/run)
	local length = math.sqrt(run^2+rise^2)
	for _,s in {-1,1} do
		local cf = CFrame.new(0,h+rise*.5,s*run*.5)*CFrame.Angles(s*pitch,0,0)
		local gable=part("Gable",V(w,rise,z),CFrame.new(0,h+rise*.5,s*z*.5)*CFrame.Angles(0,if s>0 then math.pi else 0,0),wall)
		gable.Shape=Enum.PartType.Wedge
		part("Tiles",V(w+2.52,.68,length),cf,roof)
		part("Fascia",V(w+2.67,.39,.56),cf*CFrame.new(0,-.32,s*(length*.5-.17)),wood)
		part("Eave",V(w+2.63,.19,.49),cf*CFrame.new(0,.35,s*(length*.5-.34)),roof:Lerp(wood,.36))
	end
	if h>=10 then
		box("Lower windows",0,3.12,0,w+.1,1.76,d+.08,glass)
		box("Timber",0,2.19,0,w+.41,.35,d+.3,wood)
	end
	box("Ridge",0,h+rise+.21,0,w+3.23,.68,.89,roof:Lerp(wood,.42))
	if blue then
		for _,s in {-1,1} do
			box("Finial",s*(w*.5+1.25),h+rise+.53,0,.62,.98,.96,rgb(225,162,75))
		end
	else
		local x = w*.29
		box("Flue",x,h+rise,-2,1.6,4.2,1.6,wood)
		box("Vent cap",x,h+rise+2.1,-2,2.03,.48,2.03,band)
	end
	block.Parent = parent
end

-- Original tenements consist of individual pieces in one folder. Match
-- each piece to its nearest original centre before moving all four homes.
-- First two columns use unscaled fortress X/Z, last two use village studs.
local frontage = {
	{-30,54,60,-front-5.5}, {-14,62,70.4,-front-8},
	{31,58,60,front+5.5}, {44,49,70.4,front+8},
}
local function setBack(homes: Instance, frame: CFrame, scale: number)
	local distance = Plan.FortressX - Plan.VillageStartX
	for _,p in homes:GetChildren() do
		if not p:IsA("BasePart") then continue end
		local pos = frame:PointToObjectSpace(p.Position)/scale
		if pos.Z < 35 then continue end -- leave the rear town and spring intact
		if p.Name=="Trunk" or p.Name=="Summer canopy" then
			-- The courtyard trees are separate from the house facades.
			p.CFrame += frame.XVector * (math.sign(pos.X)*11)
			continue
		end
		local best, nearest = frontage[1], math.huge
		for _,lot in frontage do
			local d = (pos.X-lot[1])^2 + (pos.Z-lot[2])^2
			if d<nearest then best,nearest=lot,d end
		end
		p.CFrame += frame.XVector*(best[4]-best[1]*scale)
			+ frame.ZVector*(distance-best[3]-best[2]*scale)
	end
end

local function alignPaving(court: Instance, frame: CFrame)
	-- The court is slightly raised. Start the upper paving where its
	-- whole width fits on the circle and keep the original surface height.
	local near = Plan.CourtyardX-7
	local far = Plan.VillageRoadEndX
	for _,p in court:GetChildren() do
		if not p:IsA("BasePart") then continue end
		if p.Name=="Side street" or p.Name=="Inlaid border" or p.Name=="Spring path" or p.Name=="Path trim" then
			p:Destroy()
		elseif p.Name=="Approach" or p.Name=="Main street" then
			local localPos=frame:PointToObjectSpace(p.Position)
			if math.abs(localPos.X)>10 then
				p:Destroy()
			else
				p.Size=V(Plan.VillageRoadWidth,p.Size.Y,far-near)
				p.CFrame=frame*CFrame.new(0,localPos.Y,Plan.FortressX-(near+far)*.5)
			end
		end
	end
end

local function openCourt(grounds: Instance, blue: boolean)
	local layout = if blue then teams.Blue else teams.Red
	local frame = CFrame.new(Config.Origin)*layout.Frame
	local walls = grounds:FindFirstChild(if blue then "Perimeter and gates" else "Floodgates")
	if walls then walls:Destroy() end
	-- The foreground tendrils were fastened to the floodgates. Keep the
	-- distant roots on the reservoir and the tower silhouettes behind it.
	local roots = grounds:FindFirstChild("Divine roots")
	if roots then
		for _,p in roots:GetChildren() do
			if p:IsA("BasePart") and frame:PointToObjectSpace(p.Position).Z > -25 then p:Destroy() end
		end
	end
	alignPaving(assert(grounds:FindFirstChild(if blue then "Courtyard" else "Canal court")),frame)
	setBack(assert(grounds:FindFirstChild(if blue then "Residential quarter" else "Rain district")),frame,layout.Scale)
end

function Village.Build(map: Folder)
	local decorations = map:FindFirstChild("Decorations")
	local bases,spawns = map:FindFirstChild("Bases"),map:FindFirstChild("SpawnPoints")
	assert(decorations and bases and spawns)
	for _,blue in {true,false} do
		local id = if blue then "Blue" else "Red"
		local layout = if blue then teams.Blue else teams.Red
		local fort = decorations:FindFirstChild(layout.Template)
		local base = bases:FindFirstChild(id.."Base")
		local points = spawns:FindFirstChild(id)
		local spawn = points and points:FindFirstChild("Hero")
		assert(fort and fort:IsA("Model") and base and base:IsA("Model") and spawn and spawn:IsA("SpawnLocation"))
		-- The lobby already registered these instances with the combat,
		-- fountain and respawn services. Move them together, keeping identity.
		fort:PivotTo(CFrame.new(Config.Origin)*layout.Frame)
		base:PivotTo(CFrame.new(Config.Origin+layout.Base))
		spawn.CFrame = CFrame.lookAlong(Config.Origin+layout.Hero,layout.Frame.ZVector)
		spawn:SetAttribute("FountainCenter",Config.Origin+layout.Spring)
		local grounds = fort:FindFirstChild("Grounds")
		if not grounds then continue end
		openCourt(grounds,blue)
		local origin = CFrame.new(Config.Origin+Vector3.yAxis)*CFrame.Angles(0,if blue then math.pi else 0,0)
			* CFrame.new(Plan.VillageStartX,0,0)
		local district = Instance.new("Model")
		district.Name = if blue then "CedarVillage" else "RainVillage"
		for _,bank in {-1,1} do
			local shop=cornerShops[bank]
			local face=if bank>0 then math.pi else 0
			house(district,origin*CFrame.new(shop[1],0,shop[2]*bank)*CFrame.Angles(0,face,0),blue,shop,bank)
			for _,lot in lots do
				local yaw = face + math.rad(lot[6])*bank
				house(district,origin*CFrame.new(lot[1],0,lot[2]*bank)*CFrame.Angles(0,yaw,0),blue,lot,bank)
			end
		end
		district.Parent = decorations
	end
end
return Village
