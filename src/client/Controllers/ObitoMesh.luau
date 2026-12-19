--!strict
local localFade=require(script.Parent.HeroAppearanceTransition).localFade
local Geometry=require(script.Parent.ObitoGeometry)
type Surface=Geometry.Surface
type Bone = {fallback: {BasePart}, surface: MeshPart?}
local surfaces: {[number]: Surface} = {}
local started = false
local ready = false
local states: {[BasePart]: Bone} = setmetatable({}, {__mode = "k"}) :: any
local Mesh = {}

local function prepare()
	started = true
	task.spawn(function()
		local ok = pcall(function()
			for _, bone in script.Parent:WaitForChild("ObitoWarGeometry"):GetChildren() do
				surfaces[assert(tonumber(bone.Name))] = Geometry.build(Geometry.read(bone),4096)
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
			part.DoubleSided = true
			part.CFrame = bone.CFrame * relative
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = bone, part, relative
			weld.Parent = part
			part.Parent = bone
			state.surface = part
		end
	end
	local alpha = if phased then .42 else 0
	for _, piece in state.fallback do localFade(piece,if state.surface then 1 else alpha) end
	if state.surface then
		state.surface.Transparency = bone.Transparency
		localFade(state.surface,alpha)
	end
end
return Mesh
