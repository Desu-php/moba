--!strict
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local Geometry = require(script.Parent.NagatoEdoGeometry)

local Appearance = {}
local VERSION = "Nagato-Edo-War-v1"
local cached: {BasePart} = {}
local building = false
local ready = Instance.new("BindableEvent")

type JointMesh = {offset: Vector3, data: string}
local function makeMesh(name: string, geometry: JointMesh): MeshPart
	local packed = EncodingService:Base64Decode(buffer.fromstring(geometry.data))
	local bytes = EncodingService:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	local vertices = buffer.readu16(bytes, 0)
	local triangles = buffer.readu16(bytes, 2)
	local mesh = assert(AssetService:CreateEditableMesh(), "Nagato mesh memory unavailable")
	local ok, result = pcall(function()
		local colorIds = {}
		for _, rgb in Geometry.palette do
			table.insert(colorIds, mesh:AddColor(Color3.fromHex(string.format("%06x", rgb)), 1))
		end
		local vertexIds = {}
		local normalIds = {}
		local cursor = 4
		for index = 1, vertices do
			local point = Vector3.new(buffer.readi16(bytes, cursor), buffer.readi16(bytes, cursor + 2), buffer.readi16(bytes, cursor + 4))
			vertexIds[index] = mesh:AddVertex(point / 10000)
			local normal = Vector3.new(buffer.readi8(bytes, cursor + 6), buffer.readi8(bytes, cursor + 7), buffer.readi8(bytes, cursor + 8))
			normalIds[vertexIds[index]] = mesh:AddNormal(if normal.Magnitude > 0 then normal.Unit else Vector3.yAxis)
			cursor += 9
		end
		for _ = 1, triangles do
			local a = vertexIds[buffer.readu16(bytes, cursor) + 1]
			local b = vertexIds[buffer.readu16(bytes, cursor + 2) + 1]
			local c = vertexIds[buffer.readu16(bytes, cursor + 4) + 1]
			local face = mesh:AddTriangle(a, b, c)
			local color = colorIds[buffer.readu8(bytes, cursor + 6) + 1]
			mesh:SetFaceColors(face, {color, color, color})
			mesh:SetFaceNormals(face, {normalIds[a], normalIds[b], normalIds[c]})
			cursor += 7
		end
		local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
		assert(status == Enum.CreateContentResult.Success and content, "Could not bake Nagato's " .. name)
		local part = AssetService:CreateMeshPartAsync(content, {CollisionFidelity = Enum.CollisionFidelity.Box})
		part.Name = "Edo" .. name
		part.CFrame = CFrame.new(geometry.offset)
		part:SetAttribute("CosmeticBody", name)
		part.Color = Color3.new(1, 1, 1)
		part.Material = Enum.Material.SmoothPlastic
		part.DoubleSided = true
		return part
	end)
	mesh:Destroy()
	if not ok then error(result) end
	return result
end

local function templates(): {BasePart}
	if building then ready.Event:Wait() end
	if next(cached) then return cached end
	building = true
	local parts = {}
	local ok, message = pcall(function()
		for name, geometry in Geometry.joints :: {[string]: JointMesh} do
			table.insert(parts, makeMesh(name, geometry))
		end
	end)
	if ok then
		cached = parts
	else
		for _, part in parts do part:Destroy() end
		-- A static, lower-poly bake of the same Blender model works when mesh APIs are disabled.
		for _, part in script.Parent:WaitForChild("NagatoEdoFallback"):GetChildren() do
			if part:IsA("BasePart") then table.insert(cached, part) end
		end
		warn("Using the baked Nagato costume: " .. tostring(message))
	end
	building = false
	ready:Fire()
	return cached
end

function Appearance.Apply(model: Model)
	if model:GetAttribute("HeroAppearanceVersion") == VERSION and model:FindFirstChild("HeroAppearance") then return end
	local parts = templates()
	if not model.Parent or model:GetAttribute("HeroId") ~= "Nagato" then return end
	if model:GetAttribute("HeroAppearanceVersion") == VERSION and model:FindFirstChild("HeroAppearance") then return end
	local folder = Instance.new("Folder")
	folder.Name = "HeroAppearance"
	for _, template in parts do
		local name = template:GetAttribute("CosmeticBody") :: string
		local body = model:FindFirstChild(name)
		if not body or not body:IsA("BasePart") then folder:Destroy(); return end
		local offset = template.CFrame
		local part = template:Clone()
		part.Massless = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part:SetAttribute("HeroCosmetic", true)
		part:SetAttribute("CosmeticOffset", offset)
		part:SetAttribute("AppearanceTransparency", 0)
		part.CFrame = body.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0 = body
		weld.Part1 = part
		weld.C0 = offset
		weld.Parent = part
		part.Parent = folder
	end
	for _, item in model:GetChildren() do
		if item:IsA("BasePart") and (Geometry.joints :: {[string]: JointMesh})[item.Name] then
			item.Transparency = 1
		elseif item:IsA("Accessory") or item:IsA("Clothing") or item:IsA("ShirtGraphic") then
			item:Destroy()
		end
	end
	local head = model:FindFirstChild("Head")
	if head then
		for _, item in head:GetChildren() do
			if item:IsA("Decal") or item:IsA("SurfaceAppearance") then item:Destroy() end
		end
	end
	folder:SetAttribute("AppearanceVersion", VERSION)
	folder:SetAttribute("AppearanceForm", "Nagato")
	folder:SetAttribute("AppearanceParts", #folder:GetChildren())
	folder:SetAttribute("AppearanceDescendants", #folder:GetDescendants())
	local previous = model:FindFirstChild("HeroAppearance")
	if previous then previous:Destroy() end
	folder.Parent = model
	model:SetAttribute("HeroVisualForm", "Nagato")
	model:SetAttribute("HeroAppearanceVersion", VERSION)
end

return Appearance
