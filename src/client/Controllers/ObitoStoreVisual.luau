--!strict
local Assets = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")
local media = script.Parent:WaitForChild("ObitoStoreMedia")
local Visual = {}
local templates: {[string]: MeshPart} = {}
local ready = Instance.new("BindableEvent")
local loading, finished = false, false

local function readAsset(folder: Instance): buffer
	local chunks = folder:GetChildren()
	table.sort(chunks, function(a: Instance, b: Instance) return a.Name < b.Name end)
	local encoded = {}
	for _, chunk in chunks do table.insert(encoded, (chunk :: StringValue).Value) end
	return Encoding:DecompressBuffer(Encoding:Base64Decode(buffer.fromstring(table.concat(encoded))), Enum.CompressionAlgorithm.Zstd)
end

local function bake(source: Content): Content
	local status, content = Assets:CreateDataModelContentAsync(source)
	assert(status == Enum.CreateContentResult.Success and content, "Could not prepare Obito visual")
	return content
end

local function readTexture(folder: Instance): Content
	local b = readAsset(folder)
	local size = Vector2.new(buffer.readu16(b, 0), buffer.readu16(b, 2))
	local pixels = buffer.create(buffer.len(b) - 4)
	buffer.copy(pixels, 0, b, 4)
	local image = assert(Assets:CreateEditableImage({Size = size}))
	image:WritePixelsBuffer(Vector2.zero, size, pixels)
	local texture = bake(Content.fromObject(image))
	image:Destroy()
	return texture
end

local function readMesh(folder: Instance, texture: Content): MeshPart
	local b = readAsset(folder)
	local vertexCount, triangleCount = buffer.readu16(b, 0), buffer.readu16(b, 2)
	local mesh = assert(Assets:CreateEditableMesh())
	local vertices: {number}, normals: {number}, uvs: {number} = {}, {}, {}
	local offset = 4
	for i = 1, vertexCount do
		vertices[i] = mesh:AddVertex(Vector3.new(buffer.readi16(b,offset),buffer.readi16(b,offset+2),buffer.readi16(b,offset+4))/4096)
		normals[i] = mesh:AddNormal(Vector3.new(buffer.readi16(b,offset+6),buffer.readi16(b,offset+8),buffer.readi16(b,offset+10))/32767)
		uvs[i] = mesh:AddUV(Vector2.new(buffer.readu16(b,offset+12),buffer.readu16(b,offset+14))/65535)
		offset += 16
	end
	for _ = 1, triangleCount do
		local a,b1,c = buffer.readu16(b,offset)+1,buffer.readu16(b,offset+2)+1,buffer.readu16(b,offset+4)+1
		local face = mesh:AddTriangle(vertices[a],vertices[b1],vertices[c])
		mesh:SetFaceNormals(face,{normals[a],normals[b1],normals[c]})
		mesh:SetFaceUVs(face,{uvs[a],uvs[b1],uvs[c]})
		offset += 6
	end
	local geometry = bake(Content.fromObject(mesh))
	mesh:Destroy()
	local part = Assets:CreateMeshPartAsync(geometry, {CollisionFidelity = Enum.CollisionFidelity.Box})
	part.Name = "StoreSurface"
	part.TextureContent = texture
	part.Color = Color3.new(1,1,1)
	part.Material = if folder.Name == "WarHair" then Enum.Material.Fabric else Enum.Material.SmoothPlastic
	part.CanCollide,part.CanTouch,part.CanQuery,part.Massless = false,false,false,true
	return part
end

local function prepare()
	local textures: {[string]: Content} = {}
	for _, folder in media:WaitForChild("Textures"):GetChildren() do textures[folder.Name] = readTexture(folder) end
	for _, folder in media:WaitForChild("Meshes"):GetChildren() do
		local name = folder.Name
		local texture = if name == "WarHair" then "HairTexture" elseif name == "Head" then "Face"
			elseif name:find("Leg") or name:find("Foot") then "Pants" else "Shirt"
		templates[name] = readMesh(folder, textures[texture])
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
