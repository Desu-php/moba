--!strict
local Media = require(script.Parent.LocalRigMedia)
local data = script.Parent:WaitForChild("Obito3obtMedia")
local ready = Instance.new("BindableEvent")
local started, finished = false, false
type Surface = {part: MeshPart, center: CFrame}
export type Binding = {bone: Bone, surface: MeshPart, driver: BasePart, fromRest: CFrame}
local surfaces: {Surface} = {}
local Visual = {}

local function prepare()
	local textures = data:WaitForChild("Textures")
	local offsets = data:WaitForChild("Offsets")
	local bones = (data:WaitForChild("JointOrder") :: StringValue).Value:split(",")
	for _, folder in data:WaitForChild("Meshes"):GetChildren() do
		local texture = Media.readTexture(textures:WaitForChild(folder.Name))
		local part = Media.readMesh(folder, texture, bones)
		local center = (offsets:WaitForChild(folder.Name) :: Vector3Value).Value
		part.Name = folder.Name
		part.DoubleSided = true
		table.insert(surfaces, {part = part, center = CFrame.new(center)})
		task.wait()
	end
end

function Visual.fit(rig: Model): ({BasePart}, {Binding})
	if not started then
		started = true
		local ok, reason = pcall(prepare)
		if not ok then
			for _, surface in surfaces do surface.part:Destroy() end
			table.clear(surfaces)
			warn("Obito is using the embedded vertex colours", reason)
		end
		finished = true
		ready:Fire()
	elseif not finished then
		ready.Event:Wait()
	end

	local visible: {BasePart}, bindings: {Binding} = {}, {}
	local root = rig:FindFirstChild("HumanoidRootPart")
	if not rig.Parent or not root or not root:IsA("BasePart") then return visible, bindings end
	for _, child in rig:GetChildren() do
		if child:IsA("BasePart") then
			if #surfaces > 0 then child.LocalTransparencyModifier = 1 else table.insert(visible, child) end
		end
	end
	for _, surface in surfaces do
		local mesh = surface.part:Clone()
		mesh.Anchored = root.Anchored
		mesh.CFrame = root.CFrame * surface.center
		if not mesh.Anchored then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = root, mesh
			weld.Parent = mesh
		end
		for _, bone in mesh:GetChildren() do
			if not bone:IsA("Bone") then continue end
			local driver = rig:FindFirstChild(bone:GetAttribute("Driver") :: string)
			if not driver or not driver:IsA("BasePart") then continue end
			local rest = driver:GetAttribute("PortraitFrame") :: CFrame
			table.insert(bindings, {bone = bone, surface = mesh, driver = driver, fromRest = rest:Inverse() * surface.center})
		end
		mesh.Parent = root
		table.insert(visible, mesh)
	end
	return visible, bindings
end

function Visual.update(bindings: {Binding})
	for _, binding in bindings do
		binding.bone.Transform = binding.surface.CFrame:ToObjectSpace(binding.driver.CFrame) * binding.fromRest
	end
end
return Visual
