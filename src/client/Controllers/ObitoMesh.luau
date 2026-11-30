--!strict
local Assets = game:GetService("AssetService")
local Encoding = game:GetService("EncodingService")

type Surface = {part: MeshPart, center: Vector3}
type Bone = {fallback: {BasePart}, surface: MeshPart?}
local surfaces: {[number]: Surface} = {}
local started = false
local ready = false
local states: {[BasePart]: Bone} = setmetatable({}, {__mode = "k"}) :: any
local Mesh = {}

local function build(encoded: string): Surface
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
			vertices[i] = mesh:AddVertex(Vector3.new(buffer.readi16(bytes, offset), buffer.readi16(bytes, offset+2), buffer.readi16(bytes, offset+4))/4096)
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

local function prepare()
	started = true
	task.spawn(function()
		local ok = pcall(function()
			for _, bone in script.Parent:WaitForChild("ObitoWarGeometry"):GetChildren() do
				local blocks = bone:GetChildren()
				table.sort(blocks, function(a: Instance,b: Instance) return a.Name<b.Name end)
				local chunks: {string} = {}
				for _, block in blocks do
					table.insert(chunks, (block :: StringValue).Value)
				end
				surfaces[assert(tonumber(bone.Name))] = build(table.concat(chunks))
				task.wait()
			end
		end)
		if ok then ready = true; return end
		-- The native costume is already visible on devices without editable mesh support.
		for _, surface in surfaces do surface.part:Destroy() end
		table.clear(surfaces)
	end)
end

function Mesh.update(bone: BasePart, phased: boolean)
	if not started then prepare() end
	local state = states[bone]
	if not state then
		local fresh: Bone = {fallback={bone},surface=nil}
		state = fresh
		for _, child in bone:GetChildren() do
			if child:IsA("BasePart") then table.insert(fresh.fallback, child) end
		end
		states[bone] = state
		bone.ChildAdded:Connect(function(child)
			if child:IsA("BasePart") and child.Name~="WarCostumeMesh" then table.insert(fresh.fallback, child) end
		end)
		bone.Destroying:Once(function() states[bone]=nil end)
	end
	if ready and not state.surface then
		local id = tonumber(string.match(bone.Name, "^Bone_(%d+)_"))
		local surface = if id then surfaces[id] else nil
		if surface then
			local part = surface.part:Clone()
			local relative = (bone:GetAttribute("RestOffset") :: CFrame):Inverse()*CFrame.new(surface.center)
			part.CFrame = bone.CFrame * relative
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = bone, part, relative
			weld.Parent = part
			part.Parent = bone
			state.surface = part
		end
	end
	local alpha = if phased then .65 else 0
	for _, piece in state.fallback do piece.LocalTransparencyModifier = if state.surface then 1 else alpha end
	if state.surface then
		state.surface.Transparency = bone.Transparency
		state.surface.LocalTransparencyModifier = alpha
	end
end
return Mesh
