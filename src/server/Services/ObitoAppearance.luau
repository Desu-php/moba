--!strict
local Appearance = {}
local version = "Obito-War-R15-1"
local cloth = Color3.fromRGB(54,58,74)
local trim = Color3.fromRGB(73,74,89)
local ink = Color3.fromRGB(40,38,48)
local ivory = Color3.fromRGB(226,223,212)
local wraps = Color3.fromRGB(181,177,183)

function Appearance.Apply(model: Model)
	local head = model:FindFirstChild("Head")
	local torso = model:FindFirstChild("UpperTorso")
	local waist = model:FindFirstChild("LowerTorso")
	if not head or not head:IsA("BasePart") or not torso or not torso:IsA("BasePart") or not waist or not waist:IsA("BasePart") then return end
	local old = model:FindFirstChild("HeroAppearance")
	if old and old:GetAttribute("AppearanceVersion")==version then return end
	local costume = Instance.new("Folder")
	costume.Name = "HeroAppearance"
	local function piece(body: BasePart, name: string, size: Vector3, color: Color3, offset: CFrame, shape: Enum.PartType?)
		local part = Instance.new("Part")
		part.Name, part.Size, part.Color = name, size, color
		part.Shape = shape or Enum.PartType.Block
		part.Material = Enum.Material.SmoothPlastic
		part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
		part:SetAttribute("HeroCosmetic",true)
		part:SetAttribute("CosmeticBody",body.Name)
		part:SetAttribute("CosmeticOffset",offset)
		part:SetAttribute("AppearanceTransparency",0)
		part.CFrame = body.CFrame*offset
		local weld = Instance.new("Weld")
		weld.Name = "FormVisualWeld"
		weld.Part0, weld.Part1, weld.C0, weld.Parent = body, part, offset, part
		part.Parent = costume
	end
	for _,item in model:GetChildren() do
		if item:IsA("Accessory") or item:IsA("Clothing") or item:IsA("ShirtGraphic") then item:Destroy()
		elseif item:IsA("BasePart") then
			item.Transparency = if item==head or item.Name=="HumanoidRootPart" then 1 else 0
			item.Color = if item.Name:find("LowerLeg") then wraps elseif item.Name:find("Foot") or item.Name:find("Hand") then ink else cloth
		end
	end
	for _,item in head:GetChildren() do if item:IsA("Decal") or item:IsA("SurfaceAppearance") then item:Destroy() end end
	piece(torso,"HighCollar",Vector3.new(1.52,.43,1.05),trim,CFrame.new(0,torso.Size.Y/2-.02,.04))
	piece(waist,"WarSash",waist.Size*Vector3.new(1.06,0,1.12)+Vector3.yAxis*.29,wraps,CFrame.new(0,.13,0))
	piece(waist,"SashFold",Vector3.new(.31,.32,.15),trim,CFrame.new(.26,.09,-waist.Size.Z*.57)*CFrame.Angles(0,0,-.16))
	for _,side in {"Left","Right"} do
		local leg=model:FindFirstChild(side.."UpperLeg")
		if leg and leg:IsA("BasePart") then piece(leg,"SplitCoat",leg.Size*Vector3.new(1.10,1.08,1.12),cloth,CFrame.new(0,.04,.03)) end
	end
	local width,height,depth=.69,.70,.58
	piece(head,"WhiteWarMask",Vector3.new(width,height,depth)*2,ivory,CFrame.new(0,0,-.04),Enum.PartType.Ball)
	local function face(x:number,y:number):Vector3
		return Vector3.new(x,y,-.05-depth*math.sqrt(math.max(.01,1-(x/width)^2-(y/height)^2)))
	end
	for _,radius in {.17,.34,.51} do
		for i=1,24 do
			local a,b=(i-1)*math.pi/12,i*math.pi/12
			local from=face(radius*math.cos(a),.13+radius*math.sin(a))
			local to=face(radius*math.cos(b),.13+radius*math.sin(b))
			piece(head,"MaskRing",Vector3.new(.025,.025,(to-from).Magnitude+.007),ink,CFrame.lookAt((from+to)/2,to))
		end
	end
	for _,x in {-.29,0,.29} do
		local site=face(x,if x==0 then .28 else -.10)
		piece(head,"MaskOpening",Vector3.new(.175,.16,.072),ink,CFrame.new(site),Enum.PartType.Ball)
		if x~=0 then
			local color=if x>0 then Color3.fromRGB(178,39,48) else Color3.fromRGB(156,133,184)
			piece(head,"Iris",Vector3.new(.119,.12,.043),color,CFrame.new(site-Vector3.zAxis*.031),Enum.PartType.Ball)
			piece(head,"Pupil",Vector3.new(.045,.052,.02),ink,CFrame.new(site-Vector3.zAxis*.055),Enum.PartType.Ball)
		end
	end
	costume:SetAttribute("AppearanceForm","Obito")
	costume:SetAttribute("AppearanceVersion",version)
	costume:SetAttribute("AppearanceParts",#costume:GetChildren())
	costume:SetAttribute("AppearanceDescendants",#costume:GetDescendants())
	if old then old:Destroy() end
	costume.Parent=model
	model:SetAttribute("HeroVisualForm","Obito")
	model:SetAttribute("HeroAppearanceVersion",version)
end
return Appearance
