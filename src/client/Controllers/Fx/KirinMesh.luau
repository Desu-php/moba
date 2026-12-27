--!strict
-- Local -Z is the snout. Sweep coloured sections through the brow, muzzle,
-- cheek fins and branching antlers. The jaw and neck move independently.
local Assets = game:GetService("AssetService")
local KirinMesh = {}
local template: MeshPart? = nil
local started = false
local centre = Vector3.zero
local size = Vector3.one

local function sculpt(mesh: EditableMesh)
	local dark = mesh:AddColor(Color3.fromRGB(24, 59, 136), 1)
	local mid = mesh:AddColor(Color3.fromRGB(32, 152, 226), 1)
	local light = mesh:AddColor(Color3.fromRGB(89, 218, 255), 1)
	local rim = mesh:AddColor(Color3.fromRGB(210, 249, 255), 1)
	local low, high = Vector3.zero, Vector3.zero
	local function face(a: number, b: number, c: number, color: number)
		mesh:SetFaceColors(mesh:AddTriangle(a,b,c), {color,color,color})
	end
	local function sweep(rows: {{number}}, bright: boolean)
		local previous: {number} = {}
		local axis = Vector3.new(rows[#rows][1]-rows[1][1], rows[#rows][2]-rows[1][2], rows[#rows][3]-rows[1][3]).Unit
		local right = axis:Cross(Vector3.yAxis).Unit
		local up = right:Cross(axis)
		for n, row in rows do
			local ring: {number} = {}
			for j = 1, 10 do
				local a = (j-1) * math.pi / 5
				local p = Vector3.new(row[1],row[2],row[3]) + right * (row[4]*math.cos(a)) + up * (row[5]*math.sin(a))
				low, high = low:Min(p), high:Max(p)
				ring[j] = mesh:AddVertex(p)
			end
			if n > 1 then
				for j = 1, 10 do
					local k = j%10+1
					local color = if j==1 or j==5 then rim elseif j<=4 then light elseif j==8 and not bright then dark else mid
					face(previous[j],ring[j],ring[k],color)
					face(previous[j],ring[k],previous[k],color)
				end
			end
			if n==1 or n==#rows then
				for j=2,9 do face(ring[1],ring[j],ring[j+1],if bright then rim else dark) end
			end
			previous = ring
		end
	end
	sweep({{0,.1,2.4,1.1,1.1},{0,.2,.6,3,2.3},{0,.1,-1.5,2.6,1.9},
		{0,-.36,-2.9,1.54,1},{0,-.54,-4.65,1.36,.75},{0,-.5,-5,.94,.48}},false)
	sweep({{0,1.2,-1.8,.7,.44},{0,2.9,.5,.42,.5},{0,4.6,1.5,.02,.02}},true)
	for s=-1,1,2 do
		sweep({{s*1.74,1,.3,.69,.75},{s*3,3,1,.53,.46},{s*2.74,4,2,.36,.3},{s*4.4,6,3,.02,.02}},true)
		sweep({{s*2.9,3,1,.32,.32},{s*4.6,3.5,2,.21,.22},{s*5.5,5,2.55,.02,.02}},true)
		for i=0,2 do
			sweep({{s*2,1-i,-1.3,.6,.74},{s*3.45,1.7-i*1.25,.5,.6,.6},
				{s*(5.5-i*.5),3-i*1.8,2.8,.02,.02}},i==0)
		end
		sweep({{s*.88,-1,-4,.24,.24},{s*.95,-2.05,-3.9,.02,.02}},true)
	end
	centre, size = (low+high)/2, high-low
	for _, id in mesh:GetVertices() do mesh:SetPosition(id,mesh:GetPosition(id)-centre) end
end

function KirinMesh.get(): MeshPart?
	if not started then
		started = true
		task.spawn(function()
			local mesh: EditableMesh? = nil
			local ok, message = pcall(function()
				local editable = assert(Assets:CreateEditableMesh(), "mesh budget")
				mesh = editable
				sculpt(editable)
				local status, content = Assets:CreateDataModelContentAsync(Content.fromObject(editable))
				assert(status == Enum.CreateContentResult.Success and content, "mesh content")
				local part = Assets:CreateMeshPartAsync(content, {CollisionFidelity=Enum.CollisionFidelity.Box})
				part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true,false,false,false,false
				part.Material, part.Color, part.DoubleSided = Enum.Material.SmoothPlastic,Color3.new(1,1,1),true
				template = part
			end)
			if mesh then (mesh :: EditableMesh):Destroy() end
			if not ok then warn("Kirin: using round silhouette", message) end
		end)
	end
	return template
end

function KirinMesh.pose(part: BasePart, frame: CFrame, scale: number)
	part.CFrame, part.Size = frame * CFrame.new(centre*scale), size*scale
end

return KirinMesh
