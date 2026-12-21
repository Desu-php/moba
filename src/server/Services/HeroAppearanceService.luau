--!strict
-- Only the R15 palette, form key and gameplay state cross the network.
-- The fox is a separate, non-humanoid form with its original claw mounts.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Tints = require(Shared.Config.RosterTints)
local Appearance = {}
local bound: {[Model]: {RBXScriptConnection}} = {}

local function narutoForm(model: Model): string
	if model:GetAttribute("KuramaActive") then return "Kurama" end
	if model:GetAttribute("KcmActive") then
		return if model:GetAttribute("KcmRank") == 3 then "Rikudo" else "KCM"
	end
	return if model:GetAttribute("SagePhase") == "Active" then "Sage" else "Normal"
end

local function fox(model: Model, folder: Folder, root: BasePart)
	local specs = require(Shared.Config.NarutoFormVisualData).Kurama
	local Factory = require(Shared.CreatorVisualFactory)
	local Avatar = require(Shared.KuramaAvatar)
	for _, spec in specs do
		local body = model:FindFirstChild(spec.body)
		if not body or not body:IsA("BasePart") then continue end
		local part, mesh = Factory.Part(spec)
		Avatar.Style(part, mesh)
		local offset = Avatar.Offset(Factory.Frame(spec.cf))
		part:SetAttribute("HeroCosmetic", true)
		part:SetAttribute("CosmeticBody", body.Name)
		part:SetAttribute("CosmeticOffset", offset)
		part.CFrame = body.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Name = "FormVisualWeld"
		weld.Part0, weld.Part1, weld.C0 = body, part, offset
		weld.Parent = part
		part.Parent = folder
	end
	Avatar.Markings(folder, root)
	for _, part in folder:GetChildren() do
		if part:IsA("BasePart") then part:SetAttribute("AppearanceTransparency", part.Transparency) end
	end
end

local function gates(model: Model, torso: BasePart, folder: Folder)
	local steam = Instance.new("ParticleEmitter")
	steam.Name = "GateSteam"
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	steam.Lifetime = NumberRange.new(.34,.66)
	steam.Speed = NumberRange.new(7,11)
	steam.Rate = 29
	steam.SpreadAngle = Vector2.new(24,24)
	steam.LightEmission = .72
	steam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0,1), NumberSequenceKeypoint.new(.32,.53), NumberSequenceKeypoint.new(1,1),
	})
	steam.Size = NumberSequence.new(3.6,1.1)
	local function refresh()
		local gate = (model:GetAttribute("GuyGate") or 0) :: number
		steam.Enabled = gate >= 3
		steam.Color = ColorSequence.new(Color3.fromHex(if gate == 8 then "FF2923" elseif gate == 7 then "58CEFF" else "50FF9E"))
	end
	refresh()
	steam.Parent = torso
	local changed = model:GetAttributeChangedSignal("GuyGate"):Connect(refresh)
	folder.Destroying:Once(function()
		changed:Disconnect()
		steam:Destroy()
	end)
end

-- Roblox can composite a single upper-arm tint over all three segments
-- even when their Color values differ. Opt the contrasting segments out of
-- that atlas (also retained by Rig.copyBody for helpers and portraits).
local parentTint: {[string]: string} = {LowerTorso="UpperTorso"}
for _, side in {"Left","Right"} do
	parentTint[side.."Hand"] = side.."UpperArm"
	parentTint[side.."LowerArm"] = side.."UpperArm"
	parentTint[side.."Foot"] = side.."UpperLeg"
	parentTint[side.."LowerLeg"] = side.."UpperLeg"
end
local function tint(item: BasePart, palette: {[string]: string})
	item.Material = Enum.Material.SmoothPlastic
	item.Color = Color3.fromHex(palette[item.Name])
	if not item:IsA("MeshPart") then return end
	local upper = parentTint[item.Name]
	local independent = upper and palette[upper] ~= palette[item.Name]
	local surface = item:FindFirstChildOfClass("SurfaceAppearance")
	if surface and (not independent or surface.Name ~= "CostumeTint") then
		surface:Destroy()
		surface = nil
	end
	if independent and not surface then
		local layer = Instance.new("SurfaceAppearance")
		layer.Name = "CostumeTint"
		layer.Parent = item
	end
end

function Appearance.Dress(model: Model)
	local hero = tostring(model:GetAttribute("HeroId") or "OrangeNinja")
	if hero == "Madara" then require(script.Parent.MadaraAppearance).Apply(model); return end
	if hero == "Kakashi" then require(script.Parent.KakashiAppearanceService).Apply(model); return end
	local head = model:FindFirstChild("Head")
	local torso = model:FindFirstChild("UpperTorso")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not head or not head:IsA("BasePart") or not torso or not torso:IsA("BasePart")
		or not root or not root:IsA("BasePart") then return end

	local form = if hero == "OrangeNinja" then narutoForm(model) else hero
	local key = if form == "Normal" then hero else form
	local version = key .. "-R15-v2"
	local old = model:FindFirstChild("HeroAppearance")
	if old and old:GetAttribute("AppearanceVersion") == version then return end
	local palette = Tints[if form == "Kurama" then "OrangeNinja" else key]
	assert(palette, "Missing R15 palette for " .. key)

	local folder = Instance.new("Folder")
	folder.Name = "HeroAppearance"
	folder:SetAttribute("AppearanceVersion", version)
	folder:SetAttribute("AppearanceForm", form)
	if form == "Kurama" then
		fox(model, folder, root)
	else
		folder:SetAttribute("CostumeKey", key)
		folder:AddTag("RosterR15Costume")
	end
	folder:SetAttribute("AppearanceParts", #folder:GetChildren())
	folder:SetAttribute("AppearanceDescendants", #folder:GetDescendants())

	for _, item in model:GetChildren() do
		if item:IsA("Accessory") or item:IsA("Clothing") or item:IsA("ShirtGraphic") then
			item:Destroy()
		elseif item:IsA("BasePart") and palette[item.Name] then
			-- Never recolor, unhide or resize combat volumes or the root.
			tint(item, palette)
			item.Transparency = if form == "Kurama" then 1 else 0
		end
	end
	if head:IsA("MeshPart") then head.TextureID = "" end
	for _, item in head:GetChildren() do
		if item:IsA("Decal") or item:IsA("SurfaceAppearance") then item:Destroy() end
	end

	if hero == "Guy" then gates(model,torso,folder) end
	if hero == "Sasuke" or hero == "Obito" then
		-- A new Character may spawn at a rank already published before death.
		local player = Players:GetPlayerFromCharacter(model)
		local state = player and player:FindFirstChild("HeroState")
		local line = if hero == "Sasuke" then "Rank_SasukeEyes" else "Rank_ObitoEye"
		if state then model:SetAttribute(hero .. "EyeRank", state:GetAttribute(line) or 0) end
	end
	if old then old:Destroy() end
	model:SetAttribute("HeroVisualForm", form)
	model:SetAttribute("HeroAppearanceVersion", version)
	folder.Parent = model
end

function Appearance.Apply(model: Model)
	Appearance.Dress(model)
	-- Eye changes and Susanoo never rebuild the base suit or its welds.
	if bound[model] or model:GetAttribute("HeroId") ~= "OrangeNinja" then return end
	local connections: {RBXScriptConnection} = {}
	bound[model] = connections
	local function refresh()
		Appearance.Dress(model)
	end
	for _, attribute in {"SagePhase","KcmActive","KcmRank","KuramaActive"} do
		table.insert(connections, model:GetAttributeChangedSignal(attribute):Connect(refresh))
	end
	model.Destroying:Once(function()
		for _, connection in connections do connection:Disconnect() end
		bound[model] = nil
	end)
end

return Appearance
