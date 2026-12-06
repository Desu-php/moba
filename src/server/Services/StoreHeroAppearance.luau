--!strict
-- The cosmetic rig is also used on root-only summons and Kamui bodies.
local Appearance = {}

function Appearance.apply(model: Model, template: Model, hero: string, version: string)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	local previous = model:FindFirstChild("HeroAppearance")
	if previous and previous:GetAttribute("AppearanceVersion") == version then return end

	local folder = Instance.new("Folder")
	folder.Name = "HeroAppearance"
	folder:SetAttribute("AppearanceForm", hero)
	local rig = template:Clone()
	local rigRoot = assert(rig.PrimaryPart)
	rig.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.EvaluateStateMachine = false
		humanoid.AutomaticScalingEnabled = false
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	for _, part in rig:GetChildren() do
		if part:IsA("BasePart") then
			part:SetAttribute("PortraitFrame", rigRoot.CFrame:ToObjectSpace(part.CFrame))
			part:SetAttribute("HeroCosmetic", true)
			part:SetAttribute("AppearanceTransparency", part.Transparency)
			part.Anchored = false
			part.Massless = true
			part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		end
	end
	rig:PivotTo(root.CFrame)
	local mount = Instance.new("Motor6D")
	mount.Name = "AppearanceMount"
	mount.Part0, mount.Part1 = root, rigRoot
	mount.Parent = folder

	local function hideAvatarItem(item: Instance)
		if item.Parent == model then
			if item:IsA("BasePart") then item.Transparency = 1
			elseif item:IsA("Accessory") then item:Destroy() end
		elseif item:IsA("Decal") and item.Parent == model:FindFirstChild("Head") then
			item.Transparency = 1
		end
	end
	if previous then previous:Destroy() end
	for _, item in model:GetDescendants() do hideAvatarItem(item) end
	local added = model.DescendantAdded:Connect(hideAvatarItem)
	folder.Destroying:Once(function() added:Disconnect() end)
	rig.Parent = folder
	folder:SetAttribute("AppearanceVersion", version)
	folder:SetAttribute("AppearanceParts", #folder:GetChildren())
	folder:SetAttribute("AppearanceDescendants", #folder:GetDescendants())
	folder.Parent = model
	model:SetAttribute("HeroAppearanceVersion", version)
end

return Appearance
