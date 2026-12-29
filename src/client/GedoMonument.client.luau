--!strict
-- One static surface for the Akatsuki objective. The server copy remains the
-- collision shape and the complete visual on clients without mesh support.
local Assets = game:GetService("AssetService")
local Map = require(game:GetService("ReplicatedStorage").Shared.Config.MapConfig)
local Media = require(script.Parent.Controllers.LocalRigMedia)
local Rounds = require(script.Parent.Controllers.RoundController)
local function mount(stage: Rounds.Field)
local map = stage.map
local function courtyard(): CFrame
	return CFrame.new(Map.Origin) * Map.teamsFor(map:GetAttribute("BattlefieldMode")).Red.Frame
end
local bases = map:WaitForChild("Bases",10)
local base = bases and bases:WaitForChild("RedBase",10)
local headquarters = base and base:WaitForChild("Headquarters",10)
local native = headquarters and headquarters:WaitForChild("GedoMazo",10)
if not stage.active or not base or not headquarters or not native or headquarters:FindFirstChild("GedoMazoSculpt") then return end

local function bake(mesh: EditableMesh): MeshPart
	local data = Media.readAsset(script.Parent:WaitForChild("GedoRelief"))
	local count, triangles = buffer.readu16(data, 0), buffer.readu16(data, 2)
	local center = Vector3.new(buffer.readf32(data, 4), buffer.readf32(data, 8), buffer.readf32(data, 12))
	local offset = 16
	local points, normals, colors = {}, {}, {}
	local palette: {[number]: number} = {}
	for i = 1, count do
		local p = Vector3.new(buffer.readi16(data, offset), buffer.readi16(data, offset+2), buffer.readi16(data, offset+4)) / 640
		local n = Vector3.new(buffer.readi8(data, offset+6), buffer.readi8(data, offset+7), buffer.readi8(data, offset+8))
		local r, g, b = buffer.readu8(data, offset+9), buffer.readu8(data, offset+10), buffer.readu8(data, offset+11)
		local key = r*65536 + g*256 + b
		if not palette[key] then palette[key] = mesh:AddColor(Color3.fromRGB(r,g,b), 1) end
		colors[i] = palette[key]
		points[i] = mesh:AddVertex(p)
		normals[i] = mesh:AddNormal(n.Unit)
		offset += 12
		if i % 2000 == 0 then task.wait() end
	end
	for i = 1, triangles do
		local a, b, c = buffer.readu16(data, offset)+1, buffer.readu16(data, offset+2)+1, buffer.readu16(data, offset+4)+1
		local face = mesh:AddTriangle(points[a], points[b], points[c])
		mesh:SetFaceNormals(face, {normals[a], normals[b], normals[c]})
		mesh:SetFaceColors(face, {colors[a], colors[b], colors[c]})
		offset += 6
		if i % 1600 == 0 then task.wait() end
	end
	local status, content = Assets:CreateDataModelContentAsync(Content.fromObject(mesh))
	assert(status == Enum.CreateContentResult.Success and content, "Static mesh unavailable")
	local part = Assets:CreateMeshPartAsync(content, {CollisionFidelity = Enum.CollisionFidelity.Box})
	local scale = Map.Teams.Red.Scale * 0.72 -- Blender units to courtyard units, same as the plinth
	part.Size = part.MeshSize * scale
	local sculptOffset = CFrame.new(center * scale)
	local function align()
		part.CFrame = courtyard() * sculptOffset
	end
	-- The sculpt can finish loading either before or after mode selection.
	if not map:GetAttribute("BattlefieldMode") then
		map:GetAttributeChangedSignal("BattlefieldMode"):Once(align)
	end
	align()
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.Color = Color3.new(1,1,1)
	part.Material = Enum.Material.SmoothPlastic
	part.Name = "GedoMazoSculpt"
	return part
end

while stage.active and base.Parent do
	local camera = workspace.CurrentCamera
	if camera and (camera.Focus.Position - courtyard().Position).Magnitude < 240 then break end
	task.wait(0.4)
end
if not stage.active or not base.Parent or base:GetAttribute("IsDestroyed") then return end
local allowed, mesh = pcall(function() return Assets:CreateEditableMesh() end)
if not allowed or not mesh then return end
local ok, surface = pcall(bake, mesh)
mesh:Destroy()
if not ok then return end
if not stage.active or not native:IsDescendantOf(workspace) then surface:Destroy(); return end
local function refresh()
	surface.Transparency = if base:GetAttribute("IsDestroyed") then 1 else 0
end
base:GetAttributeChangedSignal("IsDestroyed"):Connect(refresh)
refresh()
surface.Parent = headquarters
for _, part in native:GetChildren() do
	if part:IsA("BasePart") then part.LocalTransparencyModifier = 1 end
end
end

Rounds.WatchField(mount)
