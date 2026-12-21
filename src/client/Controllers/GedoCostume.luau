--!strict
-- A pair carved from the same root. The club bearer has a low, wide crown
-- and a plated jaw. The chain keeper has a tall split crown and a long veil.
type Add = (body: string, name: string, size: Vector3, color: Color3, offset: CFrame,
	shape: Enum.PartType?, material: Enum.Material?) -> Part

local v, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local ink, iron, steel = rgb(23,19,29), rgb(45,41,53), rgb(80,72,78)
local char, bark, honey = rgb(82,45,34), rgb(150,85,46), rgb(205,137,71)
local cord, silk, brass = rgb(110,27,37), rgb(186,44,44), rgb(234,171,84)
local ivory, flame, spark = rgb(246,218,164), rgb(255,86,28), rgb(255,206,88)
local cylinder, ball, neon = Enum.PartType.Cylinder, Enum.PartType.Ball, Enum.Material.Neon
local up, front = rot(0,0,math.pi/2), rot(0,math.pi/2,0)
local grip = rot(0,-.13,0)

-- A corner wedge tapers in two directions. Compensate for its offset apex so
-- connected pieces of a branch meet even when they point in opposite directions.
local function tine(add: Add, body: string, root: Vector3, tip: Vector3, w: number, d: number, color: Color3)
	local delta = tip-root
	local h = math.sqrt(delta:Dot(delta) - (w*w+d*d)/4)
	local axis = CFrame.fromMatrix(root,delta:Cross(Vector3.zAxis).Unit,delta.Unit)
	local diagonal = v(w/2,h,-d/2).Unit
	local aim = CFrame.fromAxisAngle(diagonal:Cross(Vector3.yAxis).Unit, math.acos(diagonal.Y))
	add(body,"RootTip",v(w,h,d),color,axis*aim*cf(0,h/2,0),Enum.PartType.CornerWedge)
end

local function crown(add: Add, ranged: boolean)
	local head = "Head"
	add(head,"Crown",v(1.36,.72,1.32),char,cf(0,.34,.045),ball)
	add(head,"BrowBand",v(.27,1.33,1.33),if ranged then cord else iron,cf(0,.346,0)*up,cylinder)
	add(head,"CrownSeal",v(.236,.236,.06),brass,cf(0,.342,-.664)*rot(0,0,math.pi/4))
	add(head,"CrownEmber",v(.115,.115,.035),flame,cf(0,.342,-.703)*rot(0,0,math.pi/4),nil,neon)
	for _,s in {-1,1} do
		local eye = rot(0,-s*.425,0)*cf(0,.044,-.619)*rot(0,0,s*.22)
		add(head,"EyeSocket",v(.485,.256,.113),ink,eye,ball)
		add(head,"CoalEye",v(.305,.117,.05),spark,eye*cf(0,0,-.05),ball,neon)
		add(head,"CarvedBrow",v(.507,.123,.16),honey,eye*cf(0,.125,-.009))
		add(head,"Cheek",v(.175,.407,.264),char,rot(0,-s*.86,0)*cf(0,-.20,-.556)*rot(0,0,-s*.28))
		add(head,"TemplePin",v(.225,.353,.353),ink,cf(s*.59,.09,0),cylinder)
		add(head,"PinCap",v(.049,.192,.192),brass,cf(s*.71,.09,0),cylinder)
		if ranged then
			add(head,"Fork",v(.224,.68,.275),bark,cf(s*.423,.606,.041)*rot(.29,0,-s*.28))
			tine(add,head,v(s*.493,.811,.104),v(s*.32,1.579,.417),.233,.286,honey)
			tine(add,head,v(s*.478,.739,.083),v(s*.805,1.106,.245),.176,.196,brass)
			tine(add,head,v(s*.44,.296,.18),v(s*.89,.498,.825),.315,.34,char)
		else
			local root = cf(s*.702,.381,-.044)*rot(.06,0,-s*1.15)
			add(head,"Horn",v(.331,.685,.367),bark,root)
			add(head,"HornBand",v(.348,.113,.386),brass,root*cf(0,.092,0))
			tine(add,head,v(s*.913,.463,-.046),v(s*1.154,1.011,-.411),.321,.376,honey)
			tine(add,head,v(s*.226,.415,.056),v(s*.436,.852,.403),.405,.455,bark)
		end
	end
	if ranged then
		add(head,"Veil",v(.52,1.312,1.317),ink,cf(0,-.328,0)*up,cylinder)
		add(head,"VeilHem",v(.09,1.33,1.333),silk,cf(0,-.131,0)*up,cylinder)
		tine(add,head,v(0,-.146,-.625),v(0,-.609,-.747),.31,.137,brass)
	else
		add(head,"Mouth",v(.814,.31,.196),ink,cf(0,-.279,-.565))
		add(head,"IronJaw",v(.856,.161,.258),iron,cf(0,-.47,-.531))
		for i = -1,1 do
			add(head,"Incisor",v(.106,.136,.052),ivory,cf(.135*i,-.204,-.675))
		end
		for _,s in {-1,1} do
			tine(add,head,v(.321*s,-.437,-.639),v(.39*s,-.074,-.769),.156,.173,ivory)
		end
	end
end

local function armor(add: Add, ranged: boolean)
	local chest = "UpperTorso"
	add(chest,"Collar",v(.298,1.627,1.41),if ranged then silk else cord,cf(0,.72,0)*up,cylinder)
	add(chest,"BackPlate",v(1.896,1.337,.175),iron,cf(0,.006,.534))
	add("LowerTorso","Sash",v(2.057,.342,1.099),cord,cf(0,.017,0))
	add("LowerTorso","Buckle",v(.396,.26,.108),brass,cf(0,.018,-.557))
	for _,side in {"Left","Right"} do
		local s = if side=="Left" then -1 else 1
		local shoulder, wrist = side.."UpperArm", side.."LowerArm"
		local thigh, shin = side.."UpperLeg", side.."LowerLeg"
		add(wrist,"Manacle",v(1.069,.332,1.064),ink,cf(0,-.176,0))
		add(wrist,"ManacleLip",v(1.082,.07,1.079),brass,cf(0,-.061,0))
		add(thigh,"Skirt",v(.858,.72,.165),if ranged then cord else iron,cf(.049*s,.142,-.532)*rot(.109,0,0))
		add(thigh,"SkirtEdge",v(.858,.079,.182),if ranged then silk else bark,cf(.049*s,-.149,-.568)*rot(.109,0,0))
		add(shin,"Greave",v(.693,.737,.155),iron,cf(0,-.081,-.499))
		add(shin,"BootStrap",v(1.033,.117,1.114),char,cf(0,-.292,-.03))
		if ranged then
			add(shoulder,"ArmBand",v(1.035,.238,1.057),cord,cf(0,.123,0))
			add(shoulder,"ShoulderClasp",v(.124,.435,.436),brass,cf(s*.514,.11,0),cylinder)
			add(chest,"CrossWrap",v(.308,1.411,.115),char,cf(.413*s,.103,-.54)*rot(0,0,-s*.747))
			add(chest,"VeilTail",v(.37,2.081,.139),if s<0 then silk else cord,cf(s*.421,-.129,.787)*rot(-.179,0,s*.26))
			tine(add,chest,v(.305*s,.121,.687),v(s*1.173,1.265,1.057),.327,.321,honey)
		else
			add(shoulder,"Pauldron",v(1.175,.524,1.216),iron,cf(s*.081,.301,0))
			add(shoulder,"PauldronLip",v(1.19,.116,1.236),bark,cf(s*.082,.526,0))
			add(shoulder,"ShoulderLame",v(1.065,.301,1.108),ink,cf(s*.053,-.117,0))
			add(shoulder,"Rivet",v(.161,.161,.078),brass,cf(s*.274,.263,-.607),ball)
			tine(add,shoulder,v(s*.192,.505,.01),v(s*.771,1.112,.261),.486,.555,honey)
			tine(add,shoulder,v(s*.445,.325,.155),v(s*.891,.691,.484),.41,.45,bark)
			tine(add,chest,v(s*.505,-.39,.642),v(s*.806,1.336,1.091),.527,.479,bark)
		end
	end
	if not ranged then
		add(chest,"Cuirass",v(1.873,.465,.158),iron,cf(0,.342,-.539))
		add(chest,"BreastLame",v(1.956,.389,.192),steel,cf(0,-.106,-.56))
		add(chest,"BellyLame",v(1.911,.35,.208),iron,cf(0,-.519,-.577))
	end
	local seal = cf(0,.07,if ranged then -.619 else -.68)*rot(0,0,math.pi/4)
	add(chest,"HeartSocket",v(.621,.621,.135),ink,seal)
	add(chest,"HeartFrame",v(.486,.486,.086),brass,seal*cf(0,0,-.069))
	add(chest,"Heart",v(.344,.344,.048),cord,seal*cf(0,0,-.118))
	add(chest,"HeartEmber",v(.164,.164,.036),flame,seal*cf(0,0,-.148),nil,neon)
end

local function club(add: Add)
	local hand = "RightHand"
	add(hand,"BlackRod",v(2.801,.178,.178),ink,grip*cf(0,0,-.64)*front,cylinder)
	add(hand,"Pommel",v(.167,.302,.302),brass,grip*cf(0,0,.727)*front,cylinder)
	add(hand,"GripWrap",v(.292,.196,.196),silk,grip*cf(0,0,-.626)*front,cylinder)
	local head = grip*cf(0,0,-1.585)
	add(hand,"Club",v(.52,.52,1.193),ink,head)
	add(hand,"ClubSpine",v(.528,.528,1.176),iron,head*rot(0,0,math.pi/4))
	for _,s in {-1,1} do
		add(hand,"Ferrule",v(.099,.715,.715),brass,head*cf(0,0,s*.487)*front,cylinder)
		for i=0,3 do
			local pin = head*rot(0,0,i*math.pi/2)*cf(.303,0,s*.199)
			add(hand,"Spike",v(.191,.152,.152),steel,pin*rot(math.pi/4,0,0))
		end
	end
	add(hand,"ClubSeal",v(.049,.224,.224),flame,head*cf(0,0,-.595)*front,cylinder,neon)
end

local function chain(add: Add)
	local hand = "RightHand"
	add(hand,"Anchor",v(.179,.457,.457),brass,grip*cf(0,0,-.513)*front,cylinder)
	-- Interlocking open links, welded to the same moving hand. No physical chain.
	for i=0,2 do
		local link = grip*cf(0,0,-.714-i*.361)*rot(0,0,.49+i*math.pi/2)
		local color = if i==1 then brass else honey
		for _,s in {-1,1} do
			add(hand,"LinkSide",v(.079,.077,.527),color,link*cf(.159*s,0,0))
			add(hand,"LinkEnd",v(.286,.076,.078),color,link*cf(0,0,.224*s))
		end
	end
	add(hand,"ChainWeight",v(.318,.317,.308),ink,grip*cf(0,0,-1.782)*rot(0,0,.745))
	add(hand,"WeightCore",v(.366,.113,.109),spark,grip*cf(0,0,-1.782)*rot(0,0,.745),cylinder,neon)
end

return function(rig: Model, ranged: boolean, add: Add)
	for _,part in rig:GetChildren() do
		if not part:IsA("BasePart") or part.Name=="HumanoidRootPart" then continue end
		local wood = part.Name=="Head" or part.Name:find("Arm") or part.Name:find("Hand")
		part.Color = if wood then bark elseif part.Name=="UpperTorso" then iron else ink
		part.Material = Enum.Material.SmoothPlastic
	end
	crown(add,ranged)
	armor(add,ranged)
	if ranged then chain(add) else club(add) end
end
