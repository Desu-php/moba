--!strict
local Pose=require(game.ReplicatedStorage.Shared.Combat.ObitoPose)
local Rig=script.Parent:WaitForChild("ObitoWarRig")
local Appearance={}
local VERSION="Obito-War-Mask-3"
function Appearance.Apply(model:Model)
	local root=model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	local previous=model:FindFirstChild("HeroAppearance")
	if previous and previous:GetAttribute("AppearanceVersion")==VERSION then return end
	local folder=Instance.new("Folder")
	folder.Name="HeroAppearance";folder:SetAttribute("AppearanceForm","Obito")
	local _,idle=Pose.clip("Stand")
	for _,template in Rig:GetChildren() do
		if not template:IsA("BasePart") then continue end
		local bone=tonumber(string.match(template.Name,"^Bone_(%d+)_"))
		local index=assert(table.find(Pose.bones,assert(bone)))
		local part=template:Clone()
		local offset=template.CFrame
		local first=Pose.frame(idle,0,index)*offset
		part:SetAttribute("BoneIndex",index);part:SetAttribute("RestOffset",offset)
		part:SetAttribute("HeroCosmetic",true)
		part:SetAttribute("PortraitFrame",first)
		part:SetAttribute("AppearanceTransparency",0)
		part.CFrame=root.CFrame*first
		for _,detail in part:GetChildren() do
			if detail:IsA("BasePart") then
				local relative=offset:ToObjectSpace(detail.CFrame)
				detail.CFrame=part.CFrame*relative
				detail:SetAttribute("HeroCosmetic",true)
				detail:SetAttribute("PortraitFrame",first*relative)
				detail:SetAttribute("AppearanceTransparency",0)
				local joint=Instance.new("WeldConstraint")
				joint.Part0=part
				joint.Part1=detail
				joint.Parent=detail
			end
		end
		part.CanCollide=false;part.CanTouch=false;part.CanQuery=false;part.Massless=true
		local weld=Instance.new("Weld");weld.Name="Pose";weld.Part0=root;weld.Part1=part;weld.C0=first;weld.Parent=part
		part.Parent=folder
	end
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
	if previous then previous:Destroy() end
	folder:SetAttribute("AppearanceVersion",VERSION)
	folder:SetAttribute("AppearanceParts",#folder:GetChildren())
	folder:SetAttribute("AppearanceDescendants",#folder:GetDescendants())
	folder.Parent=model
	model:SetAttribute("HeroAppearanceVersion",VERSION)
end
return Appearance
