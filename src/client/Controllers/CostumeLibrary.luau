--!strict
-- Shared Blender surface format. A single load produces reusable, unparented
-- templates. Placement, eye variants and animation remain per character.
local Media = require(script.Parent.LocalRigMedia)
local Library = {}
export type Templates = {[string]: MeshPart}

local function decode(library: Instance, templates: Templates, offsets: {[string]: CFrame})
	local texture = Media.readTexture(library:WaitForChild("Pixels"))
	local centers = library:WaitForChild("Centers")
	for _, source in library:WaitForChild("Surfaces"):GetChildren() do
		local xyz = string.split((centers:WaitForChild(source.Name) :: StringValue).Value, ",")
		offsets[source.Name] = CFrame.new(tonumber(xyz[1]) :: number, tonumber(xyz[2]) :: number, tonumber(xyz[3]) :: number)
		local mesh = Media.readMesh(source, texture)
		mesh.DoubleSided = true
		mesh.Material = Enum.Material.Fabric
		templates[source.Name] = mesh
		task.wait()
	end
end

-- A simultaneous draft can request ten costumes. EditableMesh creation is
-- budgeted across the client, including other scene objects. Limit in-flight
-- bakes and release a slot even when an API call fails.
local slots = 2
local queue = Instance.new("BindableEvent")
function Library.load(library: Instance, templates: Templates, offsets: {[string]: CFrame})
	while slots == 0 do queue.Event:Wait() end
	slots -= 1
	local ok, reason = pcall(decode,library,templates,offsets)
	slots += 1
	queue:Fire()
	if not ok then error(reason,0) end
end

function Library.mount(part: BasePart, body: BasePart, offset: CFrame, parent: Instance, grip: BasePart?)
	part:SetAttribute("CosmeticBody", body.Name)
	part:SetAttribute("CosmeticOffset", offset)
	part:SetAttribute("HeroCosmetic", true)
	part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
	part.CastShadow = false
	part.CFrame = body.CFrame * offset
	if grip then
		local joint = Instance.new("WeldConstraint")
		joint.Part0, joint.Part1 = grip, part
		joint.Parent = part
	else
		local weld = Instance.new("Weld")
		weld.Name = "FormVisualWeld"
		weld.Part0, weld.Part1, weld.C0 = body, part, offset
		weld.Parent = part
	end
	part.Parent = parent
end

return Library
