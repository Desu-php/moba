--!strict
local Assets = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")

export type Surface = {part: MeshPart, center: Vector3}
local Geometry = {}

function Geometry.build(encoded: string, precision: number): Surface
	local bytes = Encoding:Base64Decode(buffer.fromstring(encoded))
	local center = Vector3.new(buffer.readf32(bytes, 0), buffer.readf32(bytes, 4), buffer.readf32(bytes, 8))
	local count, triangles = buffer.readu16(bytes, 12), buffer.readu16(bytes, 14)
	local mesh = assert(Assets:CreateEditableMesh(), "Editable mesh memory exhausted")
	local ok, result = pcall(function()
		local vertices: {number} = table.create(count) :: {number}
		local colors: {number} = table.create(count) :: {number}
		local palette: {[number]: number} = {}
		local offset = 16
		for i = 1, count do
			vertices[i] = mesh:AddVertex(Vector3.new(buffer.readi16(bytes, offset), buffer.readi16(bytes, offset+2), buffer.readi16(bytes, offset+4))/precision)
			local r, g, b = buffer.readu8(bytes, offset+6), buffer.readu8(bytes, offset+7), buffer.readu8(bytes, offset+8)
			local key = r*65536 + g*256 + b
			if not palette[key] then palette[key] = mesh:AddColor(Color3.fromRGB(r,g,b), 1) end
			colors[i] = palette[key]
			offset += 9
		end
		for i = 1, triangles do
			local a, b, c = buffer.readu16(bytes,offset)+1, buffer.readu16(bytes,offset+2)+1, buffer.readu16(bytes,offset+4)+1
			local face = mesh:AddTriangle(vertices[a],vertices[b],vertices[c])
			mesh:SetFaceColors(face,{colors[a],colors[b],colors[c]})
			offset += 6
			if i%2000==0 then task.wait() end
		end
		local status, content = Assets:CreateDataModelContentAsync(Content.fromObject(mesh))
		assert(status==Enum.CreateContentResult.Success and content, "Could not bake war costume")
		return Assets:CreateMeshPartAsync(content, {CollisionFidelity=Enum.CollisionFidelity.Box})
	end)
	mesh:Destroy()
	if not ok then error(tostring(result)) end
	local part = result :: MeshPart
	part.Name = "WarCostumeMesh"
	part.Color = Color3.new(1,1,1)
	part.Material = Enum.Material.SmoothPlastic
	part.Massless = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	return {part=part, center=center}
end

function Geometry.read(folder: Instance): string
 local blocks=folder:GetChildren()
 table.sort(blocks,function(a:Instance,b:Instance) return a.Name<b.Name end)
 local chunks={}
 for _,block in blocks do table.insert(chunks,(block :: StringValue).Value) end
 return table.concat(chunks)
end
return Geometry
