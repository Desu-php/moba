--!strict
-- One smooth sheet of rushing water with a splashing top, built once and cloned.
local AssetService = game:GetService("AssetService")

local WallMesh = {}

local DEEP = Color3.fromRGB(24, 104, 180)
local MID = Color3.fromRGB(64, 158, 214)
local LIGHT = Color3.fromRGB(140, 208, 236)
local FOAM = Color3.fromRGB(232, 248, 253)
local STATIONS, ROWS = 49, 10

-- Height of the splashing top along the wall (u from 0 to 1), for a wall of height 1.
function WallMesh.crest(u: number): number
	local ends = math.clamp(math.sin(math.pi * u), 0, 1) ^ .22
	return math.max(.04, ends * (.88 + .1 * math.sin(u * 31) + .08 * math.abs(math.sin(u * 17 + 1))))
end

-- Half thickness: a wide foot that thins towards the top.
local function half(v: number): number
	return .5 * (1 - .62 * v ^ .6) + .12 * math.max(0, 1 - v * 6)
end

local template: MeshPart? = nil
local center, size = Vector3.zero, Vector3.one

local function build(mesh: EditableMesh)
	local loop = ROWS * 2 + 2 -- up the front face, down the back face
	local points: { Vector3 } = {}
	for i = 1, STATIONS do
		local u = (i - 1) / (STATIONS - 1)
		local top = WallMesh.crest(u)
		for k = 0, loop - 1 do
			local front = k <= ROWS
			local row = if front then k else loop - 1 - k
			local v = row / ROWS
			local ripple = .09 * math.sin(u * 23 + v * 9) * math.sin(v * math.pi)
			local z = (if front then -half(v) else half(v)) + ripple
			-- Inner rows swell up and down, so the colour bands flow as smooth waves.
			local flow = .07 * math.sin(u * 14 + v * 2.5) * math.sin(v * math.pi)
			table.insert(points, Vector3.new(u - .5, (v + flow) * top, z))
		end
	end
	local low, high = points[1], points[1]
	for _, p in points do low, high = low:Min(p), high:Max(p) end
	center, size = (low + high) / 2, high - low
	local ids: { number } = {}
	for i, p in points do ids[i] = mesh:AddVertex(p - center) end
	local colors: { [Color3]: number } = {}
	for i = 0, STATIONS - 2 do
		for k = 0, loop - 1 do
			local row = math.min(k, loop - 1 - k)
			local tint = if row >= ROWS - 1 then FOAM
				elseif row == 0 then DEEP
				elseif row == 3 or row == 6 then LIGHT
				else MID
			local color = colors[tint] or mesh:AddColor(tint, 1)
			colors[tint] = color
			local a, b = i * loop + k + 1, i * loop + (k + 1) % loop + 1
			local c, d = a + loop, b + loop
			for _, face in { mesh:AddTriangle(ids[a], ids[b], ids[c]), mesh:AddTriangle(ids[c], ids[b], ids[d]) } do
				mesh:SetFaceColors(face, { color, color, color })
			end
		end
	end
end

task.spawn(function()
	local ok, message = pcall(function()
		local mesh = assert(AssetService:CreateEditableMesh(), "no editable mesh budget")
		build(mesh)
		local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
		mesh:Destroy()
		assert(status == Enum.CreateContentResult.Success and content, "content was refused")
		local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Material, part.Color, part.DoubleSided = Enum.Material.SmoothPlastic, Color3.new(1, 1, 1), true
		template = part
	end)
	if not ok then warn("Water wall mesh unavailable, using round shapes: " .. tostring(message)) end
end)

function WallMesh.template(): MeshPart?
	return template
end

-- Places a clone `width` x `height` x `depth` studs with its foot on `frame`.
function WallMesh.pose(part: BasePart, frame: CFrame, width: number, height: number, depth: number)
	local scale = Vector3.new(width, height, depth)
	part.Size = size * scale
	part.CFrame = frame * CFrame.new(center * scale)
end

return WallMesh
