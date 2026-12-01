--!strict
local Pose=require(game.ReplicatedStorage.Shared.Combat.ObitoPose)
local Rig=script.Parent:WaitForChild("ObitoWarRig")
local Appearance={}
local VERSION="Obito-War-Mask-2"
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
	for _,part in model:GetChildren() do
		if part:IsA("BasePart") then part.Transparency=1
		elseif part:IsA("Accessory") then part:Destroy() end
	end
	local head=model:FindFirstChild("Head")
	if head then for _,decal in head:GetChildren() do if decal:IsA("Decal") then decal.Transparency=1 end end end
	if previous then previous:Destroy() end
	folder:SetAttribute("AppearanceVersion",VERSION)
	folder:SetAttribute("AppearanceParts",#folder:GetChildren())
	folder:SetAttribute("AppearanceDescendants",#folder:GetDescendants())
	folder.Parent=model
	model:SetAttribute("HeroAppearanceVersion",VERSION)
end
return Appearance
