--!strict
-- Mesh creation can fail independently for each kit. Keep this path local,
-- untextured and bounded even if the whole valley needs it at once.
local v = Vector3.new
local rgb = Color3.fromHex
local slate, rock, cut = rgb("506464"), rgb("829086"), rgb("B9C2AF")
local ink, timber, tile = rgb("343544"), rgb("624638"), rgb("466976")
local brass, red = rgb("E5B165"), rgb("B33F37")
local foliage: {[string]: {Color3}} = {
	Pine = {rgb("2A5548"), rgb("527E51")},
	Maple = {rgb("517C44"), rgb("8FA951")},
	Sakura = {rgb("CE718B"), rgb("FFBAC0")},
}

local function piece(label: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color = label, size, color
	p.CFrame = CFrame.identity
	p.Anchored, p.Massless = true, true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	return p
end

-- Dimensions and offsets are fractions of the kit's full bounding box.
-- Every child is relative to the same centre. The root stays at identity.
return function(name: string, size: Vector3): BasePart?
	if name == "Brush" or name == "Bamboo" or name == "Tuft" then return nil end
	local root = piece(name, size, slate)
	local function body(scale: Vector3, color: Color3)
		root.Size, root.Color = size * scale, color
	end
	local function add(label: string, scale: Vector3, offset: Vector3, color: Color3, turn: CFrame?, shape: Enum.PartType?)
		local p = piece(label, size * scale, color)
		p.CFrame = CFrame.new(size * offset) * (turn or CFrame.identity)
		if shape then p.Shape = shape end
		p.Parent = root
	end

	local leaves = foliage[name]
	if name == "Cliff" or name == "Mesa" then
		local shelf = name == "Cliff"
		root.Material = Enum.Material.Rock
		body(v(.88, .97, .77), if shelf then slate else rgb("657371"))
		add("Outcrop", v(.67,.7,.78), v(if shelf then -.16 else .16,-.1,.1), rock,
			CFrame.Angles(.14, if shelf then .25 else -.19, if shelf then -.13 else .18))
	elseif name == "Boulder" then
		root.Shape, root.Material, root.Color = Enum.PartType.Ball, Enum.Material.Rock, rock
	elseif leaves then
		local pine = name == "Pine"
		body(v(.13,1,.14), timber)
		add("Crown", v(.98,if pine then .31 else .5,.93), v(0,.1,0), leaves[1],
			CFrame.Angles(0,.13,-.13), Enum.PartType.Ball)
		add("Light", v(if pine then .58 else .74,.36,.72), v(-.1,.31,-.06), leaves[2],
			CFrame.Angles(.07,0,.16), Enum.PartType.Ball)
	elseif name == "DeadTree" then
		body(v(.12,1,.14), timber)
		for _, s in {-1,1} do
			add("Branch", v(.07,.56,.08), v(.19*s,.1+.09*s,0), timber, CFrame.Angles(.2*s,0,-.75*s))
		end
	elseif name == "WestGuardian" or name == "EastGuardian" then
		local west = name == "WestGuardian"
		local armor = if west then rock else rgb("606F72")
		body(v(.51,.47,.52), slate)
		add("Plinth", v(.92,.11,.95), v(0,-.445,0), slate)
		add("Skirt", v(.66,.3,.68), v(0,-.29,0), armor)
		add("Sash", v(.61,.063,.62), v(0,-.11,0), cut)
		add("Mask", v(.27,.17,.36), v(0,.3,.05), cut)
		add("Helm", v(.4,.09,.48), v(0,.39,0), slate)
		add("Seal", v(.08,.12,.13), v(0,.19,.4), cut)
		for _, s in {-1,1} do
			add("Crest", v(.08,.14,.16), v(.14*s,.415,if west then .18 else -.03), armor,
				CFrame.Angles(if west then 0 else -.52,0,if west then -.86*s else .36*s))
			add("Eye", v(.094,.016,.024), v(.06*s,.307,.23), ink, CFrame.Angles(0,0,.19*s))
			add("Pauldron", v(.26,.21,.48), v(.34*s,.097,.02), armor, CFrame.Angles(0,0,.29*s))
			add("Forearm", v(.39,.11,.24), v(.206*s,.054,.29), rock, CFrame.Angles(0,.44*s,-.47*s))
			add("Palm", v(.1,.11,.16), v(.052*s,.117,.404), cut, CFrame.Angles(0,0,.13*s))
		end
	elseif name == "CedarGate" or name == "RockGate" then
		local cedar = name == "CedarGate"
		-- Keep the centre of the passage open.
		root.Transparency = 1
		for _, s in {-1,1} do
			add("Post", v(if cedar then .1 else .21,.86,.76), v(s*.34,-.07,0), if cedar then red else ink)
		end
		add("Lintel", v(1,.16,1), v(0,.384,0), if cedar then tile else rgb("772235"))
	elseif name == "WatchHouse" then
		body(v(.67,.7,.73), rgb("DCC19A"))
		add("Plinth", v(.78,.18,.85), v(0,-.41,0), slate)
		add("Gallery", v(.81,.085,.89), Vector3.zero, timber)
		for _,s in {-1,1} do
			add("Roof", v(1,.075,.56), v(0,.38,.24*s), tile, CFrame.Angles(.31*s,0,0))
		end
	elseif name == "Rampart" then
		body(v(1,1,.78), rgb("A39A82"))
		add("Tiles", v(1,.21,1), v(0,.395,0), tile)
	elseif name == "Ruin" then
		root.Transparency = 1
		add("Pillar", v(.32,1,.63), v(-.28,0,-.12), ink, CFrame.Angles(0,.24,.07))
		add("Stump", v(.33,.53,.64), v(.29,-.235,.11), slate, CFrame.Angles(0,-.11,-.1))
	elseif name == "Relief" then
		body(v(.86,1,.7), rock)
		for _,s in {-1,1} do
			add("Brow", v(.49,.11,.35), v(s*.22,.13,.33), cut, CFrame.Angles(0,0,.36*s))
		end
	elseif name == "Steps" then
		root.Transparency = 1
		for i=1,3 do
			add("Tread", v(1,i/3,1/3), v(0,i/6-.5,(2-i)/3), if i==2 then slate else rock)
		end
	elseif name == "SunLamp" or name == "MoonLamp" then
		body(v(.38,1,.38), ink)
		add("Paper", v(.68,.28,.68), v(0,.09,0), if name == "SunLamp" then rgb("FFE396") else rgb("FF754D"))
		add("Cap", v(1,.13,1), v(0,.29,0), slate)
	elseif name == "SunBanner" or name == "MoonBanner" then
		body(v(.085,1,.18), timber)
		add("Cloth", v(.83,.68,.17), v(0,.1,.15), if name == "SunBanner" then tile else red)
		add("Crest", v(.31,.13,.1), v(0,.18,.26), brass, CFrame.Angles(0,0,math.pi/4))
	else
		root:Destroy()
		return nil
	end
	return root
end
