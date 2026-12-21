--!strict
-- One set of local MeshParts per client. No duplicate character, network
-- geometry, frame listener or EditableMesh allocation per summoned body.
local Tags = game:GetService("CollectionService")
local Media = require(script.Parent.LocalRigMedia)
local Gunbai = require(script.Parent.MadaraGunbaiMotion)
local Costume = {}
local tag = "MadaraR15Costume"
local requested, ready, failed = false, false, false
local templates: {[string]: MeshPart} = {}
local offsets: {[string]: CFrame} = {}
local waiting: {[Instance]: Model} = {}
local bodies = {"Head","UpperTorso","LowerTorso","LeftUpperArm","RightUpperArm",
	"LeftLowerArm","RightLowerArm","LeftUpperLeg","RightUpperLeg",
	"LeftLowerLeg","RightLowerLeg","LeftFoot","RightFoot"}
local function stage(model: Model): number
	if not model:GetAttribute("MadaraEye") then return 0 end
	local rank = (model:GetAttribute("MadaraEyeRank") or 1) :: number
	return if rank >= 5 then 5 elseif rank >= 3 then rank else 1
end

local function mount(part: BasePart, body: BasePart, offset: CFrame, parent: Instance, grip: BasePart?)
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

local function surface(model: Model, folder: Instance, name: string, body: string): MeshPart
	local part = templates[name]:Clone()
	local offset = offsets[name]
	if name == "Gunbai" then
		part:SetAttribute("GripOffset", offset)
		offset = Gunbai.rest * offset
		part.Name = name
	else
		part.Name = "Armor" .. name
	end
	if body == "Head" or body:find("Upper") or name == "Gunbai" then part:SetAttribute("ShadowSilhouette", true) end
	mount(part, model:FindFirstChild(body) :: BasePart, offset, folder)
	return part
end

local function eyes(model: Model, folder: Instance)
	local rank = stage(model)
	if folder:GetAttribute("MadaraDetailed") then
		local old = folder:FindFirstChild("Face")
		if old and old:GetAttribute("Stage") == rank then return end
		local face = surface(model, folder, "Face"..rank, "Head")
		face.Name = "Face"
		face:SetAttribute("ShadowSilhouette", nil)
		face:SetAttribute("Stage", rank)
		if old then old:Destroy() end
	else
		local rgb = Color3.fromRGB
		local iris = if rank == 5 then rgb(211,185,252) elseif rank == 4 then rgb(255,67,79)
			elseif rank == 3 then rgb(254,38,55) elseif rank == 1 then rgb(210,28,47) else rgb(32,31,44)
		for _, p in folder:GetChildren() do
			if not p:IsA("BasePart") then continue end
			if p:GetAttribute("MadaraIris") then p.Color = iris end
			if p:GetAttribute("MadaraTomoe") then
				p.Size = if rank == 4 then Vector3.new(.086,.037,.016)
					elseif rank == 3 then Vector3.new(.079,.024,.015) else Vector3.new(.023,.032,.015)
				p.Transparency = if rank == 5 or rank == 0 then 1 else 0
			end
		end
	end
end

local function assemble(model: Model, folder: Instance)
	local old = folder:GetChildren()
	local batch = Instance.new("Folder")
	if ready then
		for _, body in bodies do surface(model, batch, body, body) end
		surface(model, batch, "Gunbai", "UpperTorso")
	else
		local grip: BasePart? = nil
		local fallback = require(script.Parent.MadaraFallback)
		fallback(function(body: string, name: string, size: Vector3, color: Color3, offset: CFrame, shape: Enum.PartType?): Part
			local p = Instance.new("Part")
			p.Size, p.Color, p.Name = size, color, name
			p.Material = Enum.Material.SmoothPlastic
			p.Shape = shape or Enum.PartType.Block
			if body == "Gunbai" then
				if not grip then
					p.Name = "Gunbai"
					p:SetAttribute("GripOffset", CFrame.identity)
				end
				mount(p, model:FindFirstChild("UpperTorso") :: BasePart, Gunbai.rest * offset, batch, grip)
				if not grip then grip = p end
			else
				mount(p, model:FindFirstChild(body) :: BasePart, offset, batch)
			end
			return p
		end)
	end
	for _, part in old do if part:GetAttribute("HeroCosmetic") then part:Destroy() end end
	for _, part in batch:GetChildren() do part.Parent = folder end
	batch:Destroy()
	folder:SetAttribute("MadaraDetailed", ready)
	eyes(model, folder)
	folder:SetAttribute("AppearanceParts", #folder:GetChildren())
	folder:SetAttribute("AppearanceDescendants", #folder:GetDescendants())
end

local function load()
	local library = script.Parent:WaitForChild("MadaraCostumeMedia")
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
	for _, body in bodies do assert(templates[body], body) end
	for _, name in {"Gunbai","Face0","Face1","Face3","Face4","Face5"} do assert(templates[name], name) end
end

local function prepare()
	local ok, message = pcall(load)
	ready, failed = ok, not ok
	if not ok then
		for _, mesh in templates do mesh:Destroy() end
		table.clear(templates)
		warn("Madara R15: using local primitive costume", message)
	else
		for folder, model in waiting do
			if folder.Parent == model and model:IsDescendantOf(workspace) then assemble(model, folder) end
		end
	end
	table.clear(waiting)
end

function Costume.dress(model: Model, folder: Instance)
	if folder.Parent ~= model or not model:IsDescendantOf(workspace) then return end
	if folder:GetAttribute("MadaraDetailed") ~= nil then
		if ready and not folder:GetAttribute("MadaraDetailed") then assemble(model, folder)
		else eyes(model, folder) end
		return
	end
	for _, body in bodies do if not model:FindFirstChild(body) then return end end
	assemble(model, folder)
	local function refresh()
		if folder.Parent == model then eyes(model, folder) end
	end
	local eye = model:GetAttributeChangedSignal("MadaraEye"):Connect(refresh)
	local rank = model:GetAttributeChangedSignal("MadaraEyeRank"):Connect(refresh)
	folder.Destroying:Once(function()
		eye:Disconnect()
		rank:Disconnect()
		waiting[folder] = nil
	end)
	if not ready and not failed then
		waiting[folder] = model
		if not requested then
			requested = true
			task.defer(prepare)
		end
	end
end

local function track(folder: Instance)
	local model = folder.Parent
	if not model or not model:IsA("Model") or not model:IsDescendantOf(workspace) then return end
	Costume.dress(model, folder)
	if folder:GetAttribute("MadaraDetailed") == nil then
		-- The tag can replicate before the last limb. Never dress an incomplete skin.
		local added: RBXScriptConnection
		added = model.ChildAdded:Connect(function()
			Costume.dress(model, folder)
			if folder:GetAttribute("MadaraDetailed") ~= nil then added:Disconnect() end
		end)
		folder.Destroying:Once(function() added:Disconnect() end)
	end
end

function Costume.Start()
	Tags:GetInstanceAddedSignal(tag):Connect(track)
	for _, folder in Tags:GetTagged(tag) do track(folder) end
end

return Costume
