--!strict
-- The costume uses the same visible R15 body, joints and pose library as the other heroes.
local TweenService = game:GetService("TweenService")
local Appearance = {}
local VERSION = "Kakashi-R15-v2"

local v, cf, rotate = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local ink = rgb(25, 27, 42)
local navy = rgb(43, 49, 73)
local glove = rgb(32, 37, 56)
local skin = rgb(242, 200, 166)
local steel = rgb(192, 200, 211)
local olive = rgb(121, 133, 97)
local trim = rgb(70, 79, 62)
local cloth = rgb(224, 218, 204)
local red = rgb(181, 55, 55)
local silver, frost, shade = rgb(210, 213, 226), rgb(241, 241, 246), rgb(147, 155, 179)
local cylinder, ball = Enum.PartType.Cylinder, Enum.PartType.Ball
local upright = rotate(0, 0, math.pi/2)
local forward = rotate(0, math.pi/2, 0)

type Make = (string, Vector3, Color3, CFrame, Enum.PartType?, BasePart?) -> Part

-- Each lock is a single pointed solid. Aim its tip from the centre of the
-- rectangular root, accounting for the off-centre apex of a Roblox corner wedge.
local function hair(make: Make)
	make("HairBase", v(1.47, .91, 1.30), shade, cf(-.09, .488, .035), ball)
	make("SilverCrown", v(1.46, .75, 1.25), silver, cf(-.07, .68, .035), ball)
	local function lock(root: Vector3, tip: Vector3, width: number, depth: number, color: Color3)
		local dir = tip - root
		local h = math.sqrt(dir:Dot(dir) - (width*width + depth*depth)/4)
		local x = dir:Cross(Vector3.zAxis).Unit
		local axis = CFrame.fromMatrix(root, x, dir.Unit)
		local diagonal = v(width/2, h, -depth/2).Unit
		local align = CFrame.fromAxisAngle(diagonal:Cross(Vector3.yAxis).Unit, math.acos(diagonal.Y))
		make("SilverHairLock", v(width, h, depth), color, axis * align * cf(0, h/2, 0), Enum.PartType.CornerWedge)
	end
	-- Rear fan, then the ridge and the low fringe on the covered-eye side.
	lock(v(.38,.48,.26), v(.86,.88,.53), .47,.43, shade)
	lock(v(.18,.60,.33), v(.29,1.23,.77), .55,.51, silver)
	lock(v(-.10,.54,.38), v(-.58,1.17,.93), .61,.58, silver)
	lock(v(-.28,.38,.36), v(-1.01,.74,.80), .61,.54, shade)
	lock(v(-.40,.37,.21), v(-1.07,.20,.46), .46,.47, shade)
	lock(v(.44,.49,-.04), v(.86,.91,-.15), .41,.51, silver)
	lock(v(.38,.57,-.05), v(.64,1.18,-.20), .46,.60, frost)
	lock(v(.20,.64,-.07), v(.27,1.39,-.18), .56,.63, silver)
	lock(v(.03,.61,-.08), v(-.24,1.47,-.12), .62,.67, frost)
	lock(v(-.12,.63,.01), v(-.79,1.42,.08), .61,.63, silver)
	lock(v(-.33,.57,.02), v(-1.13,1.19,.16), .58,.67, silver)
	lock(v(-.40,.50,-.05), v(-1.21,.84,-.08), .55,.62, frost)
	lock(v(-.35,.42,-.14), v(-1.16,.44,-.23), .53,.58, silver)
	lock(v(-.33,.49,-.27), v(-.93,.10,-.43), .40,.47, shade)
	lock(v(.39,.57,-.413), v(-.37,1.16,-.55), .53,.44, frost)
	lock(v(.15,.566,-.458), v(-.91,.94,-.53), .59,.46, silver)
	lock(v(.155,.57,-.49), v(-.875,.378,-.57), .412,.38, silver)
	lock(v(-.218,.445,-.417), v(-.782,.165,-.588), .385,.428, shade)
	lock(v(.37,.514,-.32), v(.61,1.015,-.531), .456,.398, silver)
end

local function face(model: Model, folder: Folder, head: BasePart, make: Make)
	local radius = if head:IsA("MeshPart") then head.Size.Z/2 else .625
	local mask = radius*2 + .075
	make("ClothMask", v(.561, mask, mask), navy, cf(0,-.302,-.014)*upright, cylinder)
	make("MaskHem", v(.043, mask+.014, mask+.014), glove, cf(0,-.029,-.014)*upright, cylinder)
	make("MaskBack", v(.60, 1.226, 1.051), navy, cf(0,.037,.134)*upright, cylinder)
	make("NeckWrap", v(.17, 1.16, 1.16), glove, cf(0,-.558,0)*upright, cylinder)
	local markings: {Part} = {}
	local function eye(side: number): Part
		-- Curve the ink, iris and eyelid around the actual surface of the head.
		local axis = cf(0,.061,0)*rotate(0,-side*.426,0)*cf(0,0,-radius)
		if side < 0 then
			make("EyeScar", v(.026,.339,.024), rgb(167,99,89), axis*cf(0,.025,.002)*rotate(0,0,-.13))
		end
		make("EyeWhite", v(.32,.135,.060), rgb(255,248,234), axis*rotate(0,0,side*.085), ball)
		local iris = make(if side < 0 then "LeftSharingan" else "RightIris", v(.123,.123,.037), ink, axis*cf(0,0,-.028), ball)
		make("Pupil", v(.05,.061,.025), ink, axis*cf(0,0,-.046), ball)
		make("Catchlight", v(.03,.03,.017), frost, axis*cf(.024,.021,-.056), ball)
		make("Eyelid", v(.34,.031,.041), ink, axis*cf(0,.052,-.027)*rotate(0,0,side*.10))
		make("Brow", v(.32,.037,.035), rgb(83,85,103), axis*cf(.022*side,.114,-.011)*rotate(0,0,side*.21))
		if side < 0 then
			for i = 1,3 do
				local a = i*2*math.pi/3
				table.insert(markings, make("Tomoe", v(.019,.029,.015), ink, axis*rotate(0,0,a)*cf(.04,0,-.046)*rotate(0,0,.55), ball))
			end
		end
		return iris
	end
	eye(1)
	local left = eye(-1)
	local closed = cf(0,.222,-.015)*rotate(0,0,.365)
	local raised = cf(0,.413,-.015)*rotate(0,0,.025)
	-- WeldConstraint captures the relative placement when the rig enters Workspace.
	-- Build the whole assembly in its actual starting pose, even on an active spawn.
	local active = model:GetAttribute("KakashiEyeActive") == true
	local initial = if active then raised else closed
	local band = make("ForeheadProtector", v(.369,1.406,1.406), glove, initial*upright, cylinder)
	local weld = band:FindFirstChildOfClass("Weld") :: Weld
	-- Only the cloth is animated. Its hardware follows rigidly, while the HUD
	-- and clone builders still receive a head-relative offset for every piece.
	local hardware: {[Part]: CFrame} = {}
	local function detail(name: string, size: Vector3, color: Color3, offset: CFrame, shape: Enum.PartType?)
		offset = cf(-.059,0,.011)*offset
		local p = make(name, size, color, initial*offset, shape, band)
		hardware[p] = offset
	end
	detail("PlateRim", v(.855,.34,.074), ink, cf(0,0,-.711))
	detail("LeafPlate", v(.814,.295,.053), steel, cf(0,0,-.736))
	for _,side in {-1,1} do
		for _,y in {-.084,.084} do
			detail("Rivet", v(.042,.042,.025), trim, cf(side*.35,y,-.765), ball)
		end
	end
	detail("LeafCrest", v(.018,.173,.173), ink, cf(0,0,-.765)*forward, cylinder)
	detail("LeafSpiral", v(.015,.116,.116), steel, cf(0,0,-.771)*forward, cylinder)
	detail("LeafCurl", v(.074,.032,.016), ink, cf(-.027,-.011,-.778)*rotate(0,0,.29))
	detail("LeafStem", v(.118,.029,.02), ink, cf(-.092,.068,-.77)*rotate(0,0,-.54))
	detail("LeafPoint", v(.116,.027,.02), ink, cf(.087,-.073,-.77))
	detail("LeafEdge", v(.108,.027,.02), ink, cf(.109,-.033,-.77)*rotate(0,0,-.91))

	local function updateEye()
		local visible = model:GetAttribute("KakashiEyeActive") == true
		if visible ~= active then
			local frame = if visible then raised else closed
			local target = frame*upright
			TweenService:Create(weld, TweenInfo.new(.23, Enum.EasingStyle.Sine), {C0=target}):Play()
			active = visible
			band:SetAttribute("CosmeticOffset", target)
			for part, offset in hardware do part:SetAttribute("CosmeticOffset", frame*offset) end
		end
		local advanced = visible and model:GetAttribute("KakashiMangekyoActive") == true
		for _,mark in markings do mark.Size = if advanced then v(.077,.024,.015) else v(.019,.029,.015) end
		left.Color = if advanced then rgb(241,33,46) elseif visible then rgb(190,27,42) else ink
	end
	updateEye()
	local normal = model:GetAttributeChangedSignal("KakashiEyeActive"):Connect(updateEye)
	local advanced = model:GetAttributeChangedSignal("KakashiMangekyoActive"):Connect(updateEye)
	folder.Destroying:Once(function()
		normal:Disconnect()
		advanced:Disconnect()
	end)
end

local function vest(torso: BasePart, make: Make)
	local z, top = torso.Size.Z/2, torso.Size.Y/2
	local canvas = rgb(142,151,112)
	make("CollarBack", v(1.72,.37,.29), trim, cf(0,top,-.15+z))
	make("ZipTape", v(.105,2*top,.063), trim, cf(0,0,-z))
	make("VestZip", v(.032,2*top,.045), steel, cf(0,0,-z-.032))
	make("ZipPull", v(.073,.145,.046), steel, cf(0,top-.10,-z-.061))
	for _,side in {-1,1} do
		local x = side*.496
		make("FlakCollar", v(.365,.41,1.03), olive, cf(side*.745,top+.022,0)*rotate(0,0,side*.15))
		make("ShoulderFlap", v(.59,.26,.089), trim, cf(side*.656,top-.117,-z-.024)*rotate(0,0,side*.095))
		make("ShoulderTab", v(.535,.218,.070), canvas, cf(side*.656,top-.108,-z-.049)*rotate(0,0,side*.095))
		make("Snap", v(.065,.065,.035), steel, cf(side*.52,top-.14,-z-.089), ball)
		make("PocketBinding", v(.67,.81,.105), trim, cf(x,-.089,-z-.038))
		for i = -1,1 do
			make("ChestPocket", v(.183,.745,.112), canvas, cf(x+i*.207,-.085,-z-.07))
		end
		make("PocketStrap", v(.644,.065,.064), trim, cf(x,-.075,-z-.118))
	end
	make("FlakBackPatch", v(.044,.735,.735), trim, cf(0,.019,z)*forward, cylinder)
	make("BackCrest", v(.041,.657,.657), red, cf(0,.019,z+.026)*forward, cylinder)
	make("CrestRing", v(.032,.424,.424), trim, cf(0,.019,z+.043)*forward, cylinder)
	make("CrestCentre", v(.028,.276,.276), red, cf(-.027,.019,z+.055)*forward, cylinder)
	make("CrestCurl", v(.176,.065,.035), trim, cf(-.076,-.018,z+.069)*rotate(0,0,.36))
end

function Appearance.Apply(model: Model)
	local head = model:FindFirstChild("Head")
	local torso = model:FindFirstChild("UpperTorso")
	if not head or not head:IsA("BasePart") or not torso or not torso:IsA("BasePart") then return end
	local old = model:FindFirstChild("HeroAppearance")
	if old and old:GetAttribute("AppearanceVersion") == VERSION then return end
	local folder = Instance.new("Folder")
	folder.Name = "HeroAppearance"

	local function on(body: BasePart): Make
		return function(name, size, color, offset, shape, rigid)
			local p = Instance.new("Part")
			p.Name = name
			p.Shape = shape or Enum.PartType.Block
			p.Size = size
			p.Color = color
			p.Material = Enum.Material.SmoothPlastic
			p.CastShadow = size.X*size.Y*size.Z > .05
			p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
			p:SetAttribute("HeroCosmetic", true)
			p:SetAttribute("CosmeticBody", body.Name)
			p:SetAttribute("CosmeticOffset", offset)
			p.CFrame = body.CFrame*offset
			if rigid then
				local joint = Instance.new("WeldConstraint")
				joint.Part0 = rigid
				joint.Part1 = p
				joint.Parent = p
			else
				local weld = Instance.new("Weld")
				weld.Name = "FormVisualWeld"
				weld.Part0, weld.Part1, weld.C0 = body, p, offset
				weld.Parent = p
			end
			p.Parent = folder
			return p
		end
	end

	for _,item in model:GetChildren() do
		if item:IsA("Accessory") or item:IsA("Clothing") or item:IsA("ShirtGraphic") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Transparency = if item.Name == "HumanoidRootPart" then 1 else 0
			item.Material = Enum.Material.SmoothPlastic
			item.Color = if item == head then skin elseif item == torso then olive
				elseif item.Name:find("Hand") or item.Name:find("Foot") then glove else navy
		end
	end
	if head:IsA("MeshPart") then head.TextureID = "" end
	for _,item in head:GetChildren() do if item:IsA("Decal") then item:Destroy() end end
	local helmet = on(head)
	hair(helmet)
	face(model, folder, head, helmet)
	vest(torso, on(torso))

	local function limb(name: string, dress: (Make, Vector3) -> ())
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then dress(on(part), part.Size) end
	end
	limb("LowerTorso", function(make, size)
		make("UtilityBelt", v(size.X+.025,size.Y*.86,size.Z+.044), olive, cf(0,.025,0))
		make("BeltZip", v(.037,size.Y*.86,.04), steel, cf(0,.025,-size.Z/2-.03))
		make("ToolPouch", v(.6,.434,.296), trim, cf(.46,-.052,size.Z/2+.134))
		make("PouchFlap", v(.62,.185,.105), olive, cf(.46,.062,size.Z/2+.265))
	end)
	for _,side in {"Left","Right"} do
		local sign = if side == "Left" then -1 else 1
		limb(side.."UpperArm", function(make, size)
			local base = cf(sign*.245,.115,-size.Z/2)
			make("SleeveBadge", v(.043,.47,.47), ink, base*forward, cylinder)
			make("SleeveCrest", v(.044,.41,.41), red, base*cf(0,0,-.024)*forward, cylinder)
			make("SleeveRing", v(.03,.249,.249), ink, base*cf(0,0,-.039)*forward, cylinder)
			make("SleeveCurl", v(.026,.154,.154), red, base*cf(.019,0,-.049)*forward, cylinder)
			make("SleeveTail", v(.10,.038,.024), ink, base*cf(-.018,-.014,-.061)*rotate(0,0,-.39))
		end)
		limb(side.."LowerArm", function(make, size)
			make("Cuff", v(size.X+.015,.07,size.Z+.015), glove, cf(0,-size.Y*.286,0))
			make("Wrist", v(size.X+.012,.125,size.Z+.012), skin, cf(0,-size.Y*.37,0))
		end)
		limb(side.."Hand", function(make, size)
			make("GlovePlate", v(.048,.2,.508), steel, cf(sign*size.X/2,0,0))
		end)
		limb(side.."LowerLeg", function(make, size)
			for i = -1,1 do
				make("ShinWrap", v(size.X+.013,.118,size.Z+.025), if i == 0 then rgb(190,185,177) else cloth, cf(0,-.232+i*.115,0))
			end
		end)
		limb(side.."Foot", function(make, size)
			make("SandalSole", v(size.X+.015,.083,size.Z+.06), ink, cf(0,-size.Y/2+.042,-.021))
			make("SandalToes", v(.683,.145,.15), skin, cf(0,-.004,-size.Z/2+.02))
		end)
	end
	limb("RightUpperLeg", function(make, size)
		for _,y in {-.259,.042} do
			make("ThighStrap", v(size.X+.021,.13,size.Z+.026), cloth, cf(0,y,0))
		end
		make("KunaiHolster", v(.166,.575,.47), glove, cf(size.X/2+.072,-.12,.02))
	end)

	folder:SetAttribute("AppearanceForm", "Kakashi")
	folder:SetAttribute("AppearanceVersion", VERSION)
	folder:SetAttribute("AppearanceParts", #folder:GetChildren())
	folder:SetAttribute("AppearanceDescendants", #folder:GetDescendants())
	if old then old:Destroy() end
	folder.Parent = model
	model:SetAttribute("HeroVisualForm", "Kakashi")
	model:SetAttribute("HeroAppearanceVersion", VERSION)
end

return Appearance
