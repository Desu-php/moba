--!strict
-- The two sentries share the same R15 uniform. Mask, hairstyle and equipment
-- distinguish the two roles, including from above and from behind.
type Add = (string, string, Vector3, Color3, CFrame, Enum.PartType?, Enum.Material?) -> Part
local v, cf, rot, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local ball, cylinder, wedge = Enum.PartType.Ball, Enum.PartType.Cylinder, Enum.PartType.Wedge
local upright, forward = rot(0,0,math.pi/2), rot(0,math.pi/2,0)
local ink, cloth, glove = rgb(18,21,34), rgb(43,50,69), rgb(31,36,51)
local porcelain, rim = rgb(251,244,222), rgb(162,168,177)
local steel, shadow, silver = rgb(161,176,187), rgb(88,102,120), rgb(218,229,234)
local vermilion, indigo, brass = rgb(193,43,43), rgb(34,67,103), rgb(224,174,97)
local skin = rgb(222,167,133)

local function mask(add: Add, fox: boolean)
	local paint = if fox then vermilion else indigo
	add("Head","MaskBand",v(.135,1.34,1.34),glove,cf(0,.07,0)*upright,cylinder)
	add("Head","MaskRim",v(1.49,1.30,.57),rim,cf(0,.02,-.47),ball)
	add("Head","Porcelain",v(1.45,1.26,.56),porcelain,cf(0,.03,-.52),ball)

	-- Tangent frames on the moulded shell keep the painted strokes on the
	-- cheeks instead of floating in front of them at oblique camera angles.
	local function stroke(name: string, x: number, y: number, angle: number, w: number, h: number, color: Color3, lift: number)
		local d = math.sqrt(1 - (x/.725)^2 - ((y-.03)/.63)^2)
		local p = v(x,y,-.52-.28*d)
		local normal = v(x/.725^2,(y-.03)/.63^2,-d/.28).Unit
		local tangent = CFrame.lookAt(p+normal*lift,p+normal)*rot(0,0,angle)
		add("Head",name,v(w,h,.047),color,tangent,ball)
	end
	for _,s in {-1,1} do
		local height = if fox then .635 else .442
		local ear = cf(.476*s,.53,-.49)*rot(0,0,s*(if fox then .11 else .29))*rot(0,s*math.pi/2,0)
		add("Head","MaskEar",v(.244,height,.45),porcelain,ear,wedge)
		add("Head","EarEnamel",v(.04,height*.64,.255),paint,ear*cf(.12*s,-.04,.032),wedge)
		local slant = s*(if fox then .365 else .19)
		stroke("PaintedLid",.335*s,.103,slant,.5,.19,paint,0)
		stroke("EyeSlit",.30*s,.068,slant,.39,.124,ink,.018)
		if fox then
			stroke("Whisker",.415*s,-.125,.33*s,.36,.081,paint,0)
			stroke("Whisker",.366*s,-.245,.33*s,.289,.065,paint,0)
		else
			stroke("Fang",.39*s,-.132,1.16*s,.44,.091,paint,0)
			stroke("FangTip",.25*s,-.324,.59*s,.256,.075,paint,0)
			stroke("WolfBrow",.176*s,.333,.82*s,.341,.089,paint,0)
		end
		add("Head","Mouth",v(.145,.028,.035),ink,cf(.06*s,-.334,-.807)*rot(0,0,-.37*s))
	end
	if fox then
		add("Head","BrowSeal",v(.171,.171,.042),vermilion,cf(0,.334,-.761)*rot(.239,0,math.pi/4))
	end
	add("Head","Muzzle",v(if fox then .39 else .475,.367,.256),porcelain,cf(0,-.236,-.706),ball)
	add("Head","Nose",v(.171,.095,.067),ink,cf(0,-.217,-.822),ball)
end

local function hair(add: Add, fox: boolean)
	local hairColor = if fox then rgb(51,37,51) else rgb(47,64,87)
	local light = if fox then rgb(92,56,66) else rgb(78,99,123)
	add("Head","Crown",v(1.475,.873,1.31),hairColor,cf(0,.406,.085),ball)
	for _,s in {-1,1} do
		add("Head","Temple",v(.30,.812,.454),hairColor,cf(.58*s,.112,-.098)*rot(.2,0,.11*s),wedge)
	end
	if fox then
		-- High tied tail, well above the scroll at the waist.
		local tie = cf(0,.67,.583)*rot(-.51,0,0)
		add("Head","HairTie",v(.235,.43,.43),vermilion,tie*forward,cylinder)
		add("Head","TieBead",v(.086,.456,.456),brass,tie*cf(0,0,.024)*forward,cylinder)
		add("Head","TopKnot",v(.61,.551,.66),light,cf(0,.797,.9),ball)
		for _,s in {-1,1} do
			add("Head","FoxTail",v(.38,1.065,.525),hairColor,cf(.149*s,.411,1.058)*rot(2.84,.36*s,.172*s),wedge)
		end
	else
		for i = -2,2 do
			add("Head","WolfMane",v(.39,.715,.71),if i%2==0 then hairColor else light,
				cf(.29*i,.689-.066*math.abs(i),.244)*rot(.52,.33*i,-.32*i),wedge)
		end
	end
end

local function uniform(rig: Model, add: Add, fox: boolean)
	local function size(name: string): Vector3
		return (rig:FindFirstChild(name) :: BasePart).Size
	end
	for _,part in rig:GetChildren() do
		local name: string = part.Name
		if part:IsA("BasePart") and name~="HumanoidRootPart" then
			part.Color = if name:find("UpperArm") then skin
				elseif name:find("Hand") or name:find("Foot") or name=="Head" then glove else cloth
			part.Material = Enum.Material.SmoothPlastic
		end
	end
	local torso = size("UpperTorso")
	local z, top = torso.Z/2, torso.Y/2
	local accent = if fox then vermilion else indigo
	add("UpperTorso","Collar",v(.24,1.59,1.27),accent,cf(0,top-.025,0)*upright,cylinder)
	add("UpperTorso","Backplate",v(1.858,1.203,.125),shadow,cf(0,-.093,z+.043))
	add("UpperTorso","PlateTrim",v(1.986,1.25,.11),ink,cf(0,-.105,-z-.027))
	add("UpperTorso","Chestplate",v(1.899,.63,.132),steel,cf(0,.174,-z-.061))
	add("UpperTorso","UpperLame",v(1.87,.242,.106),shadow,cf(0,-.292,-z-.064))
	add("UpperTorso","LowerLame",v(1.878,.237,.094),steel,cf(0,-.568,-z-.054))
	for _,side in {"Right","Left"} do
		local s = if side=="Right" then 1 else -1
		local strap = cf(.696*s,top-.164,-.033)*rot(0,0,-.126*s)
		add("UpperTorso","ShoulderStrap",v(.265,.48,torso.Z+.252),shadow,strap)
		add("UpperTorso","ShoulderClasp",v(.305,.174,.067),silver,strap*cf(0,-.042,-z-.108))
		add("UpperTorso","Stud",v(.071,.071,.04),ink,strap*cf(0,-.042,-z-.143),ball)

		local arm, forearm, leg, foot = side.."UpperArm",side.."LowerArm",side.."LowerLeg",side.."Foot"
		local a, f, l, b = size(arm), size(forearm), size(leg), size(foot)
		add(arm,"Sleeve",v(a.X+.025,.217,a.Z+.026),glove,cf(0,a.Y/2-.081,0))
		local brand = cf(.135*s,-.021,-a.Z/2)
		add(arm,"Flame",v(.038,.346,.346),vermilion,brand*forward,cylinder)
		add(arm,"Ember",v(.036,.207,.207),skin,brand*cf(-.027*s,.018,-.012)*forward,cylinder)
		add(arm,"FlameTongue",v(.28,.069,.039),vermilion,brand*cf(.112*s,.106,-.003)*rot(0,0,.99*s),ball)
		add(forearm,"Bracer",v(f.X+.032,f.Y*.73,f.Z+.053),steel,cf(0,.025,0))
		add(forearm,"Cuff",v(f.X+.046,.125,f.Z+.07),shadow,cf(0,-f.Y*.31,0))
		local hand = size(side.."Hand")
		add(side.."Hand","Glove",v(hand.X+.012,hand.Y+.014,hand.Z+.016),glove,cf())
		add(side.."Hand","GlovePlate",v(.064,.196,.461),silver,cf(s*size(side.."Hand").X/2,0,0))
		add(leg,"LegWrap",v(l.X+.02,l.Y*.464,l.Z+.024),rim,cf(0,-l.Y*.22,0))
		add(leg,"WrapFold",v(l.X+.03,.109,l.Z+.035),silver,cf(0,-l.Y*.164,0))
		add(foot,"Sandal",v(b.X+.016,.084,b.Z+.047),ink,cf(0,-b.Y/2+.042,-.018))
		add(foot,"Toes",v(.708,.136,.145),skin,cf(0,-.004,-b.Z/2+.013))
	end
	local belt = size("LowerTorso")
	add("LowerTorso","Sash",v(belt.X+.04,belt.Y*.808,belt.Z+.054),glove,cf(0,0,0))
	add("LowerTorso","BeltPlate",v(.463,.207,.069),shadow,cf(0,0,-belt.Z/2-.044))
	add("LowerTorso","Clasp",v(.14,.14,.049),brass,cf(0,0,-belt.Z/2-.08)*rot(0,0,math.pi/4))
	local thigh = size("RightUpperLeg")
	for _,y in {-.236,.046} do
		add("RightUpperLeg","ThighStrap",v(thigh.X+.015,.116,thigh.Z+.027),rim,cf(0,y,0))
	end
	add("RightUpperLeg","KunaiPouch",v(.165,.543,.515),ink,cf(thigh.X/2+.068,-.106,.035))
end

-- Both grips point down local -Z. All blade segments follow the attack wrist.
local grip = cf(.07,-.05,0)*rot(0,-.23,0)*rot(-.26,0,0)
local function sword(add: Add)
	local sheath = cf(0,.025,.695)*rot(0,0,-.82)
	add("UpperTorso","Scabbard",v(.199,2.831,.197),ink,sheath)
	for _,s in {-1,1} do
		add("UpperTorso","ScabbardCap",v(.224,.117,.224),brass,sheath*cf(0,s*1.373,0))
	end
	add("RightHand","Hilt",v(1.323,.167,.167),ink,grip*forward,cylinder)
	add("RightHand","Pommel",v(.103,.193,.193),brass,grip*cf(0,0,.653)*forward,cylinder)
	add("RightHand","Guard",v(.092,.544,.426),ink,grip*cf(0,0,-.623)*forward,cylinder)
	add("RightHand","Habaki",v(.113,.209,.172),brass,grip*cf(0,0,-.745))
	add("RightHand","Blade",v(.083,.149,2.24),shadow,grip*cf(0,0,-1.94))
	add("RightHand","Edge",v(.086,.07,2.246),silver,grip*cf(0,-.103,-1.94))
	add("RightHand","Kissaki",v(.084,.211,.474),silver,grip*cf(0,-.028,-3.285)*rot(0,0,math.pi),wedge)
end

local function kunai(add: Add)
	add("LowerTorso","Scroll",v(1.818,.50,.50),porcelain,cf(0,.038,.773),cylinder)
	for _,s in {-1,1} do
		add("LowerTorso","ScrollSeal",v(.135,.526,.526),vermilion,cf(.484*s,.038,.773),cylinder)
		add("LowerTorso","ScrollCap",v(.157,.544,.544),ink,cf(.887*s,.038,.773),cylinder)
	end
	add("RightHand","KunaiGrip",v(1.128,.143,.143),rim,grip*forward,cylinder)
	add("RightHand","KunaiPommel",v(.103,.342,.342),ink,grip*cf(0,0,.689),cylinder)
	add("RightHand","PommelEye",v(.112,.189,.189),rim,grip*cf(0,0,.689),cylinder)
	add("RightHand","KunaiWrap",v(.144,.191,.191),vermilion,grip*cf(0,0,-.532)*forward,cylinder)
	for _,s in {-1,1} do
		local frame = grip*rot(0,0,if s==1 then 0 else math.pi)
		local tone = if s==1 then shadow else silver
		add("RightHand","KunaiHeel",v(.098,.199,.19),tone,frame*cf(0,.097,-.676)*rot(0,math.pi,0),wedge)
		add("RightHand","KunaiPoint",v(.098,.199,.801),tone,frame*cf(0,.097,-1.164),wedge)
	end
end

return function(rig: Model, ranged: boolean, add: Add)
	uniform(rig,add,ranged)
	hair(add,ranged)
	mask(add,ranged)
	if ranged then kunai(add) else sword(add) end
end
