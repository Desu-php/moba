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
		-- Both face local +Z. Mirror the raised hand towards the waterfall.
		local hashirama = name == "WestGuardian"
		local inner = if hashirama then 1 else -1
		local hair, light = rgb("415858"), rgb("9FAA95")
		local turn = CFrame.Angles
		body(v(.42,.22,.29), slate)
		add("Plinth", v(.9,.058,.76), v(0,-.471,0), slate)
		add("Belt", v(.5,.042,.36), v(0,.011,0), hair)
		add("Collar", v(.38,.099,.35), v(0,.245,0), slate)
		for i=0,2 do
			add("Breastplate", v(.49+i*.039,.072,.346+i*.014), v(0,.069+i*.071,0),
				if i==1 then rock else light, turn(-.06,0,0))
		end
		for _, s in {-1,1} do
			local step = s*inner*.069
			add("Sandal", v(.19,.056,.34), v(.154*s,-.416,step+.066), rock, turn(0,.12*s,0))
			add("Shin", v(.142,.18,.16), v(.154*s,-.327,step), slate)
			add("Trouser", v(.226,.19,.26), v(.145*s,-.225,step*.7), hair, turn(0,0,.09*s))
			add("Skirt", v(.27,.223,.32), v(.163*s,-.114,step*.44+.034), rock, turn(-.14,0,.18*s))
			add("Sleeve", v(.19,.2,.26), v(.353*s,.084,.058), slate, turn(-.36,0,.09*s))
			for i=0,2 do
				add("Pauldron", v(.193,.057,.37), v((.39-i*.035)*s,.105+i*.055,.019),
					if i==1 then rock else light, turn(0,0,.26*s))
			end
		end
		add("Apron", v(.171,.172,.053), v(0,-.098,.2), light, turn(-.13,0,0))
		add("Guard", v(.162,.32,.18), v(-inner*.369,-.128,.091), rock, turn(-.05,0,-inner*.11))
		add("Wrist", v(.15,.159,.16), v(-inner*.302,.024,.198), light, turn(-.94,0,inner*.46))
		add("Hilt", v(.34,.028,.065), v(-inner*.18,.016,.277), slate, turn(0,0,inner*.48))
		add("Grip", v(.118,.074,.126), v(-inner*.225,.004,.27), cut, turn(0,0,inner*.48))
		add("Fold", v(.166,.202,.185), v(inner*.281,.064,.209), rock, turn(.28,0,inner*.16))
		add("Forearm", v(.15,.217,.172), v(inner*.212,.142,.278), light, turn(.49,0,inner*.49))
		add("Seal", v(.114,.078,.122), v(inner*.107,.249,.366), cut)
		for _, s in {-1,1} do
			add("Finger", v(.037,.092,.042), v(inner*.112+s*.022,.323,.372), light)
		end
		add("Face", v(.245,.14,.267), v(0,.34,.059), light)
		add("Nose", v(.042,.052,.045), v(0,.335,.197), cut, turn(-.25,0,0))
		for _, s in {-1,1} do
			add("Eye", v(.078,.012,.018), v(.061*s,.355,.193), ink, turn(0,0,.19*s))
		end
		add("Crown", v(.292,.084,.33), v(0,.432,.018), slate, nil, Enum.PartType.Ball)
		if hashirama then
			add("LongHair", v(.324,.407,.22), v(0,.227,-.191), hair, turn(.21,0,0))
			add("Headband", v(.287,.041,.333), v(0,.397,.046), slate)
			add("Plate", v(.196,.032,.025), v(0,.398,.214), cut)
			for _, s in {-1,1} do
				add("Temple", v(.051,.11,.149), v(s*.126,.351,.075), slate, turn(.22,0,0))
			end
		else
			-- The tips of the wedges fan out behind Madara's shoulders.
			for i=0,3 do
				add("Lock", v(.314+i*.032,.115,.447), v(0,.427-i*.062,-.205),
					if i%2==0 then slate else hair, turn(.21-i*.212,0,0), Enum.PartType.Wedge)
			end
			add("Fringe", v(.104,.216,.071), v(.094,.343,.218), slate, turn(.05,0,.293))
			add("Bangs", v(.067,.162,.073), v(-.133,.364,.166), hair, turn(-.15,0,-.165))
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
