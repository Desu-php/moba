--!strict
-- The combat profile and strike times stay on the server. This layer never
-- anchors an R15 limb or duplicates the base suit during an eye change.
local Parts = require(game.ReplicatedStorage.Shared.Combat.SusanooParts)
local Avatar = {}
local sheath = CFrame.new(1,-.7,.8) * CFrame.Angles(0,math.pi/2,.12)

local function ribs(root: BasePart, attach: (Part,BasePart,CFrame)->())
	for side = -1,1,2 do
		for i = 1,4 do
			local function point(segment: number)
				local angle = segment*math.pi/7
				return Vector3.new(side*math.sin(angle)*2.2, .1+i*.48, math.cos(angle)*1.9)
			end
			for segment = 1,6 do
				local first, last = point(segment-1), point(segment)
				local rib = Instance.new("Part")
				rib.Name = "SusanooRib"
				rib.Size = Vector3.new(.18,.22,(last-first).Magnitude+.06)
				rib.Color = Color3.fromRGB(155,80,239)
				rib.Material = Enum.Material.Neon
				rib.Transparency = .35
				attach(rib, root, CFrame.lookAt((first+last)/2,last))
			end
		end
	end
end

local function build(root: BasePart, form: number): Folder
	local folder = Instance.new("Folder")
	folder.Name = "SasukeAvatar"
	folder:SetAttribute("Stage", form)
	local function attach(part: Part, body: BasePart, offset: CFrame)
		part:SetAttribute("HeroCosmetic", true)
		part:SetAttribute("CosmeticBody", body.Name)
		part:SetAttribute("CosmeticOffset", offset)
		part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
		part.CastShadow = false
		part.CFrame = body.CFrame * offset
		if form == 1 then
			local weld = Instance.new("Weld")
			weld.Name = "FormVisualWeld"
			weld.Part0, weld.Part1, weld.C0 = body, part, offset
			weld.Parent = part
		else
			-- SusanooVisualController poses these surfaces in world space.
			part.Anchored = true
		end
		part.Parent = folder
	end
	if form == 1 then ribs(root, attach) else Parts.Build(form, root, attach) end
	return folder
end

-- All RightHand surfaces are the katana. Retain the same weld while it moves
-- to the sheath, even if the detailed blade arrives during a cast.
local function blade(model: Model, part: Instance, casting: boolean)
	if not part:IsA("BasePart") or part:GetAttribute("CosmeticBody") ~= "RightHand" then return end
	local weld = part:FindFirstChild("FormVisualWeld")
	local offset = part:GetAttribute("CosmeticOffset")
	local mount = model:FindFirstChild(if casting then "HumanoidRootPart" else "RightHand")
	if not weld or not weld:IsA("Weld") or typeof(offset) ~= "CFrame" or not mount or not mount:IsA("BasePart") then return end
	weld.Part0 = mount
	weld.C0 = if casting then sheath * offset else offset
end

function Avatar.sheathe(model: Model, casting: boolean)
	local folder = model:FindFirstChild("HeroAppearance")
	if not folder or (folder:GetAttribute("KatanaSheathed") == true) == casting then return end
	folder:SetAttribute("KatanaSheathed", casting)
	for _, part in folder:GetChildren() do blade(model, part, casting) end
end

function Avatar.bind(model: Model, outfit: Folder, fade: (BasePart,number)->())
	local avatar: Folder? = nil
	local hidden = false
	local function updateBody(part: Instance)
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then fade(part, if hidden then 1 else 0) end
	end
	local function refresh()
		local root = model:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") or not outfit.Parent then return end
		local form = (model:GetAttribute("SusanooForm") or 0) :: number
		if avatar then avatar:Destroy(); avatar = nil end
		if form > 0 then
			local created = build(root,form)
			created.Parent = model
			avatar = created
		end
		if hidden == (form >= 3) then return end
		hidden = form >= 3
		for _, part in model:GetChildren() do updateBody(part) end
		for _, part in outfit:GetChildren() do updateBody(part) end
	end
	local changed = model:GetAttributeChangedSignal("SusanooForm"):Connect(refresh)
	local bodyAdded = model.ChildAdded:Connect(function(part)
		if part.Name == "HumanoidRootPart" then refresh()
		elseif hidden then updateBody(part) end
	end)
	local added = outfit.ChildAdded:Connect(function(part)
		if hidden then updateBody(part) end
		if outfit:GetAttribute("KatanaSheathed") then blade(model,part,true) end
	end)
	outfit.Destroying:Once(function()
		changed:Disconnect()
		bodyAdded:Disconnect()
		added:Disconnect()
		if avatar then avatar:Destroy() end
		if hidden then
			hidden = false
			for _, part in model:GetChildren() do updateBody(part) end
		end
	end)
	refresh()
end

return Avatar
