--!strict
-- The animated costume is non-queryable, and a pooled clone's costume is
-- not even parented to its combat model. Pick it locally for unit casts only.
local Views = require(script.Parent.NpcViews)
local Pick = {}
export type Hit = RaycastResult | {Instance: BasePart, Position: Vector3, Normal: Vector3}

-- Intersect the camera ray with the moving part's inscribed ellipsoid.
-- Scaling both vectors keeps t in studs, comparable with the first world hit.
local function contact(ray: Ray, part: BasePart, limit: number): number
	local half = part.Size * .5
	local frame = part.CFrame
	local p = frame:PointToObjectSpace(ray.Origin) / half
	local d = frame:VectorToObjectSpace(ray.Direction) / half
	local a, b, c = d:Dot(d), p:Dot(d), p:Dot(p) - 1
	if c <= 0 then return 0 end
	if b >= 0 then return limit end
	local discriminant = b*b - a*c
	if discriminant < 0 then return limit end
	return math.min(limit, c / (math.sqrt(discriminant) - b))
end

function Pick.resolve(ray: Ray, hit: RaycastResult?, bodies: {Model}): Hit?
	local limit = if hit then hit.Distance else 500
	local selected: BasePart? = nil
	for _, model in bodies do
		local root = model:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then continue end
		local outfit = Views.get(model):FindFirstChild("HeroAppearance")
		if not outfit or outfit:GetAttribute("AppearanceForm") ~= "Kurama" then continue end
		for _, part in outfit:GetChildren() do
			if not part:IsA("BasePart") or not part.Name:match("^Kurama_Model_")
				or part.Name:find("Tail", 1, true) or part.Transparency >= 1 or part.LocalTransparencyModifier >= 1 then continue end
			local t = contact(ray, part, limit)
			if t < limit then limit, selected = t, root end
		end
	end
	if not selected then return hit end
	return {Instance=selected, Position=ray.Origin + ray.Direction*limit, Normal=-ray.Direction}
end

return table.freeze(Pick)
