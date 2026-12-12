--!strict
-- R15 adaptation of Oshd (Neji-E12). All cosmetics follow the standard body parts.
local Appearance={}
local version="Neji-R15-v1"
local skin=Color3.fromHex("F0C39B")
local ink=Color3.fromHex("281F25")
local suit=Color3.fromHex("ECE4D6")
local ivory=Color3.fromHex("F5EEE1")
local trim=Color3.fromHex("C7BEAD")
local wrap=Color3.fromHex("E3DAC7")
local navy=Color3.fromHex("282E43")
function Appearance.Apply(model:Model)
	local head=model:FindFirstChild("Head")
	local torso=model:FindFirstChild("UpperTorso")
	if not head or not head:IsA("BasePart") or not torso or not torso:IsA("BasePart") then return end
	local old=model:FindFirstChild("HeroAppearance")
	if old and old:GetAttribute("AppearanceVersion")==version then return end
	local folder=Instance.new("Folder")
	folder.Name="HeroAppearance"
	local function mount(p:BasePart,body:BasePart,offset:CFrame):Weld
		p.Anchored=false;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.Massless=true
		p:SetAttribute("HeroCosmetic",true);p:SetAttribute("CosmeticBody",body.Name);p:SetAttribute("CosmeticOffset",offset)
		p.CFrame=body.CFrame*offset
		local weld=Instance.new("Weld");weld.Name="FormVisualWeld";weld.Part0=body;weld.Part1=p;weld.C0=offset;weld.Parent=p
		p.Parent=folder
		return weld
	end
	local function piece(body:BasePart,name:string,size:Vector3,color:Color3,offset:CFrame,shape:Enum.PartType?):Part
		local p=Instance.new("Part");p.Name=name;p.Size=size;p.Color=color;p.Material=Enum.Material.SmoothPlastic
		p.CastShadow=false;p.Shape=shape or Enum.PartType.Block;mount(p,body,offset);return p
	end
	for _,item in model:GetChildren() do
		if item:IsA("Accessory") or item:IsA("Clothing") or item:IsA("ShirtGraphic") then item:Destroy()
		elseif item:IsA("BasePart") then
			item.Transparency=if item==head or item.Name=="HumanoidRootPart" then 1 else 0
			item.Color=if item==torso then ivory elseif item.Name:find("Foot") then ink elseif item.Name:find("LowerLeg") then navy elseif item.Name:find("Hand") then skin elseif item.Name:find("LowerArm") then suit elseif item.Name:find("Leg") or item.Name=="LowerTorso" then navy else suit
		end
	end
	for _,item in head:GetChildren() do if item:IsA("Decal") then item:Destroy() end end
	local function classicHead(name:string,color:Color3,size:Vector3,offset:CFrame,scale:Vector3)
		local p=piece(head,name,size,color,offset)
		local mesh=Instance.new("SpecialMesh");mesh.MeshType=Enum.MeshType.Head;mesh.Scale=scale;mesh.Parent=p
	end
	classicHead("Face",skin,Vector3.new(2,1,1),CFrame.identity,Vector3.one*1.25)

 local cf,v,rot=CFrame.new,Vector3.new,CFrame.Angles
 local ball=Enum.PartType.Ball
 local steel=Color3.fromHex("9BA9B8")
 local pearl=Color3.fromHex("C7BFD9")
 classicHead("Hair",ink,v(2,.57,1.13),cf(0,.52,.085),v(1.43,1.28,1.35))
 piece(head,"Nape",v(1.52,1.48,.86),ink,cf(0,.06,.42),ball)
 piece(head,"Band",v(1.405,.3,1.36),navy,cf(0,.347,0))
 piece(head,"Protector",v(1.02,.255,.065),steel,cf(0,.35,-.69))
 piece(head,"Leaf",v(.145,.145,.025),ink,cf(0,.35,-.736),ball)
 piece(head,"Spiral",v(.077,.077,.025),steel,cf(0,.35,-.748),ball)
 piece(head,"Stem",v(.135,.026,.024),ink,cf(.09,.406,-.738)*rot(0,0,.55))
 piece(head,"Lip",v(.21,.023,.025),ink,cf(0,-.283,-.64))
 local irises={}
 for _,side in {-1,1} do
  local x=.26*side
  piece(head,"Temple",v(.19,1.29,.43),ink,cf(.643*side,-.053,-.35)*rot(0,0,side*.038),ball)
  piece(head,"Lock",v(.156,1.36,.15),ink,cf(.56*side,-.437,-.514)*rot(.082,0,side*.052),ball)
  piece(head,"Rivet",v(.055,.055,.026),ink,cf(.425*side,.35,-.726),ball)
  piece(head,"Lid",v(.365,.158,.038),ink,cf(x,.017,-.64)*rot(0,0,.15*side),ball)
  piece(head,"White",v(.321,.121,.036),Color3.new(1,1,1),cf(x,.002,-.654)*rot(0,0,.15*side),ball)
  table.insert(irises,piece(head,"Byakugan",v(.147,.121,.033),pearl,cf(x,.004,-.671),ball))
  piece(head,"Brow",v(.35,.044,.042),ink,cf(x,.129,-.638)*rot(0,0,side*.221))
  piece(torso,"HairPanel",v(.88,2.29,.45),ink,cf(.252*side,.261,.683)*rot(-.1,0,-side*.15),ball)
  piece(torso,"Collar",v(.92,.27,.18),trim,cf(.46*side,.53,-.49)*rot(0,0,.17*side))
  piece(torso,"Lapel",v(.065,1.53,.062),trim,cf(.246*side,.024,-torso.Size.Z*.5-.017)*rot(0,0,-side*.31))
  piece(torso,"SleeveSeam",v(.12,1.17,.13),trim,cf(.854*side,-.087,-.421))
 end
 local waist=model:FindFirstChild("LowerTorso")
 if waist and waist:IsA("BasePart") then
  piece(waist,"Sash",v(waist.Size.X+.1,.355,waist.Size.Z+.13),Color3.fromHex("686477"),CFrame.identity)
  piece(waist,"Knot",v(.35,.29,.16),navy,cf(.49,0,-waist.Size.Z*.5-.093)*rot(0,0,.22))
  piece(waist,"Pouch",v(.52,.47,.24),Color3.fromHex("90735E"),cf(-.77,0,.603))
  piece(waist,"Gather",v(.68,.56,.39),ink,cf(0,.4,.762),ball)
  piece(waist,"HairTie",v(.49,.12,.39),wrap,cf(0,.146,.83))
  piece(waist,"Tail",v(.55,1.45,.36),ink,cf(0,-.29,.812)*rot(-.19,0,.08),ball)
 end
 for _,side in {"Right","Left"} do
  local leg=model:FindFirstChild(side.."UpperLeg")
  if leg and leg:IsA("BasePart") then
   piece(leg,"Tunic",v(leg.Size.X+.03,leg.Size.Y*.72,leg.Size.Z+.14),suit,cf(0,leg.Size.Y*.14,0))
  end
  local arm=model:FindFirstChild(side.."LowerArm")
  if arm and arm:IsA("BasePart") then
   piece(arm,"Cuff",v(arm.Size.X+.045,.14,arm.Size.Z+.045),navy,cf(0,-arm.Size.Y*.4,0))
  end
 end
 local function eyes()
  for _,iris in irises do
   local on=model:GetAttribute("NejiEye")==true
   iris.Color=if on then Color3.fromHex("E1EBFF") else pearl
   iris.Material=if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
  end
 end
 eyes()
 local conn=model:GetAttributeChangedSignal("NejiEye"):Connect(eyes)
 folder.Destroying:Once(function() conn:Disconnect() end)
 folder:SetAttribute("AppearanceForm","Neji");folder:SetAttribute("AppearanceVersion",version)
	folder:SetAttribute("AppearanceParts",#folder:GetChildren())
	folder:SetAttribute("AppearanceDescendants",#folder:GetDescendants())
	if old then old:Destroy() end
	folder.Parent=model
	model:SetAttribute("HeroVisualForm" ,"Neji");model:SetAttribute("HeroAppearanceVersion",version)
end
return Appearance
