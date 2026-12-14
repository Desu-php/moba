--!strict
-- R15 adaptation of Udre (IET25). All cosmetics follow the standard body parts.
local Appearance={}
local version="Itachi-R15-v1"
local skin=Color3.fromHex("F1CFB4")
local ink=Color3.fromHex("151520")
local suit=Color3.fromHex("20202B")
local ivory=Color3.fromHex("20202B")
local trim=Color3.fromHex("C62636")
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
 local pearl=Color3.fromHex("342D3D")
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
  table.insert(irises,piece(head,"Sharingan",v(.147,.121,.033),pearl,cf(x,.004,-.671),ball))
  piece(head,"Brow",v(.35,.044,.042),ink,cf(x,.129,-.638)*rot(0,0,side*.221))
  piece(head,"Crease",v(.027,.225,.03),Color3.fromHex("985D57"),cf(.181*side,-.127,-.644)*rot(0,0,.49*side))
  piece(head,"Fringe",v(.115,.78,.15),ink,cf(.43*side,.274,-.687)*rot(0,0,.27*side),ball)
  piece(head,"Pupil",v(.055,.08,.025),ink,cf(x,.004,-.693),ball)
  piece(torso,"Collar",v(.83,.64,.23),suit,cf(.53*side,.69,-.45)*rot(0,0,.35*side))
  piece(torso,"Lining",v(.073,.72,.05),trim,cf(.205*side,.72,-.573)*rot(0,0,-.39*side))
 end
 piece(head,"Scratch",v(.81,.027,.025),ink,cf(0,.355,-.767)*rot(0,0,.05))
 piece(head,"Tail",v(.49,1.5,.49),ink,cf(0,-.67,.87)*rot(-.16,0,0),ball)
 piece(head,"Tie",v(.49,.095,.44),trim,cf(0,-.42,.85))
 piece(torso,"Seam",v(.046,1.21,.04),trim,cf(.055,-.125,-torso.Size.Z*.5-.02))
 local function cloud(body:BasePart,x:number,y:number,side:number,scale:number)
  for i,p in {{-.24,0,.38},{0,.105,.52},{.25,.015,.38},{.46,-.04,.17}} do
   for j,color in {Color3.fromHex("E9D9CF"),trim} do
    local d=(p[3]-(j-1)*.072)*scale
    piece(body,"Cloud"..i,v(d,d*.79,.041),color,cf(x+p[1]*scale,y+p[2]*scale,side*(body.Size.Z*.5+.019*j)),ball)
   end
  end
 end
 cloud(torso,.38,-.15,-1,.94)
 cloud(torso,-.15,-.11,1,1.32)
 for _,side in {"Left","Right"} do
  local leg=model:FindFirstChild(side.."UpperLeg")
  if leg and leg:IsA("BasePart") then
   piece(leg,"Cloak",v(leg.Size.X+.03,leg.Size.Y+.27,leg.Size.Z+.16),suit,cf(0,-.04,0))
   piece(leg,"Hem",v(leg.Size.X+.04,.055,leg.Size.Z+.17),trim,cf(0,-leg.Size.Y*.5-.15,0))
  end
  local arm=model:FindFirstChild(side.."LowerArm")
  if arm and arm:IsA("BasePart") then
   piece(arm,"Cuff",v(arm.Size.X+.03,.075,arm.Size.Z+.04),trim,cf(0,-arm.Size.Y*.44,0))
  end
 end
 local function eyes()
  for _,iris in irises do
   local on=model:GetAttribute("ItachiEye")==true
   iris.Color=if on then Color3.fromHex("FF172B") else pearl
   iris.Material=if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
  end
 end
 eyes()
 local conn=model:GetAttributeChangedSignal("ItachiEye"):Connect(eyes)
 folder.Destroying:Once(function() conn:Disconnect() end)
 folder:SetAttribute("AppearanceForm","Itachi");folder:SetAttribute("AppearanceVersion",version)
	folder:SetAttribute("AppearanceParts",#folder:GetChildren())
	folder:SetAttribute("AppearanceDescendants",#folder:GetDescendants())
	if old then old:Destroy() end
	folder.Parent=model
	model:SetAttribute("HeroVisualForm" ,"Itachi");model:SetAttribute("HeroAppearanceVersion",version)
end
return Appearance
