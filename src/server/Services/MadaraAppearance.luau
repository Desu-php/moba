--!strict
local Players = game:GetService("Players")
local VERSION = "Madara-R15-v1"
local Appearance = {}

-- Independent avatars and wood dragons have their own animation drivers.
function Appearance.attach(templateFolder:Instance,container:Instance,body:BasePart,offset:CFrame,scale:number,alpha:number,jointName:string?)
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
		if jointName then
			local joint=Instance.new("Motor6D")
			joint.Name=jointName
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

function Appearance.Apply(model: Model)
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") or not model:FindFirstChild("UpperTorso") then return end
	local previous = model:FindFirstChild("HeroAppearance")
	if previous and previous:GetAttribute("AppearanceVersion") == VERSION then return end
	for _, item in model:GetChildren() do
		if item:IsA("Accessory") or item:IsA("Clothing") or item:IsA("ShirtGraphic") then
			item:Destroy()
		elseif item:IsA("BasePart") and item.Name ~= "HumanoidRootPart" then
			item.Material = Enum.Material.SmoothPlastic
			item.Transparency = 0
			item.Color = if item == head then Color3.fromRGB(241,198,167)
				elseif item.Name:find("Hand") or item.Name:find("Foot") then Color3.fromRGB(34,35,56)
				else Color3.fromRGB(48,50,73)
		end
	end
	if head:IsA("MeshPart") then head.TextureID = "" end
	for _, item in head:GetChildren() do if item:IsA("Decal") then item:Destroy() end end

	-- Only the body and appearance key replicate. Every viewer shares one local
	-- set of baked surfaces, including for NPC skins and late-joining players.
	local folder = Instance.new("Folder")
	folder.Name = "HeroAppearance"
	folder:SetAttribute("AppearanceVersion", VERSION)
	folder:SetAttribute("AppearanceForm", "Madara")
	folder:SetAttribute("AppearanceParts", 0)
	folder:SetAttribute("AppearanceDescendants", 0)
	folder:AddTag("MadaraR15Costume")
	if previous then previous:Destroy() end
	local player = Players:GetPlayerFromCharacter(model)
	local state = player and player:FindFirstChild("HeroState")
	if state then model:SetAttribute("MadaraEyeRank", state:GetAttribute("Rank_MadaraEye") or 0) end
	model:SetAttribute("HeroVisualForm", "Madara")
	model:SetAttribute("HeroAppearanceVersion", VERSION)
	folder.Parent = model
end

return Appearance
