--!strict
local template = script.Parent:WaitForChild("ObitoStoreRig") :: Model
local VERSION = "Obito-War-11116656740-1"
local Appearance = {}

function Appearance.Apply(model: Model)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	local previous = model:FindFirstChild("HeroAppearance")
	if previous and previous:GetAttribute("AppearanceVersion") == VERSION then return end
	local folder = Instance.new("Folder")
	folder.Name = "HeroAppearance"
	folder:SetAttribute("AppearanceForm", "Obito")
	local rig = template:Clone()
	local rigRoot = assert(rig.PrimaryPart)
	rig.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	for _, part in rig:GetChildren() do
		if part:IsA("BasePart") then
			part:SetAttribute("PortraitFrame", rigRoot.CFrame:ToObjectSpace(part.CFrame))
			part:SetAttribute("HeroCosmetic", true)
			part:SetAttribute("AppearanceTransparency", part.Transparency)
		end
	end
	rig:PivotTo(root.CFrame)
	local mount = Instance.new("WeldConstraint")
	mount.Part0, mount.Part1 = root, rigRoot
	mount.Parent = folder
	-- Roblox may stream the avatar's own limbs, face or accessories after the costume is fitted.
	local function hideAvatarItem(item: Instance)
		if item.Parent==model then
			if item:IsA("BasePart") then item.Transparency=1
			elseif item:IsA("Accessory") then item:Destroy() end
		elseif item:IsA("Decal") and item.Parent==model:FindFirstChild("Head") then
			item.Transparency=1
		end
	end
	local added=model.DescendantAdded:Connect(function(item)
		if model:GetAttribute("HeroId")=="Obito" then hideAvatarItem(item) end
	end)
	folder.Destroying:Once(function() added:Disconnect() end)
	for _,item in model:GetDescendants() do hideAvatarItem(item) end
	rig.Parent=folder
	if previous then previous:Destroy() end
	folder:SetAttribute("AppearanceVersion",VERSION)
	folder:SetAttribute("AppearanceParts",#folder:GetChildren())
	folder:SetAttribute("AppearanceDescendants",#folder:GetDescendants())
	folder.Parent=model
	model:SetAttribute("HeroAppearanceVersion",VERSION)
end
return Appearance
