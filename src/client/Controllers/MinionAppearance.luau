--!strict
-- Original primitive silhouettes; cosmetic parts never participate in combat queries/physics.
local grip = CFrame.new(0, -.82, 0) * CFrame.Angles(-math.pi/2, 0, 0)
local Appearance = {gemOffset = grip * CFrame.new(0,0,-.54)}
type Outfit={parts: Folder, key: string, links: {{weld: Weld, body: string}}, pull: Attachment?, base: Vector3}
local pool: {[string]: {Outfit}}={}
local active: {[Model]: Outfit}={}
local container=Instance.new("Folder")
container.Name="LocalMinionSkins"
container.Parent=workspace
function Appearance.Release(m: Model)
	local outfit=active[m]
	if not outfit then return end
	active[m]=nil
	outfit.parts.Parent=nil
	for _,link in outfit.links do link.weld.Part0=nil end
	if outfit.pull then
		outfit.pull.Position=outfit.base
		local beam=outfit.pull:FindFirstChildOfClass("Beam")
		if beam then beam.Enabled=false end
	end
	local list=pool[outfit.key]
	if #list<8 then table.insert(list,outfit) else outfit.parts:Destroy() end
end
function Appearance.Skin(m: Model): Folder?
	local outfit=active[m]
	return if outfit then outfit.parts else nil
end
function Appearance.Pull(m: Model): Attachment?
	local outfit=active[m]
	return if outfit then outfit.pull else nil
end
local function socket(part: BasePart, name: string, position: Vector3): Attachment
	local point = Instance.new("Attachment")
	point.Name = name
	point.Position = position
	point.Parent = part
	return point
end
function Appearance.Apply(model: Model): boolean
	if active[model] then return true end
	local kind = model:GetAttribute("MinionType")
	local visual = model:GetAttribute("MinionVisual")
	if not kind or not visual then return false end
	-- The model and limbs can arrive in different replication packets.
	for _, name in {"Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg"} do
		local limb = model:FindFirstChild(name)
		if not limb or not limb:IsA("BasePart") then return false end
	end
	local zetsu = visual == "WhiteZetsu"
	local torso = model:FindFirstChild("Torso") :: BasePart
	local head = model:FindFirstChild("Head") :: BasePart
	local leftArm = model:FindFirstChild("Left Arm") :: BasePart
	local rightArm = model:FindFirstChild("Right Arm") :: BasePart
	local cloth = Color3.fromRGB(39, 49, 65)
	local green = Color3.fromRGB(88, 111, 77)
	local dark = Color3.fromRGB(39, 65, 48)
	local steel = Color3.fromRGB(152, 165, 174)
	local key=tostring(visual)..tostring(kind)
	if not pool[key] then pool[key]={} end
	local cached=table.remove(pool[key])
	if cached then
		for _,link in cached.links do
			local body=model:FindFirstChild(link.body) :: BasePart
			local weld=link.weld
			local part=weld.Part1 :: BasePart
			part.CFrame=body.CFrame*weld.C0
			weld.Part0=body
		end
		active[model]=cached
		cached.parts.Parent=container
		return true
	end
	local folder = Instance.new("Folder"); folder.Name = "MinionCosmetics"; folder.Parent = container
	local outfit: Outfit={key=key,parts=folder,links={},base=Vector3.zero,pull=nil}
	active[model]=outfit
	local function detail(name: string, parent: BasePart, size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?): Part
		local part = Instance.new("Part"); part.Name = name; part.Size = size; part.Color = color
		part.Material = Enum.Material.SmoothPlastic; part.Shape = shape or Enum.PartType.Block
		part.TopSurface = Enum.SurfaceType.Smooth; part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanCollide = false; part.CanTouch = false; part.CanQuery = false; part.Massless = true
		part.CastShadow = false; part.CFrame = parent.CFrame * offset; part.Parent = folder
		local weld = Instance.new("Weld"); weld.C0=offset; weld.Part0 = parent; weld.Part1 = part; weld.Parent = part
		table.insert(outfit.links,{weld=weld,body=parent.Name})
		return part
	end
	if zetsu then
		-- Split organic face, leaf collar and a spine distinguish these from uniformed shinobi.
		detail("FaceGrowth", head, Vector3.new(.55, .95, .14), CFrame.new(-.5, 0, -.52), Color3.fromRGB(163, 187, 139))
		for _, side in { -1, 1 } do
			detail("LeafCollar", torso, Vector3.new(.55, 1.8, 1.4), CFrame.new(side * 1.05, .75, .25) * CFrame.Angles(0, 0, -side * .4), dark, Enum.PartType.Ball)
			detail("RootVein", torso, Vector3.new(.12, 1.6, .12), CFrame.new(side * .5, -.05, -.55) * CFrame.Angles(0, 0, side * .25), green)
			detail("Eye", head, Vector3.new(.19, .12, .09), CFrame.new(side * .37, .12, -.56), Color3.fromRGB(78, 93, 42))
		end
		detail("Spine", torso, Vector3.new(.35, 1.85, .35), CFrame.new(0, 0, .63), green)
		if kind == "Ranged" then
			detail("SeedPod", torso, Vector3.new(1.3, 1.3, .8), CFrame.new(0, .2, .95), dark, Enum.PartType.Ball)
		else
			for _, arm in { leftArm, rightArm } do
				detail("RootBlade", arm, Vector3.new(.2, 1.5, .35), CFrame.new(0, -.65, -.65) * CFrame.Angles(-.3, 0, 0), dark)
			end
		end
	else
		detail("FlakVest", torso, Vector3.new(2.12, 1.65, 1.15), CFrame.new(0, .12, 0), green)
		if kind ~= "Ranged" then detail("VestSeam", torso, Vector3.new(.1, 1.5, .09), CFrame.new(0, .1, -.62), dark) end
		for _, side in { -1, 1 } do
			detail("VestPouch", torso, Vector3.new(.65, .55, .22), CFrame.new(side * .53, -.22, -.66), Color3.fromRGB(116, 133, 92))
			detail("Eye", head, Vector3.new(.17, .09, .08), CFrame.new(side * .36, .03, -.54), cloth)
			local leg = model:FindFirstChild((if side == -1 then "Left" else "Right") .. " Leg") :: BasePart
			if kind ~= "Ranged" then detail("ShinWrap", leg, Vector3.new(1.04, .6, 1.04), CFrame.new(0, -.35, 0), Color3.fromRGB(179, 184, 165)) end
		end
		detail("ForeheadCloth", head, Vector3.new(2.03, .32, 1.03), CFrame.new(0, .27, 0), cloth)
		detail("AlliancePlate", head, Vector3.new(1.05, .27, .1), CFrame.new(0, .27, -.57), steel)
		-- A simple original linked-bars insignia, rather than an external decal asset.
		if kind ~= "Ranged" then detail("AllianceMark", head, Vector3.new(.38, .07, .03), CFrame.new(0, .27, -.635) * CFrame.Angles(0, 0, .35), dark) end
		detail("Belt", torso, Vector3.new(2.08, .23, 1.1), CFrame.new(0, -.82, 0), dark)
		if kind ~= "Ranged" then
			detail("KunaiHandle", rightArm, Vector3.new(.19, .65, .19), CFrame.new(0, -.82, -.48), dark)
			detail("KunaiBlade", rightArm, Vector3.new(.3, 1.02, .13), CFrame.new(0, -1.61, -.49), steel)
		end
	end
	if kind ~= "Ranged" then return true end

	-- Different team silhouettes, one shared hand socket and draw animation.
	local light = if zetsu then Color3.fromRGB(255, 105, 74) else Color3.fromRGB(94, 222, 255)
	local limb = if zetsu then dark else Color3.fromRGB(63, 40, 31)
	local trim = if zetsu then Color3.fromRGB(212, 226, 159) else Color3.fromRGB(224, 161, 65)
	local pack = CFrame.new(.34, .36, .91) * CFrame.Angles(0, 0, -.46)
	if not zetsu then
		detail("Quiver", torso, Vector3.new(.77, 2.5, .66), pack, limb)
	end
	for _, side in { -1, 1 } do
		detail("Fletching", torso, Vector3.new(.22, 1.2, .33),
			pack * CFrame.new(side * .21, 1.58, 0) * CFrame.Angles(0, 0, -side * .12), trim)
	end

	local gem = detail("ChakraGrip", leftArm, Vector3.new(.49,.53,.4), Appearance.gemOffset, light, Enum.PartType.Ball)
	gem.Material = Enum.Material.Neon
	local pull = socket(gem, "BowPull", Vector3.new(0,0,1.4))
	outfit.pull=pull
	outfit.base=pull.Position
	local charge = Instance.new("Beam")
	charge.Name = "DrawnChakra"
	charge.Attachment0 = socket(gem, "Center", Vector3.zero)
	charge.Attachment1 = pull
	charge.Width0 = .14
	charge.Width1 = .055
	charge.Segments = 1
	charge.FaceCamera = true
	charge.Color = ColorSequence.new(light)
	charge.LightEmission = .8
	charge.Enabled = false
	charge.Parent = pull
	for _, side in { -1, 1 } do
		local mid = Vector3.new(0, side * 1.45, -.19)
		local tip = Vector3.new(0, side * 2.42, .86)
		local function segment(a: Vector3, b: Vector3, width: number, color: Color3)
			local frame = grip * CFrame.lookAt((a + b) / 2, b, Vector3.xAxis)
			detail("BowLimb", leftArm, Vector3.new(width, width * .84, (a-b).Magnitude + .09), frame, color)
		end
		segment(Vector3.new(0, 0, -.35), mid, .3, limb)
		segment(mid, tip, .22, trim)
		local cap = detail("BowTip", leftArm, Vector3.one * .29, grip * CFrame.new(tip), light, Enum.PartType.Ball)
		cap.Material = Enum.Material.Neon
		local beam = Instance.new("Beam")
		beam.Name = "ChakraString"
		beam.Attachment0 = socket(cap, "Tip", Vector3.zero)
		beam.Attachment1 = pull
		beam.Width0 = .046
		beam.Width1 = .052
		beam.Segments = 1
		beam.FaceCamera = true
		beam.LightEmission = .55
		beam.Color = ColorSequence.new(light)
		beam.Parent = cap
	end
	return true
end
return Appearance
