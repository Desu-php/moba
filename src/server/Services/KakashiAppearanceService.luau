--!strict
local Shared=game.ReplicatedStorage.Shared
local Factory=require(Shared.CreatorVisualFactory)
local Cosmetics=require(Shared.Config.CreatorVisualData)
local Appearance={}
local version="Kakashi-R15-v1"
local skin=Color3.fromRGB(236,200,172)
local ink=Color3.fromRGB(32,36,45)
local navy=Color3.fromRGB(43,54,77)
local wrap=Color3.fromRGB(185,191,194)
local olive=Color3.fromRGB(91,112,89)
local trim=Color3.fromRGB(61,78,67)
local steel=Color3.fromRGB(156,170,182)
local silver=Color3.fromRGB(195,202,211)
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
		p.Shape=shape or Enum.PartType.Block;mount(p,body,offset);return p
	end
	for _,item in model:GetChildren() do
		if item:IsA("Accessory") or item:IsA("Clothing") or item:IsA("ShirtGraphic") then item:Destroy()
		elseif item:IsA("BasePart") then
			item.Transparency=if item==head or item.Name=="HumanoidRootPart" then 1 else 0
			item.Color=if item==torso then olive elseif item.Name:find("Hand") or item.Name:find("Foot") then ink else navy
		end
	end
	for _,item in head:GetChildren() do if item:IsA("Decal") then item:Destroy() end end
	local function classicHead(name:string,color:Color3,size:Vector3,offset:CFrame,scale:Vector3)
		local p=piece(head,name,size,color,offset)
		local mesh=Instance.new("SpecialMesh");mesh.MeshType=Enum.MeshType.Head;mesh.Scale=scale;mesh.Parent=p
	end
	classicHead("Face",skin,Vector3.new(2,1,1),CFrame.identity,Vector3.one*1.25)
	classicHead("ClothMask",navy,Vector3.new(2,.60,1.03),CFrame.new(0,-.255,-.018),Vector3.new(1.25,1.25,1.25))
	local left:Part?=nil
	local markings:{Part}={}
	for _,side in {-1,1} do
		local x=.25*side
		piece(head,"EyeWhite",Vector3.new(.30,.125,.035),Color3.fromRGB(239,235,227),CFrame.new(x,.085,-.633)*CFrame.Angles(0,0,.08*side))
		local iris=piece(head,if side==-1 then "LeftSharingan" else "RightIris",Vector3.new(.118,.117,.045),ink,CFrame.new(x,.085,-.655),Enum.PartType.Ball)
		piece(head,"Pupil",Vector3.new(.045,.054,.025),ink,CFrame.new(x,.085,-.676),Enum.PartType.Ball)
		piece(head,"Brow",Vector3.new(.31,.035,.03),Color3.fromRGB(110,118,128),CFrame.new(x,.19,-.632)*CFrame.Angles(0,0,.13*side))
		if side==-1 then
			left=iris
			piece(head,"EyeScar",Vector3.new(.025,.11,.027),Color3.fromRGB(155,101,95),CFrame.new(x,.193,-.649)*CFrame.Angles(0,0,-.12))
			for i=1,3 do
				local angle=i*math.pi*2/3
				table.insert(markings,piece(head,"Tomoe",Vector3.new(.017,.024,.013),ink,CFrame.new(x+.037*math.cos(angle),.085+.037*math.sin(angle),-.676)*CFrame.Angles(0,0,angle+.7),Enum.PartType.Ball))
			end
		end
	end
	local band=piece(head,"ForeheadProtector",Vector3.new(1.56,.30,1.30),navy,CFrame.identity)
	local plate=piece(band,"LeafPlate",Vector3.new(.78,.23,.045),steel,CFrame.new(0,0,-.664))
	for _,side in {-1,1} do
		piece(plate,"Rivet",Vector3.new(.043,.043,.023),ink,CFrame.new(side*.322,0,-.026),Enum.PartType.Ball)
	end
	local emblem=Vector3.new(.18,.12,.022)
	piece(plate,"LeafCrest",emblem,ink,CFrame.new(0,0,-.027),Enum.PartType.Ball)
	piece(plate,"LeafSpiral",emblem*.58,steel,CFrame.new(.009,.003,-.041),Enum.PartType.Ball)
	piece(plate,"LeafStem",Vector3.new(.12,.027,.025),ink,CFrame.new(.097,.045,-.032)*CFrame.Angles(0,0,.6))
	piece(head,"HairBase",Vector3.new(1.52,.61,1.19),silver,CFrame.new(0,.48,.03),Enum.PartType.Ball)
	-- The long crown and temple locks give the silver hair its sideways silhouette.
	for _,lock in {
		{-.54,.60,.03,.39,.66,.50,.78},
		{-.34,.73,.10,.43,.74,.49,.66},
		{-.07,.77,.12,.39,.76,.48,.51},
		{.23,.71,.16,.35,.62,.42,.39},
		{.51,.57,.19,.31,.48,.37,.21},
	} do
		local tuft=Instance.new("WedgePart")
		tuft.Name="SilverHairLock";tuft.Size=Vector3.new(lock[4],lock[5],lock[6])
		tuft.Material=Enum.Material.SmoothPlastic;tuft.Color=silver
		mount(tuft,head,CFrame.new(lock[1],lock[2],lock[3])*CFrame.Angles(-.16,0,lock[7])*CFrame.Angles(0,-math.pi/2,0))
	end
	for _,spec in Cosmetics.appearance do
		if spec.name=="NarutoHair" then
			local hair,mesh=Factory.Part(spec)
			hair.Name="SweptSilverHair";mesh.TextureId="";mesh.Scale*=Vector3.new(1.04,1.20,1.02);hair.Color=silver
			mount(hair,head,CFrame.new(-.10,.53,.12)*CFrame.Angles(-.08,.18,.24))
			break
		end
	end
	local z=torso.Size.Z/2
	piece(torso,"FlakCollar",Vector3.new(torso.Size.X*.84,.24,torso.Size.Z+.06),trim,CFrame.new(0,torso.Size.Y*.44,0))
	piece(torso,"VestZip",Vector3.new(.045,torso.Size.Y*.78,.045),trim,CFrame.new(0,-.04,-z))
	for _,side in {-1,1} do
		local x=side*torso.Size.X*.27
		piece(torso,"ChestPocket",Vector3.new(.48,.52,.12),olive,CFrame.new(x,-.05,-z-.04))
		piece(torso,"PocketFlap",Vector3.new(.50,.13,.16),trim,CFrame.new(x,.14,-z-.06))
	end
	piece(torso,"FlakBackPatch",Vector3.new(.48,.48,.035),Color3.fromRGB(144,58,55),CFrame.new(0,.05,z),Enum.PartType.Ball)
	for _,side in {"Left","Right"} do
		local arm=model:FindFirstChild(side.."LowerArm")
		local leg=model:FindFirstChild(side.."LowerLeg")
		if arm and arm:IsA("BasePart") then
			piece(arm,"ForearmGuard",arm.Size*Vector3.new(1.04,.7,1.04),steel,CFrame.new(0,-arm.Size.Y*.08,0))
		end
		if leg and leg:IsA("BasePart") then
			for i=0,2 do piece(leg,"ShinWrap",leg.Size*Vector3.new(1.025,.16,1.025),wrap,CFrame.new(0,leg.Size.Y*(.19-i*.185),0)) end
		end
	end
	local belt=model:FindFirstChild("LowerTorso")
	if belt and belt:IsA("BasePart") then
		piece(belt,"UtilityBelt",belt.Size*Vector3.new(1.02,.38,1.04),trim,CFrame.identity)
		piece(belt,"ToolPouch",Vector3.new(.52,.39,.29),Color3.fromRGB(141,130,105),CFrame.new(.39,-.06,belt.Size.Z*.54))
	end
	local bandWeld=band:FindFirstChildOfClass("Weld") :: Weld
	local first=true
	local function updateEye()
		local active=model:GetAttribute("KakashiEyeActive")==true
		local target=if active then CFrame.new(0,.37,0)*CFrame.Angles(0,0,.035) else CFrame.new(0,.245,-.065)*CFrame.Angles(0,0,.34)
		if first then bandWeld.C0=target;first=false else game:GetService("TweenService"):Create(bandWeld,TweenInfo.new(.23,Enum.EasingStyle.Sine),{C0=target}):Play() end
		local advanced=active and model:GetAttribute("KakashiMangekyoActive")==true
		for _,mark in markings do mark.Size=if advanced then Vector3.new(.071,.020,.013) else Vector3.new(.017,.024,.013) end
		if left then left.Color=if active then Color3.fromRGB(if model:GetAttribute("KakashiMangekyoActive") then 225 else 172,29,44) else ink end
	end
	updateEye()
	local eye=model:GetAttributeChangedSignal("KakashiEyeActive"):Connect(updateEye)
	local mangekyo=model:GetAttributeChangedSignal("KakashiMangekyoActive"):Connect(updateEye)
	folder.Destroying:Once(function() eye:Disconnect();mangekyo:Disconnect() end)
	folder:SetAttribute("AppearanceForm","Kakashi");folder:SetAttribute("AppearanceVersion",version)
	folder:SetAttribute("AppearanceParts",#folder:GetChildren())
	folder:SetAttribute("AppearanceDescendants",#folder:GetDescendants())
	if old then old:Destroy() end
	folder.Parent=model
	model:SetAttribute("HeroVisualForm","Kakashi");model:SetAttribute("HeroAppearanceVersion",version)
end
return Appearance
