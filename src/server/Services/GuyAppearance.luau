--!strict
-- R15 adaptation of U005 (ak3). All cosmetics follow the standard body parts.
local Appearance={}
local version="Guy-R15-v1"
local skin=Color3.fromHex("EBB48B")
local ink=Color3.fromHex("151822")
local suit=Color3.fromHex("1A654F")
local olive=Color3.fromHex("718364")
local trim=Color3.fromHex("425744")
local wrap=Color3.fromHex("E3DAC7")
local orange=Color3.fromHex("DE6528")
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
			item.Color=if item==torso then olive elseif item.Name:find("Foot") then ink elseif item.Name:find("LowerLeg") then orange elseif item.Name:find("Hand") then skin elseif item.Name:find("LowerArm") then wrap else suit
		end
	end
	for _,item in head:GetChildren() do if item:IsA("Decal") then item:Destroy() end end
	local function classicHead(name:string,color:Color3,size:Vector3,offset:CFrame,scale:Vector3)
		local p=piece(head,name,size,color,offset)
		local mesh=Instance.new("SpecialMesh");mesh.MeshType=Enum.MeshType.Head;mesh.Scale=scale;mesh.Parent=p
	end
	classicHead("Face",skin,Vector3.new(2,1,1),CFrame.identity,Vector3.one*1.25)
	classicHead("BowlCut",ink,Vector3.new(2,.68,1.16),CFrame.new(0,.48,.05),Vector3.new(1.44,1.3,1.34))
	piece(head,"Nape",Vector3.new(1.43,1.22,.78),ink,CFrame.new(0,.06,.38),Enum.PartType.Ball)
	for i=-4,4 do
		piece(head,"Fringe",Vector3.new(.16,.3,.18),ink,CFrame.new(i*.144,.42,-.638+.012*i*i)*CFrame.Angles(0,-.12*i,.025*i))
	end
	for _,side in {-1,1} do
		local x=side*.26
		piece(head,"Temple",Vector3.new(.19,.62,.66),ink,CFrame.new(side*.632,.131,-.12),Enum.PartType.Ball)
		piece(head,"EyeWhite",Vector3.new(.325,.176,.032),Color3.new(1,1,1),CFrame.new(x,.005,-.634),Enum.PartType.Ball)
		piece(head,"Iris",Vector3.new(.105,.15,.033),ink,CFrame.new(x,.01,-.653),Enum.PartType.Ball)
		piece(head,"Brow",Vector3.new(.427,.106,.055),ink,CFrame.new(x,.157,-.648)*CFrame.Angles(0,0,side*.235))
		piece(head,"Grin",Vector3.new(.198,.064,.023),wrap,CFrame.new(side*.095,-.292,-.633)*CFrame.Angles(0,0,.22*side))
	end
	local z=torso.Size.Z/2
	piece(torso,"FlakCollar",Vector3.new(torso.Size.X*.84,.24,torso.Size.Z+.06),trim,CFrame.new(0,torso.Size.Y*.44,0))
	piece(torso,"VestZip",Vector3.new(.045,torso.Size.Y*.78,.045),trim,CFrame.new(0,-.04,-z))
	for _,side in {-1,1} do
		local x=side*torso.Size.X*.27
		piece(torso,"ChestPocket",Vector3.new(.48,.52,.12),olive,CFrame.new(x,-.05,-z-.04))
		piece(torso,"PocketFlap",Vector3.new(.50,.13,.16),trim,CFrame.new(x,.14,-z-.06))
	end
	local waist=model:FindFirstChild("LowerTorso")
	if waist and waist:IsA("BasePart") then
		piece(waist,"RedBelt",Vector3.new(waist.Size.X+.06,.28,waist.Size.Z+.07),Color3.fromHex("A33028"),CFrame.identity)
		piece(waist,"Plate",Vector3.new(.62,.225,.06),Color3.fromHex("BBC0C4"),CFrame.new(0,0,-waist.Size.Z*.5-.05))
		piece(waist,"Leaf",Vector3.new(.17,.14,.02),trim,CFrame.new(0,0,-waist.Size.Z*.5-.085),Enum.PartType.Ball)
	end
	for _,side in {"Right","Left"} do
		local arm=model:FindFirstChild(side.."LowerArm")
		if arm and arm:IsA("BasePart") then
			for i=-2,2 do
				piece(arm,"Bandage",Vector3.new(arm.Size.X+.04,arm.Size.Y*.19,arm.Size.Z+.04),if i%2==0 then wrap else Color3.fromHex("CFC7B6"),CFrame.new(0,i*arm.Size.Y*.19,0))
			end
		end
		local leg=model:FindFirstChild(side.."LowerLeg")
		if leg and leg:IsA("BasePart") then
			for i=-1,1 do
				piece(leg,"Warmer",Vector3.new(leg.Size.X+.075,.18,leg.Size.Z+.075),if i==0 then orange else Color3.fromHex("E98033"),CFrame.new(0,i*.3,0))
			end
		end
	end
	local hand=model:FindFirstChild("RightHand")
	if hand and hand:IsA("BasePart") then
		local sticks={
			piece(hand,"Handle",Vector3.new(.117,1.23,.117),Color3.fromHex("403349"),CFrame.new(0,.19,-.43)*CFrame.Angles(-.62,0,0)),
			piece(hand,"Link",Vector3.new(.06,.37,.06),wrap,CFrame.new(.08,.62,-.91)*CFrame.Angles(.78,0,.3)),
			piece(hand,"Swing",Vector3.new(.117,1.25,.117),Color3.fromHex("403349"),CFrame.new(.24,-.07,-1.14)*CFrame.Angles(.28,0,.18)),
		}
		local function show()
			for _,p in sticks do p.Transparency=if model:GetAttribute("GuyNunchakuBonus") then 0 else 1 end
		end
		show()
		local conn=model:GetAttributeChangedSignal("GuyNunchakuBonus"):Connect(show)
		folder.Destroying:Once(function() conn:Disconnect() end)
	end
	local steam=Instance.new("ParticleEmitter")
	steam.Name="GateSteam";steam.Texture="rbxasset://textures/particles/smoke_main.dds"
	steam.Lifetime=NumberRange.new(.34,.66);steam.Speed=NumberRange.new(7,11);steam.Rate=29
	steam.SpreadAngle=Vector2.new(24,24);steam.LightEmission=.72
	steam.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.32,.53),NumberSequenceKeypoint.new(1,1)})
	steam.Size=NumberSequence.new(3.6,1.1)
	local function aura()
		local gate=(model:GetAttribute("GuyGate") or 0) :: number
		steam.Enabled=gate>=3
		steam.Color=ColorSequence.new(Color3.fromHex(if gate==8 then "FF2923" elseif gate==7 then "58CEFF" else "50FF9E"))
	end
	aura();steam.Parent=torso
	local conn=model:GetAttributeChangedSignal("GuyGate"):Connect(aura)
	folder.Destroying:Once(function() conn:Disconnect();steam:Destroy() end)
	folder:SetAttribute("AppearanceForm","Guy");folder:SetAttribute("AppearanceVersion",version)
	folder:SetAttribute("AppearanceParts",#folder:GetChildren())
	folder:SetAttribute("AppearanceDescendants",#folder:GetDescendants())
	if old then old:Destroy() end
	folder.Parent=model
	model:SetAttribute("HeroVisualForm","Guy");model:SetAttribute("HeroAppearanceVersion",version)
end
return Appearance
