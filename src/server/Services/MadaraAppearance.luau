--!strict
local Pose=require(game.ReplicatedStorage.Shared.Combat.MadaraPose)
local template=script.Parent:WaitForChild("MadaraStormRig")
local version="Madara-Storm-3mdr-2"
local Appearance={}
function Appearance.attach(templateFolder:Instance,container:Instance,body:BasePart,offset:CFrame,scale:number,alpha:number,animated:boolean?)
	for _,original in templateFolder:GetChildren() do
		if not original:IsA("BasePart") then continue end
		local part=original:Clone()
		part:AddTag("MadaraStormProp")
		part.Size*=scale
		local mount=offset*CFrame.new(original.Position*scale)*original.CFrame.Rotation
		part.CFrame=body.CFrame*mount
		part.Transparency=1
		part:SetAttribute("PropTransparency",alpha)
		part:SetAttribute("HeroCosmetic",true)
		if animated then
			local joint=Instance.new("Motor6D")
			joint.Name="DragonJoint"
			joint.Part0,joint.Part1,joint.C0=body,part,mount
			joint.Parent=part
		else
			local weld=Instance.new("WeldConstraint")
			weld.Part0,weld.Part1=body,part
			weld.Parent=part
		end
		part.Parent=container
	end
end
function Appearance.Apply(model:Model)
	local root=model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	local previous=model:FindFirstChild("HeroAppearance")
	if previous and previous:GetAttribute("AppearanceVersion")==version then return end
	local folder=Instance.new("Folder")
	folder.Name="HeroAppearance"
	folder:SetAttribute("AppearanceForm","Madara")
	local clip=Pose.clip("Idle")
	for i,id in Pose.order do
		local original=template:FindFirstChild("Bone"..id) :: BasePart
		local part=original:Clone()
		local frame=Pose.frame(clip.bytes,0,i)
		part.CFrame=root.CFrame*frame
		part:SetAttribute("PortraitFrame",frame)
		part:SetAttribute("AppearanceTransparency",0)
		part:SetAttribute("HeroCosmetic",true)
		local motor=Instance.new("Motor6D")
		motor.Name="StormJoint"
		motor.Part0,motor.Part1,motor.C0=root,part,frame
		motor.Parent=part
		part.Parent=folder
	end
	local hand=folder:FindFirstChild("Bone118") :: BasePart
	local handJoint=hand:FindFirstChild("StormJoint") :: Motor6D
	local weapon=Instance.new("Folder")
	weapon.Name="Gunbai"
	-- Place the shaft through the palm in the authored idle pose. The hand drives every later pose.
	local grip=handJoint.C0.Rotation:Inverse()*CFrame.Angles(math.rad(12),math.rad(27),math.rad(57))*CFrame.new(0,1.72,0)
	Appearance.attach(script.Parent:WaitForChild("MadaraGunbai"),weapon,hand,grip,1,0)
	weapon.Parent=folder
	local function hide(item:Instance)
		if item.Parent==model and item:IsA("BasePart") then item.Transparency=1
		elseif item.Parent==model and item:IsA("Accessory") then item:Destroy()
		elseif item:IsA("Decal") and item.Parent==model:FindFirstChild("Head") then item.Transparency=1 end
	end
	for _,item in model:GetDescendants() do hide(item) end
	local connection=model.DescendantAdded:Connect(hide)
	folder.Destroying:Once(function() connection:Disconnect() end)
	if previous then previous:Destroy() end
	folder:SetAttribute("AppearanceVersion",version)
	folder:SetAttribute("AppearanceParts",#folder:GetChildren())
	folder:SetAttribute("AppearanceDescendants",#folder:GetDescendants())
	folder.Parent=model
	model:SetAttribute("HeroAppearanceVersion",version)
	model:SetAttribute("HeroVisualForm","Madara")
end
return Appearance
