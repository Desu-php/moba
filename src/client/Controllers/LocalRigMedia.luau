--!strict
local Assets = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")
local function readAsset(folder: Instance): buffer
	local chunks = folder:GetChildren()
	table.sort(chunks, function(a: Instance, b: Instance) return a.Name < b.Name end)
	local encoded = {}
	for _, chunk in chunks do table.insert(encoded, (chunk :: StringValue).Value) end
	return Encoding:DecompressBuffer(Encoding:Base64Decode(buffer.fromstring(table.concat(encoded))), Enum.CompressionAlgorithm.Zstd)
end

local function bake(source: Content): Content
	local status, content = Assets:CreateDataModelContentAsync(source)
	assert(status == Enum.CreateContentResult.Success and content, "Could not prepare local visual")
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

local function readMesh(folder: Instance, texture: Content, skinBones: {string}?): MeshPart
	local b = readAsset(folder)
	local vertexCount, triangleCount = buffer.readu16(b, 0), buffer.readu16(b, 2)
	local mesh = assert(Assets:CreateEditableMesh())
	local vertices: {number}, normals: {number}, uvs: {number} = {}, {}, {}
	local meshBones: {[string]: number} = {}
	local offset = 4
	for i = 1, vertexCount do
		vertices[i] = mesh:AddVertex(Vector3.new(buffer.readi16(b,offset),buffer.readi16(b,offset+2),buffer.readi16(b,offset+4))/4096)
		normals[i] = mesh:AddNormal(Vector3.new(buffer.readi16(b,offset+6),buffer.readi16(b,offset+8),buffer.readi16(b,offset+10))/32767)
		uvs[i] = mesh:AddUV(Vector2.new(buffer.readu16(b,offset+12),buffer.readu16(b,offset+14))/65535)
		offset += 16
		if skinBones then
			local ids, weights = {}, {}
			for influence = 0, 3 do
				local weight = buffer.readu8(b, offset + 4 + influence)
				if weight == 0 then continue end
				local name = skinBones[buffer.readu8(b, offset + influence) + 1]
				local id = meshBones[name]
				if not id then
					id = mesh:AddBone({Name = folder.Name .. "_" .. name, CFrame = CFrame.identity, Virtual = false})
					meshBones[name] = id
				end
				table.insert(ids, id)
				table.insert(weights, weight / 255)
			end
			mesh:SetVertexBones(vertices[i], ids)
			mesh:SetVertexBoneWeights(vertices[i], weights)
			offset += 8
		end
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
	for name in meshBones do
		local bone = Instance.new("Bone")
		bone.Name = folder.Name .. "_" .. name
		bone:SetAttribute("Driver", name)
		bone.Parent = part
	end
	part.Color = Color3.new(1,1,1)
	part.Material = if folder.Name == "WarHair" then Enum.Material.Fabric else Enum.Material.SmoothPlastic
	part.CanCollide,part.CanTouch,part.CanQuery,part.Massless = false,false,false,true
	return part
end

return {readAsset=readAsset,readTexture=readTexture,readMesh=readMesh}
