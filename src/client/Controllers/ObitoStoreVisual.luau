--!strict
local Media=require(script.Parent.LocalRigMedia)
local media = script.Parent:WaitForChild("ObitoStoreMedia")
local Visual = {}
local templates: {[string]: MeshPart} = {}
local ready = Instance.new("BindableEvent")
local loading, finished = false, false

local function prepare()
	local textures: {[string]: Content} = {}
	for _, folder in media:WaitForChild("Textures"):GetChildren() do textures[folder.Name] = Media.readTexture(folder) end
	for _, folder in media:WaitForChild("Meshes"):GetChildren() do
		local name = folder.Name
		local texture = if name == "WarHair" then "HairTexture" elseif name == "Head" then "Face"
			elseif name:find("Leg") or name:find("Foot") then "Pants" else "Shirt"
		templates[name] = Media.readMesh(folder, textures[texture])
	end
end

-- Each client prepares the Store meshes and clothes once, including clients without access to the asset CDN.
-- If the device has no editable asset budget, the original textured Store rig remains available.
function Visual.fit(rig: Model)
	if not finished then
		if loading then ready.Event:Wait() else
			loading = true
			local ok, reason = pcall(prepare)
			if not ok then
				for _, part in templates do part:Destroy() end
				table.clear(templates)
				warn("Obito will use the original Store asset IDs", reason)
			end
			finished = true
			ready:Fire()
		end
	end
	for name, template in templates do
		local driver = rig:FindFirstChild(name)
		if not driver or not driver:IsA("BasePart") or driver:FindFirstChild("StoreSurface") then continue end
		local part = template:Clone()
		part.CFrame = driver.CFrame
		-- Fit the imported NUNS hair around the classic Roblox head.
		if name == "Head" then part.Size *= .83 end
		if name == "WarHair" then
			part.Size *= 1.14
			part.CFrame = driver.CFrame * CFrame.new(0, .20, .08)
		end
		part.Anchored = driver.Anchored
		part.LocalTransparencyModifier = driver.LocalTransparencyModifier
		if not part.Anchored then
			local weld = Instance.new("WeldConstraint")
			weld.Part0,weld.Part1,weld.Parent = driver,part,part
		end
		driver.Transparency = 1
		for _, child in driver:GetChildren() do
			if child:IsA("Decal") then child.Transparency = 1 end
		end
		part.Parent = driver
	end
end
return Visual
